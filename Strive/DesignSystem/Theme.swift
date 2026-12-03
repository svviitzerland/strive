import SwiftUI

// Strive's look: calm, in the manner of Fitbit. A soft page, raised cards with a gentle shadow, and a small palette
// (teal, orange, sky) where each metric keeps one colour everywhere it appears. Surfaces and text follow the
// system's light or dark mode (or the choice in Appearance); the palette is the same in both.
enum Theme {
    // Surfaces
    static let background = Color(light: 0xF5F6F8, dark: 0x0E121B)
    static let card = Color(light: 0xFFFFFF, dark: 0x1A202C)
    static let fill = Color(light: 0xEEF1F4, dark: 0x262D3B)          // inputs, chips, tracks
    static let hairline = Color(light: 0xE6E9EE, dark: 0x2B3344)
    static let shadow = Color(light: 0x1E2A47, dark: 0x000000)

    // Text
    static let ink = Color(light: 0x1E2A47, dark: 0xF1F3F7)
    static let secondaryText = Color(light: 0x8A94A6, dark: 0x8E97A8)

    // Palette
    static let teal = Color(hex: 0x2BB59A)
    static let orange = Color(hex: 0xFF7A45)
    static let sky = Color(hex: 0x1CB0E8)
    static let coral = Color(hex: 0xF25F5C)
    static let amber = Color(hex: 0xF5B83D)

    /// Buttons, selection, links.
    static let accent = teal

    // Metrics (each maps onto the palette)
    static let readiness = teal
    static let strain = orange
    static let sleep = sky
    static let heart = coral
    static let oxygen = sky
    static let move = orange
    static let steps = teal
    static let protein = orange
    static let carbs = amber
    static let fat = sky
    static let weight = ink

    /// Readiness as a traffic light, in the same palette.
    static func readinessColor(_ score: Int) -> Color {
        switch score {
        case 67...: teal
        case 34..<67: amber
        default: coral
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// One colour for light mode and one for dark.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// System (default), light or dark: chosen under Appearance.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let storageKey = "StriveAppearance"
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension Font {
    static func metric(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// The standard card: white, rounded, with a soft shadow.
    func card(padding: CGFloat = 18) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The shadow belongs to the card's shape only, not to the text inside it
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow.opacity(0.07), radius: 16, x: 0, y: 6)
            )
    }

    /// Light page background for every screen.
    func page() -> some View {
        self
            .background(Theme.background.ignoresSafeArea())
            .scrollContentBackground(.hidden)
    }
}

/// The one button style: a filled teal capsule (or a soft tinted one with `.soft`).
struct PillButtonStyle: ButtonStyle {
    var color: Color = Theme.accent
    var soft = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .foregroundStyle(soft ? color : .white)
            .background(soft ? color.opacity(0.12) : color, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static func pill(_ color: Color, soft: Bool = false) -> PillButtonStyle { PillButtonStyle(color: color, soft: soft) }
}

/// A small soft capsule for actions inside a row (Install, Update).
struct ChipButtonStyle: ButtonStyle {
    var color: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .foregroundStyle(color)
            .background(color.opacity(configuration.isPressed ? 0.22 : 0.13), in: Capsule())
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static var chip: ChipButtonStyle { ChipButtonStyle() }
}
