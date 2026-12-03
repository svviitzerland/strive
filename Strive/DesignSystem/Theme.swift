import SwiftUI

// Strive's look: near-black surfaces, one saturated colour per metric, big rounded numerals.
// Each metric owns its colour everywhere it appears (dial, chart, tile), so it can be recognised at a glance.
enum Theme {
    static let background = Color.black
    static let card = Color(white: 0.085)
    static let cardRaised = Color(white: 0.13)
    static let hairline = Color.white.opacity(0.08)
    static let secondaryText = Color.white.opacity(0.55)

    static let readiness = Color(red: 0.09, green: 0.93, blue: 0.47)
    static let strain = Color(red: 0.12, green: 0.56, blue: 1.0)
    static let sleep = Color(red: 0.55, green: 0.48, blue: 1.0)
    static let heart = Color(red: 1.0, green: 0.27, blue: 0.33)
    static let oxygen = Color(red: 0.25, green: 0.85, blue: 0.95)
    static let move = Color(red: 0.98, green: 0.07, blue: 0.31)
    static let steps = Color(red: 0.62, green: 0.96, blue: 0.13)
    static let protein = Color(red: 1.0, green: 0.56, blue: 0.20)
    static let carbs = Color(red: 0.98, green: 0.80, blue: 0.20)
    static let fat = Color(red: 0.36, green: 0.78, blue: 1.0)
    static let weight = Color(red: 0.80, green: 0.85, blue: 0.95)

    /// WHOOP-style traffic light for a 0–100 readiness score.
    static func readinessColor(_ score: Int) -> Color {
        switch score {
        case 67...: readiness
        case 34..<67: Color(red: 1.0, green: 0.82, blue: 0.10)
        default: Color(red: 1.0, green: 0.25, blue: 0.25)
        }
    }
}

extension Font {
    static func metric(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// The standard card: dark rounded surface with a faint edge.
    func card(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline))
    }
}
