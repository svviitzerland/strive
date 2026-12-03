import Foundation
import SwiftUI
import AuthenticationServices
import CryptoKit

// Spotify on the watch: a real track list you can scroll and tap, instead of the watch's built-in
// music control which only offers next/previous.
//
//   watch (list UI)  ⇄ BLE P2P ⇄  iPhone (this)  ⇄ HTTPS ⇄  Spotify Web API
//
// The watch has no network of its own, so every request is made here and only short lines of text
// travel over Bluetooth. Messages stay well under the ~1 KB limit by sending 8 tracks at a time.
//
// Playback is controlled through Spotify Connect and targeted at the iPhone, so the sound comes out
// of the phone or its earbuds. That needs Premium — the Web API refuses playback control on free
// accounts.

// Protocol with the watch app (JSON, one short message each way):
//
//   watch -> phone                     phone -> watch
//   {t:"ls", o:<offset>}  list page    {t:"ls", o:<offset>, a:[titles], b:[artists], m:<1 more>}
//   {t:"pl", i:<index>}   play item    {t:"np", s:<title>, b:<artist>, p:<1 playing>,
//   {t:"pp"}              play/pause            r:<0 off|1 all|2 one>, l:<1 liked>}
//   {t:"nx"} {t:"pv"}     next/prev    {t:"er", s:<short reason>}
//   {t:"np"}              status
//   {t:"rp"}              cycle repeat
//   {t:"lk"}              toggle like
@MainActor
final class SpotifyIntegration: WatchIntegration {
    private weak var host: WatchIntegrationHost?
    private let auth = SpotifyAuth()
    private lazy var api = SpotifyAPI(auth: auth)

    private let watchPackage = "com.farhan.watch.spotify"
    var watchPackages: [String] { [watchPackage] }

    /// 8 lines of ≤42 characters stay comfortably under the ~1 KB message limit.
    private static let pageSize = 8

    private var page: [SpotifyAPI.Track] = []
    private var pageOffset = 0
    private var lastStatus: SpotifyAPI.Status?

    func attach(to host: WatchIntegrationHost) { self.host = host }

    // MARK: Watch messages

    func handle(_ message: [String: Any], from package: String) async -> Bool {
        guard let kind = message["t"] as? String else { return false }
        switch kind {
        case "ls": run { try await self.sendList(offset: message["o"] as? Int ?? 0) }
        case "pl": run { try await self.playIndex(message["i"] as? Int ?? 0) }
        case "pp": run { try await self.togglePlay() }
        case "nx": run { try await self.api.next(); try await self.sendStatus(after: 0.6) }
        case "pv": run { try await self.api.previous(); try await self.sendStatus(after: 0.6) }
        case "np": run { try await self.sendStatus() }
        case "rp": run { try await self.cycleRepeat() }
        case "lk": run { try await self.toggleLike() }
        default: return false
        }
        return true
    }

    /// Runs the work with background time and turns any failure into one short line on the watch.
    private func run(_ work: @escaping () async throws -> Void) {
        host?.inBackground("spotify") { [weak self] in
            do {
                try await work()
            } catch {
                let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                self?.host?.log(.error, "Spotify: \(reason)")
                // The watch row fits ~40 characters; the full reason stays in the log above.
                self?.send(["t": "er", "s": String(reason.suffix(40))])
            }
        }
    }

    private func send(_ message: [String: Any]) {
        host?.bridge(for: watchPackage)?.send(message)
    }

    private func sendList(offset: Int) async throws {
        var tracks: [SpotifyAPI.Track]
        var more = false
        // While something is playing, "what's next" is the list worth showing. The queue is
        // short and has no offset of its own, so it is paged here from the whole array.
        let upcoming = try await api.queue()
        if upcoming.isEmpty {
            // Nothing queued (often: nothing playing yet) — fall back to the library.
            tracks = try await api.likedTracks(offset: offset, limit: Self.pageSize)
            more = tracks.count == Self.pageSize
        } else {
            let start = min(offset, upcoming.count)
            let end = min(start + Self.pageSize, upcoming.count)
            tracks = Array(upcoming[start..<end])
            more = end < upcoming.count
        }
        page = tracks
        pageOffset = offset
        send(["t": "ls",
              "o": offset,
              "a": tracks.map { $0.shortTitle },
              "b": tracks.map { $0.shortArtist },
              "m": more ? 1 : 0])
    }

    private func playIndex(_ index: Int) async throws {
        guard index >= 0, index < page.count else { throw SpotifyError.message("Lagu tidak ada di daftar") }
        let track = page[index]
        try await api.play(uri: track.uri)
        try await sendStatus(after: 0.5)
    }

    private func togglePlay() async throws {
        if let status = try await api.status(), status.playing {
            try await api.pause()
        } else {
            try await api.resume()
        }
        try await sendStatus(after: 0.4)
    }

    /// off -> whole context -> this track -> off, the same cycle as Spotify's own button.
    private func cycleRepeat() async throws {
        // `??` takes an autoclosure, which cannot carry `try await`, so the fallback is explicit.
        var current = 0
        if let known = lastStatus {
            current = known.repeatMode
        } else if let fresh = try await api.status() {
            current = fresh.repeatMode
        }
        let next = (current + 1) % 3
        try await api.setRepeat(next)
        try await sendStatus(after: 0.3)
    }

    private func toggleLike() async throws {
        // Check the permission rather than letting Spotify answer a bare "403: Forbidden", which
        // says nothing about whether the account or the grant is the problem.
        if !auth.grantedScopes.isEmpty, !auth.has(scope: "user-library-modify") {
            throw SpotifyError.message("Izin like belum diberikan — keluar lalu masuk lagi")
        }
        var status = lastStatus
        if status == nil { status = try await api.status() }
        guard let current = status, let uri = current.trackUri else {
            throw SpotifyError.message("Tidak ada lagu untuk disukai")
        }
        let liked = current.liked
        try await api.setSaved(uri, !liked)
        try await sendStatus(after: 0.3)
    }

    /// One message carries everything the watch's header and buttons need, so changing a setting
    /// costs a single round trip instead of several.
    private func sendStatus(after delay: Double = 0) async throws {
        // Spotify needs a moment before /me/player reflects a skip or a setting change.
        if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
        guard let status = try await api.status() else {
            lastStatus = nil
            send(["t": "np", "s": "Tidak ada yang diputar", "b": "", "p": 0, "r": 0, "l": 0])
            return
        }
        lastStatus = status
        send(["t": "np",
              "s": status.title,
              "b": status.artist,
              "p": status.playing ? 1 : 0,
              "r": status.repeatMode,
              "l": status.liked ? 1 : 0])
    }

    // MARK: Phone UI (Features tab)

    func sections() -> AnyView { AnyView(SpotifySection(feature: self, auth: auth)) }

    fileprivate func logIn() async {
        do {
            try await auth.logIn()
            try await sendStatus()
        } catch {
            let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            host?.log(.error, "Spotify login: \(reason)")
        }
    }

    fileprivate func signOut() {
        auth.signOut()
        page = []
    }
}

// Log in once; everything else happens on the watch.
private struct SpotifySection: View {
    let feature: SpotifyIntegration
    let auth: SpotifyAuth

    @State private var loggedIn = false
    @State private var working = false
    @State private var clientId = ""

    var body: some View {
        Section {
            if loggedIn {
                Label("Connected", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.readiness)
                Button("Log out", role: .destructive) { feature.signOut(); loggedIn = false }
            } else {
                if StriveConfig.spotifyClientID == nil {
                    TextField("Client ID", text: $clientId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: clientId) { _, value in auth.clientId = value.trimmingCharacters(in: .whitespaces) }
                }
                Button {
                    working = true
                    Task { await feature.logIn(); loggedIn = auth.isLoggedIn; working = false }
                } label: {
                    HStack { Text("Log in with Spotify").fontWeight(.semibold); if working { Spacer(); ProgressView() } }
                }
                .disabled(working || auth.clientId.isEmpty && clientId.isEmpty)
            }
        } header: {
            Text("Spotify")
        }
        .onAppear { loggedIn = auth.isLoggedIn; clientId = auth.clientId }
    }
}
