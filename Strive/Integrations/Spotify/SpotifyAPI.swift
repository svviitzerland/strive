import Foundation
import SwiftUI
import AuthenticationServices
import CryptoKit

enum SpotifyError: LocalizedError {
    case notLoggedIn
    case message(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn: return "Belum masuk ke Spotify"
        case .message(let text): return text
        }
    }
}

// The Spotify Web API calls the watch app needs
@MainActor
final class SpotifyAPI {
    private let auth: SpotifyAuth
    init(auth: SpotifyAuth) { self.auth = auth }

    struct Track {
        let uri: String
        let title: String
        let artist: String

        // Budgets measured against the watch's row: 360 px wide, title at 23 px and artist at
        // 18 px. The lite runtime does not wrap <text>, so anything longer is clipped or pushed
        // out of the row — cutting here is what keeps long titles readable.
        var shortTitle: String { Track.cut(title, 26) }
        var shortArtist: String { Track.cut(artist, 30) }

        static func cut(_ text: String, _ limit: Int) -> String {
            text.count <= limit ? text : String(text.prefix(limit - 1)) + "…"
        }
    }

    /// Spotify answers errors as {"error":{"status":403,"message":"..."}}.
    private static func reason(in data: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = root["error"] as? [String: Any],
              let message = error["message"] as? String else {
            return String(decoding: data.prefix(100), as: UTF8.self)
        }
        return message
    }

    private func request(_ path: String, method: String = "GET", query: [URLQueryItem] = [],
                         body: [String: Any]? = nil) async throws -> Data {
        var components = URLComponents(string: "https://api.spotify.com/v1" + path)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("Bearer " + (try await auth.token()), forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        } else if method != "GET" {
            // Spotify refuses some write calls that arrive with neither a body nor a length.
            request.httpBody = Data()
            request.setValue("0", forHTTPHeaderField: "Content-Length")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SpotifyError.message("Tidak ada jawaban") }
        // Always name the call that failed. Without it a bare "403: Forbidden" says nothing about
        // which endpoint refused, which already sent this debugging twice down the wrong path.
        let call = method + " " + path
        switch http.statusCode {
        case 200..<300: return data
        case 401: throw SpotifyError.notLoggedIn
        case 403:
            let reason = Self.reason(in: data)
            if reason.lowercased().contains("scope") {
                throw SpotifyError.message(call + " — izin kurang, keluar lalu masuk lagi")
            }
            throw SpotifyError.message(call + " → 403" + (reason.isEmpty ? "" : ": " + reason))
        case 404: throw SpotifyError.message(call + " → 404 (tidak ada device Spotify aktif?)")
        default:
            let reason = Self.reason(in: data)
            throw SpotifyError.message(call + " → \(http.statusCode)" + (reason.isEmpty ? "" : ": " + reason))
        }
    }

    // MARK: Library

    private struct SavedTracks: Decodable {
        struct Item: Decodable { let track: APITrack }
        let items: [Item]
    }
    private struct APITrack: Decodable {
        struct Artist: Decodable { let name: String }
        let uri: String
        let name: String
        let artists: [Artist]
    }

    private func convert(_ track: APITrack) -> Track {
        Track(uri: track.uri, title: track.name, artist: track.artists.first?.name ?? "")
    }

    func likedTracks(offset: Int, limit: Int) async throws -> [Track] {
        let data = try await request("/me/tracks", query: [
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "limit", value: String(limit)),
        ])
        return try JSONDecoder().decode(SavedTracks.self, from: data).items.map { convert($0.track) }
    }

    // MARK: Playback

    private struct Devices: Decodable {
        struct Device: Decodable { let id: String?; let name: String; let type: String; let is_active: Bool }
        let devices: [Device]
    }

    /// The iPhone's own Spotify, so the sound comes out of the phone or its earbuds. Falls back to
    /// whatever is active if Spotify is not open on the phone.
    func phoneDeviceId() async throws -> String? {
        let data = try await request("/me/player/devices")
        let devices = try JSONDecoder().decode(Devices.self, from: data).devices
        return devices.first(where: { $0.type == "Smartphone" })?.id
            ?? devices.first(where: { $0.is_active })?.id
            ?? devices.first?.id
    }

    func play(uri: String) async throws {
        var query: [URLQueryItem] = []
        if let device = try await phoneDeviceId() { query.append(URLQueryItem(name: "device_id", value: device)) }
        _ = try await request("/me/player/play", method: "PUT", query: query, body: ["uris": [uri]])
    }

    func pause() async throws { _ = try await request("/me/player/pause", method: "PUT") }
    func resume() async throws { _ = try await request("/me/player/play", method: "PUT") }
    func next() async throws { _ = try await request("/me/player/next", method: "POST") }
    func previous() async throws { _ = try await request("/me/player/previous", method: "POST") }

    private struct PlayerState: Decodable {
        let is_playing: Bool
        let repeat_state: String?
        let item: APITrack?
    }

    /// Where a track sits in the user's library, so the heart can be drawn filled or hollow.
    struct Status {
        let title: String
        let artist: String
        let playing: Bool
        /// 0 off, 1 whole context, 2 this track — matching Spotify's off/context/track.
        let repeatMode: Int
        /// The full "spotify:track:…" URI: the library endpoints address items by URI, not id.
        let trackUri: String?
        var liked = false
    }

    /// Everything the watch's header and buttons need. Returns nil when nothing is loaded.
    func status() async throws -> Status? {
        let data = try await request("/me/player")
        guard !data.isEmpty else { return nil }   // 204: no active device
        let decoded = try JSONDecoder().decode(PlayerState.self, from: data)
        guard let item = decoded.item else { return nil }
        let mode: Int
        switch decoded.repeat_state {
        case "context": mode = 1
        case "track": mode = 2
        default: mode = 0
        }
        var status = Status(title: Track.cut(item.name, 26),
                            artist: Track.cut(item.artists.first?.name ?? "", 30),
                            playing: decoded.is_playing,
                            repeatMode: mode,
                            trackUri: item.uri)
        if let uri = status.trackUri { status.liked = (try? await saved(uri)) ?? false }
        return status
    }

    // MARK: Queue, repeat and the library

    private struct Queue: Decodable { let queue: [APITrack] }

    /// What Spotify will play next. This is the list the watch should show while a playlist is
    /// running — showing Liked Songs there was simply the wrong list.
    func queue() async throws -> [Track] {
        let data = try await request("/me/player/queue")
        return try JSONDecoder().decode(Queue.self, from: data).queue.map { convert($0) }
    }

    func setRepeat(_ mode: Int) async throws {
        let state = mode == 1 ? "context" : (mode == 2 ? "track" : "off")
        _ = try await request("/me/player/repeat", method: "PUT",
                              query: [URLQueryItem(name: "state", value: state)])
    }

    // The per-type library endpoints (/me/tracks, /me/tracks/contains) are deprecated and answer a
    // bare "403: Forbidden" even with user-library-modify granted. Spotify's February 2026
    // migration replaced them with generic library endpoints addressed by URI:
    //   PUT/DELETE /me/library?uris=…   and   GET /me/library/contains?uris=…
    // Scopes are unchanged (user-library-modify / user-library-read), max 40 URIs per call.

    func saved(_ uri: String) async throws -> Bool {
        let data = try await request("/me/library/contains",
                                     query: [URLQueryItem(name: "uris", value: uri)])
        return (try JSONDecoder().decode([Bool].self, from: data)).first ?? false
    }

    func setSaved(_ uri: String, _ liked: Bool) async throws {
        _ = try await request("/me/library", method: liked ? "PUT" : "DELETE",
                              query: [URLQueryItem(name: "uris", value: uri)])
    }
}

// MARK: - The watch integration
