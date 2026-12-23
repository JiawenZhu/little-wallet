import SwiftUI
import UIKit

/// The looks you can choose. Each has its own colours; Aquarium and Night Market also have a living scene.
enum AppStyle: String, CaseIterable, Identifiable {
    case classic, aquarium, market
    static let key = "app-style"
    static var saved: AppStyle { UserDefaults.standard.string(forKey: key).flatMap(AppStyle.init) ?? .classic }
    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .aquarium: return "Aquarium"
        case .market: return "Night Market"
        }
    }

    var detail: String {
        switch self {
        case .classic: return "Warm paper and stitched leather"
        case .aquarium: return "Your month fills a tank. Tilt to make waves"
        case .market: return "A lantern for each thing you spend on. Tilt to swing them"
        }
    }

    /// Has a moving scene behind the tabs.
    var isScenic: Bool { self != .classic }

    /// Night Market is always night. The others follow the Appearance setting.
    func scheme(_ appearance: Appearance) -> ColorScheme? { self == .market ? .dark : appearance.scheme }

    /// Its colours, whichever style is on.
    var colors: Palette {
        switch self {
        case .classic: return .classic
        case .aquarium: return .aquarium
        case .market: return .market
        }
    }
}

/// One look's colours, each with a light and a dark value. Exports always use the light ones.
struct Palette {
    let background, card, glass, ink, secondary, accent, fill, softAccent, line, coral, coralFill, softCoral, danger: Color
    let hero: LinearGradient

    static let classic = Palette(
        background: dynamic("#F6F2EA", "#111411"), card: dynamic("#FFFEFB", "#1C211D"), glass: dynamic("#FFFEFB", "#1C211D"),
        ink: dynamic("#1D2821", "#F2F1EA"), secondary: dynamic("#5D675E", "#A5AEA4"),
        accent: dynamic("#2F5D46", "#8FCBA6"), fill: dynamic("#2F5D46", "#36704F"), softAccent: dynamic("#E1ECDE", "#243429"),
        line: dynamic("#E4DFD3", "#323A33"), coral: dynamic("#A94A26", "#F2A07C"), coralFill: dynamic("#C65F38", "#B8552F"),
        softCoral: dynamic("#FBE8DD", "#3A2820"), danger: dynamic("#B23A2E", "#F28B7F"),
        hero: gradient("#3B7356", "#24493A", "#1A352B"))

    static let aquarium = Palette(
        background: dynamic("#E6F5F7", "#071A26"), card: dynamic("#FCFFFF", "#10293A"), glass: dynamic("#FCFFFF", "#0D2536", 0.84, 0.8),
        ink: dynamic("#08293A", "#ECF8FB"), secondary: dynamic("#33596A", "#A9CBD6"),
        accent: dynamic("#075E78", "#7FDCEB"), fill: dynamic("#0A6580", "#0F7187"), softAccent: dynamic("#D3EEF3", "#153A4C"),
        line: dynamic("#C5E1E7", "#234557"), coral: dynamic("#B34722", "#FFA37D"), coralFill: dynamic("#C4532B", "#B8502C"),
        softCoral: dynamic("#FFE7DC", "#432A24"), danger: dynamic("#AE3028", "#FF968A"),
        hero: gradient("#0F7D96", "#0A5570", "#083A52"))

    static let market = Palette(
        background: dynamic("#FBF1E6", "#17101F"), card: dynamic("#FFFCF7", "#281C31"), glass: dynamic("#FFFCF7", "#22172B", 1, 0.86),
        ink: dynamic("#2E1B28", "#FFF3E2"), secondary: dynamic("#6E5562", "#CDB6BF"),
        accent: dynamic("#A8361F", "#FFC46B"), fill: dynamic("#B23C22", "#B5402A"), softAccent: dynamic("#FBE3D2", "#43293A"),
        line: dynamic("#EBD9C8", "#46344D"), coral: dynamic("#A8361F", "#FF9E7A"), coralFill: dynamic("#B23C22", "#B5402A"),
        softCoral: dynamic("#FBE3D2", "#4A2A2C"), danger: dynamic("#AB2A2A", "#FF8F88"),
        hero: gradient("#5A2A3E", "#3A1D37", "#24152D"))

    private static func gradient(_ hexes: String...) -> LinearGradient {
        LinearGradient(colors: hexes.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func dynamic(_ light: String, _ dark: String, _ lightAlpha: CGFloat = 1, _ darkAlpha: CGFloat = 1) -> Color {
        let light = UIColor(Color(hex: light)).withAlphaComponent(lightAlpha), dark = UIColor(Color(hex: dark)).withAlphaComponent(darkAlpha)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// Little Wallet's look. Every screen takes its colours, corners and buttons from here, so a change in one place,
/// or another style, reaches all of them.
enum Theme {
    /// The style in use. Set by the app before it draws; changing it rebuilds the screens.
    static var style = AppStyle.classic { didSet { palette = style.colors } }
    private static var palette = Palette.classic

    /// The page behind everything.
    static var background: Color { palette.background }
    /// Raised surfaces: rows, chips, buttons.
    static var card: Color { palette.card }
    /// Cards on a page: lets a little of a living scene through.
    static var glass: Color { palette.glass }
    static var ink: Color { palette.ink }
    static var secondary: Color { palette.secondary }
    /// The main colour for words and icons.
    static var accent: Color { palette.accent }
    /// The main colour behind white words: buttons and selected chips.
    static var fill: Color { palette.fill }
    static var softGreen: Color { palette.softAccent }
    /// Quiet words straight on a page. Darker over a living scene, where the page isn't plain.
    static var onPage: Color { style.isScenic ? palette.ink.opacity(0.88) : palette.secondary }
    static var line: Color { palette.line }
    /// The warm second colour: things that need you, money still owed.
    static var coral: Color { palette.coral }
    static var coralFill: Color { palette.coralFill }
    static var softCoral: Color { palette.softCoral }
    static var danger: Color { palette.danger }
    /// The deep colour behind white totals, the same in light and dark.
    static var hero: LinearGradient { palette.hero }

    enum Radius {
        static let small: CGFloat = 14
        static let medium: CGFloat = 20
        static let large: CGFloat = 26
    }

    /// Money and big numbers.
    static func number(_ size: CGFloat, weight: Font.Weight = .bold) -> Font { .system(size: size, weight: weight, design: .rounded) }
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
        background(Theme.glass, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.045), radius: 14, y: 6)
    }

    /// A tab's page: the style's living scene, or plain colour. Only the tab you're on moves.
    func pageBackground(_ tab: AppTab) -> some View { background(SceneBackground(tab: tab).ignoresSafeArea()) }

    /// A soft halo behind words that sit straight on a living scene.
    @ViewBuilder
    func readableOnScene() -> some View {
        if Theme.style.isScenic {
            shadow(color: Theme.background.opacity(0.9), radius: 3).shadow(color: Theme.background.opacity(0.8), radius: 9)
        } else { self }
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
        .readableOnScene()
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
