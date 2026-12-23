import SpriteKit
import SwiftUI

/// A scene that follows the phone. Holds the clock, the tilt and the rules for staying still.
class LivingScene: SKScene {
    /// Reduce Motion: one still picture.
    var still = false { didSet { if still, !oldValue { rest(); redraw() } } }
    var night = false { didSet { if night != oldValue { look(); redraw() } } }
    /// Out of sight: stops once there's a picture to leave on screen.
    var parked = false { didSet { if parked != oldValue { park() } } }
    private var drawn = 0
    private(set) var clock: Double = 0
    private var last: TimeInterval?
    /// Shared by every scene, so the fish carry on where they were when you change tabs.
    private static let began = CACurrentMediaTime()

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        build()
        look()
        layout()
        advance(0, SceneMotion.Reading())
    }
    required init?(coder: NSCoder) { nil }

    /// Makes the sprites, once.
    func build() {}
    /// Puts on the day or night pictures.
    func look() {}
    /// Fits everything to the size.
    func layout() {}
    func advance(_ time: Double, _ motion: SceneMotion.Reading) {}
    /// Upright and calm, for the still picture.
    func rest() {}

    /// Lets a stopped scene draw what changed.
    func redraw() {
        drawn = 0
        view?.isPaused = false
    }

    private func park() { view?.isPaused = parked && drawn > 2 }

    override func didFinishUpdate() {
        super.didFinishUpdate()
        drawn = min(drawn + 1, 10)
        if parked { park() }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard size != oldSize, size.width > 1, size.height > 1 else { return }
        layout()
        advance(0, SceneMotion.Reading())
        redraw()
    }

    override func update(_ now: TimeInterval) {
        guard !still else { return }
        let time = min(0.05, max(0, now - (last ?? now)))
        last = now
        clock = CACurrentMediaTime() - Self.began
        let orientation = view?.window?.windowScene?.interfaceOrientation ?? .portrait
        advance(time, SceneMotion.shared.read(in: orientation))
    }
}

/// A double tap on a scene: food in the tank, a wish lantern in the market.
struct Treat: Equatable {
    var count: Int
    /// Where, from 0 to 1, from the bottom left.
    var x, y: Double
}

/// Shows a living scene, and stops it whenever it's out of sight.
struct SceneCanvas<Content: LivingScene>: UIViewRepresentable {
    var running = true
    /// Behind a page, half the frames and a softer picture are enough, and spare the battery.
    var quiet = false
    let make: (CGSize) -> Content
    var update: (Content) -> Void = { _ in }

    @MainActor
    final class Holder {
        var scene: Content?
        var listening = false
        func listen(_ on: Bool) {
            guard on != listening else { return }
            listening = on
            if on { SceneMotion.shared.start() } else { SceneMotion.shared.stop() }
        }
    }

    func makeCoordinator() -> Holder { Holder() }

    func makeUIView(context: Context) -> SKView {
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 320, height: 320))
        view.allowsTransparency = true
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.preferredFramesPerSecond = pace
        if quiet { view.contentScaleFactor = 2 }
        let scene = make(view.bounds.size)
        apply(to: scene, context)
        context.coordinator.scene = scene
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ view: SKView, context: Context) {
        guard let scene = context.coordinator.scene else { return }
        apply(to: scene, context)
        let still = context.environment.accessibilityReduceMotion
        view.preferredFramesPerSecond = still ? 5 : pace
        context.coordinator.listen(running && !still)
    }

    private var pace: Int { quiet || ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60 }

    private func apply(to scene: Content, _ context: Context) {
        // Out of sight it stops altogether; Reduce Motion keeps drawing one still picture, slowly.
        scene.parked = !running
        scene.still = context.environment.accessibilityReduceMotion
        scene.night = context.environment.colorScheme == .dark
        update(scene)
    }

    static func dismantleUIView(_ view: SKView, coordinator: Holder) {
        coordinator.listen(false)
        view.presentScene(nil)
    }
}

/// Tells holding from double-tapping. A tap is over long before a hold begins, so the two never mix, and the page
/// still scrolls under a moving finger.
struct SceneTouches: UIViewRepresentable {
    /// Where the finger is while it holds; nil once it lifts.
    let hold: (CGFloat?) -> Void
    let doubleTap: (CGPoint) -> Void

    @MainActor
    final class Receiver: NSObject {
        var hold: (CGFloat?) -> Void = { _ in }
        var doubleTap: (CGPoint) -> Void = { _ in }

        @objc func held(_ gesture: UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began, .changed: hold(gesture.location(in: gesture.view).x)
            default: hold(nil)
            }
        }
        @objc func tapped(_ gesture: UITapGestureRecognizer) { doubleTap(gesture.location(in: gesture.view)) }
    }

    func makeCoordinator() -> Receiver { Receiver() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Receiver.held))
        hold.minimumPressDuration = 0.22
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Receiver.tapped))
        tap.numberOfTapsRequired = 2
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.hold = hold
        context.coordinator.doubleTap = doubleTap
    }
}

/// What's behind a tab: plain colour, or the style's living scene on the tab you're looking at.
struct SceneBackground: View {
    let tab: AppTab
    @EnvironmentObject private var router: AppRouter
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    private var running: Bool { router.shows(tab) && phase == .active }

    var body: some View {
        ZStack {
            Theme.background
            if Theme.style.isScenic {
                GeometryReader { geo in
                    Image(picture).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height, alignment: .bottom).clipped()
                }
                if router.tab == tab {
                    switch Theme.style {
                    case .aquarium: SceneCanvas(running: running, quiet: true) { ReefScene(size: $0) }
                    default: SceneCanvas(running: running, quiet: true) { StreetScene(size: $0) }
                    }
                }
                // Keeps words on the page readable; clears towards the bottom, where the scenery is.
                LinearGradient(stops: [.init(color: Theme.background.opacity(veil), location: 0),
                                       .init(color: Theme.background.opacity(veil), location: 0.6),
                                       .init(color: Theme.background.opacity(veil * 0.35), location: 0.95)], startPoint: .top, endPoint: .bottom)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var picture: String {
        Theme.style == .market ? "MarketNight" : scheme == .dark ? "AquaNight" : "AquaDay"
    }
    private var veil: Double { Theme.style == .market ? 0.5 : scheme == .dark ? 0.24 : 0.42 }
}

extension SKTexture {
    /// A soft round light.
    static let glow: SKTexture = {
        let size = CGSize(width: 128, height: 128)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.35).cgColor, UIColor.white.withAlphaComponent(0).cgColor]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.35, 1]) else { return }
            context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 64, y: 64), startRadius: 0,
                                                 endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: [])
        }
        return SKTexture(image: image)
    }()
}

extension SKSpriteNode {
    /// Covers `size` from the bottom up, keeping the picture's shape.
    func cover(_ size: CGSize, margin: CGFloat = 0) {
        guard let picture = texture?.size(), picture.width > 0 else { return }
        let scale = max((size.width + margin * 2) / picture.width, (size.height + margin * 2) / picture.height)
        self.size = CGSize(width: picture.width * scale, height: picture.height * scale)
        anchorPoint = CGPoint(x: 0.5, y: 0)
        position = CGPoint(x: size.width / 2, y: -margin)
    }
}
