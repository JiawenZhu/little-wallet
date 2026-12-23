import SwiftUI
import UIKit

/// Little Wallet's look: warm paper, deep green and a coral spark, in light and dark. Every screen takes its
/// colours, corners and buttons from here, so a change in one place reaches all of them.
enum Theme {
    /// The page behind everything.
    static let background = dynamic("#F6F2EA", "#111411")
    /// Raised surfaces: cards, rows, chips.
    static let card = dynamic("#FFFEFB", "#1C211D")
    static let ink = dynamic("#1D2821", "#F2F1EA")
    static let secondary = dynamic("#5D675E", "#A5AEA4")
    /// Green for words and icons.
    static let accent = dynamic("#2F5D46", "#8FCBA6")
    /// Green behind white words: buttons and selected chips.
    static let fill = dynamic("#2F5D46", "#36704F")
    static let softGreen = dynamic("#E1ECDE", "#243429")
    static let line = dynamic("#E4DFD3", "#323A33")
    /// The warm second colour: things that need you, money still owed.
    static let coral = dynamic("#B9552F", "#F2A07C")
    static let coralFill = dynamic("#C65F38", "#B8552F")
    static let softCoral = dynamic("#FBE8DD", "#3A2820")
    static let danger = dynamic("#B23A2E", "#F28B7F")

    enum Radius {
        static let small: CGFloat = 14
        static let medium: CGFloat = 20
        static let large: CGFloat = 26
    }

    /// The dark green behind the month's total, the same in light and dark.
    static let hero = LinearGradient(colors: [Color(hex: "#3B7356"), Color(hex: "#24493A"), Color(hex: "#1A352B")],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Money and big numbers.
    static func number(_ size: CGFloat, weight: Font.Weight = .bold) -> Font { .system(size: size, weight: weight, design: .rounded) }

    private static func dynamic(_ light: String, _ dark: String) -> Color {
        let light = UIColor(Color(hex: light)), dark = UIColor(Color(hex: dark))
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// Light, dark, or whatever the iPhone is set to.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let key = "appearance"
    var id: String { rawValue }
    var title: String { self == .system ? "Automatic" : rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension View {
    /// A card: raised surface, soft corners, a hairline and a quiet shadow.
    func cardSurface(_ radius: CGFloat = Theme.Radius.large) -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.045), radius: 14, y: 6)
    }

    /// Keeps lines readable on iPad instead of stretching across it.
    func readableWidth(_ width: CGFloat = 680) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}

/// A section's name, with something to do on the right.
struct SectionHeader: View {
    let title: String
    var action: String? = nil
    var perform: () -> Void = {}

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(action: perform) {
                    HStack(spacing: 3) {
                        Text(action)
                        Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                    .padding(.vertical, 6).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// The main thing to do on a screen: full width, green, springs under the finger.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(.white.opacity(enabled ? 1 : 0.75))
            .frame(maxWidth: .infinity).frame(minHeight: 54)
            .background(Theme.fill.opacity(enabled ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Springs down a little under the finger.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}
