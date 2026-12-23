import SwiftUI

/// The three themes as little pictures of Home. Tap one and the whole app changes.
struct StylePicker: View {
    @Binding var style: AppStyle
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        row {
            ForEach(AppStyle.allCases) { option in
                Button {
                    // The colours change first, so everything redraws in the new ones.
                    Theme.style = option
                    style = option
                } label: {
                    VStack(spacing: 8) {
                        StylePreview(style: option).frame(height: 168)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(style == option ? Theme.accent : Theme.line, lineWidth: style == option ? 3 : 1))
                            .overlay(alignment: .topTrailing) {
                                if style == option {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, Theme.fill).padding(7)
                                }
                            }
                        Text(option.title).font(.subheadline.weight(.semibold)).foregroundStyle(style == option ? Theme.accent : Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(option.title) theme. \(option.detail)")
                .accessibilityAddTraits(style == option ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("style-\(option.rawValue)")
            }
        }
        .sensoryFeedback(.selection, trigger: style)
    }
}

/// Home in miniature, in one theme's own colours whatever theme is on.
private struct StylePreview: View {
    let style: AppStyle
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width
            ZStack(alignment: .bottom) {
                backdrop.frame(width: wide, height: geo.size.height, alignment: .bottom).clipped()
                VStack(spacing: 6) {
                    hero(wide - 16).frame(height: 84).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(.white.opacity(style.isScenic ? 0.4 : 0), lineWidth: 0.75))
                    ForEach(0..<2) { _ in
                        HStack(spacing: 5) {
                            Circle().fill(style.colors.accent.opacity(0.75)).frame(width: 10, height: 10)
                            Capsule().fill(style.colors.ink.opacity(0.35)).frame(height: 4)
                            Capsule().fill(style.colors.ink.opacity(0.7)).frame(width: 14, height: 4)
                        }
                        .padding(.horizontal, 7).frame(height: 20)
                        .background(style.colors.glass, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
            }
        }
        .environment(\.colorScheme, style == .market ? .dark : scheme)
    }

    @ViewBuilder
    private var backdrop: some View {
        switch style {
        case .classic: style.colors.background
        case .aquarium: Image(scheme == .dark ? "AquaNight" : "AquaDay").resizable().scaledToFill()
        case .market: Image("MarketNight").resizable().scaledToFill()
        }
    }

    private func hero(_ wide: CGFloat) -> some View {
        ZStack {
            style.colors.hero
            switch style {
            case .classic:
                Path { path in
                    path.move(to: CGPoint(x: 8, y: 72))
                    path.addCurve(to: CGPoint(x: wide - 10, y: 40), control1: CGPoint(x: wide * 0.45, y: 68), control2: CGPoint(x: wide * 0.5, y: 44))
                }
                .stroke(Color(hex: "#F6B795"), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            case .aquarium:
                ZStack {
                    Image(scheme == .dark ? "AquaNight" : "AquaDay").resizable().scaledToFill().frame(width: wide, height: 50, alignment: .bottom).clipped()
                        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.9)).frame(height: 1.5) }
                    Image("FishClown").resizable().scaledToFit().frame(width: 27).offset(x: -wide * 0.2, y: 2)
                    Image("FishTang").resizable().scaledToFit().frame(width: 25).scaleEffect(x: -1).offset(x: wide * 0.24, y: -10)
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            case .market:
                HStack(alignment: .top, spacing: 3) {
                    ForEach(Array(["#FF6B4A", "#FFC24D", "#F7A8C4"].enumerated()), id: \.offset) { index, hex in
                        Image("Lantern").resizable().scaledToFit().colorMultiply(Color(hex: hex)).frame(height: 48)
                            .shadow(color: Color(hex: "#FFA646").opacity(0.9), radius: 7)
                            .offset(y: index == 1 ? 6 : 0)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8)
            }
            Capsule().fill(.white).frame(width: wide * 0.42, height: 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(9)
        }
    }
}
