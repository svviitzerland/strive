import Foundation

// How HuaSideload pairs with the watch. The watch reports which method it expects (support type in the link
// parameters), so Automatic is right for almost everyone; the manual choices exist for testing and bug reports.
enum PairingMethod: String, CaseIterable, Identifiable {
    case automatic
    case hiChain
    case hiChainLite
    case legacy

    static let storageKey = "pairingMethod"
    static let watchMACKey = "legacyWatchMAC"

    var id: String { rawValue }

    static var selected: PairingMethod {
        UserDefaults.standard.string(forKey: storageKey).flatMap(PairingMethod.init(rawValue:)) ?? .automatic
    }

    // What the watch's link parameters point to before security negotiation (support type 0x07)
    static func expected(supportType: Int) -> PairingMethod? {
        switch supportType {
        case 0: return .legacy
        case 2: return .hiChainLite
        case 1, 3, 4: return .hiChain
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .automatic: return "Automatic (recommended)"
        case .hiChain: return "HiChain (newer watches)"
        case .hiChainLite: return "HiChain Lite (experimental)"
        case .legacy: return "Legacy, no HiChain (experimental)"
        }
    }

    var shortTitle: String {
        switch self {
        case .automatic: return "Automatic"
        case .hiChain: return "HiChain"
        case .hiChainLite: return "HiChain Lite"
        case .legacy: return "Legacy"
        }
    }

    // Which watches use it
    var watches: String {
        switch self {
        case .automatic:
            return "Uses the method the watch asks for. Pick another one only if a developer asks you to, or to test."
        case .hiChain:
            return "Watch GT 2 / GT 3 and newer, Watch Fit series, newer bands."
        case .hiChainLite:
            return "Some watches from around 2019–2020, e.g. Watch GT 2 Pro."
        case .legacy:
            return "First-generation Watch GT / GT Sport / GT Active and older bands. Needs the watch's Bluetooth MAC address."
        }
    }

    // What has actually been tried on a real watch
    var tested: String? {
        switch self {
        case .automatic: return nil
        case .hiChain:
            return "Tested: Watch GT 3 SE (developer), Watch GT 4, Band 11, Watch Fit 4 Pro (users)."
        case .hiChainLite:
            return "Tested by one fork owner on a Watch GT 2 Pro."
        case .legacy:
            return "Tested by a user on an Honor Band 5. Ported from Gadgetbridge."
        }
    }

    var isTested: Bool { self != .automatic }
}
