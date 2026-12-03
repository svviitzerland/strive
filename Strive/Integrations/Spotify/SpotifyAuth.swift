import Foundation
import SwiftUI
import AuthenticationServices
import CryptoKit

// Keys kept in the Keychain (CredentialStore)
enum SpotifyKeys {
    static let clientId = "SpotifyClientId"
    static let refreshToken = "SpotifyRefreshToken"
}

// OAuth: Authorization Code with PKCE (no client secret on the phone)
@MainActor
final class SpotifyAuth: NSObject, ASWebAuthenticationPresentationContextProviding {
    // ASWebAuthenticationSession intercepts this itself, so it does not have to be registered in
    // Info.plist — but it DOES have to be added to the app in Spotify's developer dashboard.
    static let redirectURI = "huasideload://callback"

    static let scopes = [
        "user-read-playback-state",
        "user-modify-playback-state",
        "user-read-currently-playing",
        "user-library-read",
        "user-library-modify",
        "playlist-read-private",
    ].joined(separator: " ")

    private var session: ASWebAuthenticationSession?
    private var accessToken: String?
    private var accessTokenExpiry = Date.distantPast

    // From config/local.env; one typed in on an earlier version is still used
    var clientId: String {
        get { StriveConfig.spotifyClientID ?? CredentialStore.shared.string(SpotifyKeys.clientId) ?? "" }
        set { CredentialStore.shared.set(newValue, for: SpotifyKeys.clientId) }
    }

    private var refreshToken: String? {
        get { CredentialStore.shared.string(SpotifyKeys.refreshToken) }
        set { CredentialStore.shared.set(newValue, for: SpotifyKeys.refreshToken) }
    }

    var isLoggedIn: Bool { refreshToken != nil }

    func signOut() {
        refreshToken = nil
        accessToken = nil
        accessTokenExpiry = .distantPast
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first ?? ASPresentationAnchor()
    }

    // MARK: PKCE

    private static func randomVerifier() -> String {
        let allowed = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return String((0..<64).map { _ in allowed[Int.random(in: 0..<allowed.count)] })
    }

    private static func challenge(for verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8)))
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func logIn() async throws {
        let id = clientId
        guard !id.isEmpty else { throw SpotifyError.message("Client ID belum diisi") }

        let verifier = Self.randomVerifier()
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: id),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: verifier)),
            URLQueryItem(name: "scope", value: Self.scopes),
            // Without this Spotify reuses an existing approval and issues a token with the scopes
            // granted back then — so a newly added scope (e.g. user-library-modify for the like
            // button) silently never arrives and its endpoint answers 403.
            URLQueryItem(name: "show_dialog", value: "true"),
        ]

        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: components.url!,
                callbackURLScheme: "huasideload"
            ) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? SpotifyError.message("Login dibatalkan")) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            session.start()
        }

        guard let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw SpotifyError.message("Spotify tidak mengirim kode")
        }
        try await exchange(["grant_type": "authorization_code",
                            "code": code,
                            "redirect_uri": Self.redirectURI,
                            "client_id": id,
                            "code_verifier": verifier])
    }

    // A valid access token, refreshed when it is about to expire.
    func token() async throws -> String {
        if let accessToken, accessTokenExpiry > Date().addingTimeInterval(30) { return accessToken }
        guard let refresh = refreshToken else { throw SpotifyError.notLoggedIn }
        try await exchange(["grant_type": "refresh_token",
                            "refresh_token": refresh,
                            "client_id": clientId])
        guard let accessToken else { throw SpotifyError.notLoggedIn }
        return accessToken
    }

    private struct TokenResponse: Decodable {
        let access_token: String
        let expires_in: Int
        let refresh_token: String?
        /// What Spotify really granted. A scope added later is NOT granted to an existing
        /// approval, so this is the only way to tell a missing permission from a real refusal.
        let scope: String?
    }

    private(set) var grantedScopes = ""
    /// Called with the scopes Spotify actually granted, so the app can log them.
    var onScopes: ((String) -> Void)?

    func has(scope: String) -> Bool { grantedScopes.contains(scope) }

    private func exchange(_ fields: [String: String]) async throws {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(fields.map { key, value in
            "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? value)"
        }.joined(separator: "&").utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            // A refresh token can be revoked; drop it so the UI offers a fresh login.
            if (response as? HTTPURLResponse)?.statusCode == 400 { refreshToken = nil }
            throw SpotifyError.message("Token ditolak: " + (String(data: data, encoding: .utf8) ?? "?"))
        }
        let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = decoded.access_token
        accessTokenExpiry = Date().addingTimeInterval(Double(decoded.expires_in))
        if let newRefresh = decoded.refresh_token { refreshToken = newRefresh }
        if let granted = decoded.scope {
            grantedScopes = granted
            onScopes?(granted)
        }
    }
}
