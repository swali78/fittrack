import SwiftUI

/// FitTrack design system — dark, OLED-friendly, electric-lime accent.
enum Theme {
    static let background = Color(hex: 0x0B0B0F)
    static let surface = Color(hex: 0x16161D)
    static let surfaceElevated = Color(hex: 0x1F1F29)
    static let accent = Color(hex: 0xC6F432)
    static let accentDim = Color(hex: 0x8AA82C)
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x9A9AA8)
    static let danger = Color(hex: 0xFF5247)
    static let warning = Color(hex: 0xFFC24B)
    static let good = Color(hex: 0x4BE08A)

    static let cardRadius: CGFloat = 20
    static let buttonRadius: CGFloat = 28
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension Font {
    /// Rounded numerals for stats — athletic and legible mid-stride.
    static func stat(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// A standard elevated card surface used across the app.
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

/// A labelled stat used in grids and overlays.
struct StatBlock: View {
    let value: String
    let label: String
    var emphasize: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.stat(emphasize ? 34 : 22))
                .foregroundStyle(emphasize ? Theme.accent : Theme.textPrimary)
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .tracking(0.5)
        }
    }
}

/// Primary pill button in the accent colour.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(Theme.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
