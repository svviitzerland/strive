import Foundation

// A small Supabase client: PostgREST over URLSession, no SDK dependency, no sign-in.
//
// Strive is a personal app: each person builds it against their own Supabase project. The project URL and the
// publishable key come from Config/local.env (never committed) through Info.plist (project.yml), and that key is the
// credential: the tables allow it to read and write (supabase/schema.sql). Don't share your build or local.env.
enum SupabaseError: LocalizedError {
    case notConfigured
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "No Supabase project configured (Config/local.env)."
        case .http(let code, let body): "Supabase \(code): \(body)"
        }
    }
}

@MainActor
final class SupabaseClient {
    static let shared = SupabaseClient()

    private init() {}

    // MARK: PostgREST

    /// GET /rest/v1/<table>?<query>
    func select<T: Decodable>(_ table: String, _ query: [String: String] = [:]) async throws -> [T] {
        var request = try await restRequest(table, query: query)
        request.httpMethod = "GET"
        return try await send(request)
    }

    /// POST rows, returning them as stored (ids and defaults filled in).
    func insert<T: Decodable, Row: Encodable>(_ table: String, _ rows: [Row]) async throws -> [T] {
        var request = try await restRequest(table)
        request.httpMethod = "POST"
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        request.httpBody = try Self.encoder.encode(rows)
        return try await send(request)
    }

    func delete(_ table: String, _ query: [String: String]) async throws {
        var request = try await restRequest(table, query: query)
        request.httpMethod = "DELETE"
        let _: EmptyResponse = try await send(request, allowEmpty: true)
    }

    private struct EmptyResponse: Decodable {}

    private func restRequest(_ table: String, query: [String: String] = [:]) async throws -> URLRequest {
        guard let base = StriveConfig.supabaseURL, let key = StriveConfig.supabaseKey else { throw SupabaseError.notConfigured }
        var components = URLComponents(url: base.appendingPathComponent("rest/v1/\(table)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var request = URLRequest(url: components.url!)
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func send<T: Decodable>(_ request: URLRequest, allowEmpty: Bool = false) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw SupabaseError.http(status, String(decoding: data.prefix(300), as: UTF8.self))
        }
        if allowEmpty, data.isEmpty, let empty = EmptyResponse() as? T { return empty }
        return try Self.decoder.decode(T.self, from: data)
    }

    // MARK: Coding

    nonisolated static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let date = parseDate(raw) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Date \(raw)"))
        }
        return decoder
    }()

    nonisolated static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(ISO8601DateFormatter().string(from: date))
        }
        return encoder
    }()

    /// Postgres timestamptz ("2026-12-01 13:32:59+00", with or without fractions) and plain dates.
    nonisolated static func parseDate(_ raw: String) -> Date? {
        let normalised = raw.replacingOccurrences(of: " ", with: "T")
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: normalised) { return date }
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: normalised) { return date }
        // "+00" without minutes
        if normalised.range(of: #"[+-]\d{2}$"#, options: .regularExpression) != nil {
            return parseDate(normalised + ":00")
        }
        let day = DateFormatter()
        day.calendar = Calendar(identifier: .gregorian)
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        return day.date(from: raw)
    }
}
