import Foundation

enum AppInfo {
    /// CFBundleDisplayName: the name the watch shows as the sender of notifications and speaker calls.
    static var displayName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Strive"
    }
}

/// Build-time settings from config/local.env, passed through Info.plist by project.yml.
enum StriveConfig {
    static var supabaseURL: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "StriveSupabaseURL") as? String,
              !raw.isEmpty, !raw.contains("$") else { return nil }
        return URL(string: raw)
    }
    static var supabaseKey: String? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "StriveSupabaseKey") as? String,
              !key.isEmpty, !key.contains("$") else { return nil }
        return key
    }
    static var hasBackend: Bool { supabaseURL != nil && supabaseKey != nil }
    static var spotifyClientID: String? { value("StriveSpotifyClientID") }

    private static func value(_ key: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !raw.isEmpty, !raw.contains("$") else { return nil }
        return raw
    }
}
