import SpriteKit
import SwiftUI

/// The street at dusk: stalls flicker, the wet stones shimmer.
enum StreetShader {
    static func make() -> SKShader {
        let shader = SKShader(source: """
        void main() {
            vec2 uv = v_tex_coord;
            float t = u_clock;
            float wet = (1.0 - smoothstep(0.1, 0.22, uv.y)) * smoothstep(0.2, 0.34, uv.x) * (1.0 - smoothstep(0.66, 0.8, uv.x));
            uv += vec2(sin(uv.y * 160.0 + t * 1.6), sin(uv.x * 60.0 + t * 1.1)) * 0.0035 * wet;
            vec4 color = texture2D(u_texture, clamp(uv, 0.002, 0.998));
            // Only what's already warm and bright flickers.
            float warm = smoothstep(0.25, 0.75, color.r - color.b);
            float flicker = 0.5 + 0.25 * sin(t * 5.3 + uv.x * 21.0) + 0.25 * sin(t * 8.9 + uv.x * 13.0);
            gl_FragColor = vec4(min(color.rgb * (1.0 + warm * 0.26 * flicker), 1.0), 1.0);
        }
        """)
        shader.uniforms = [SKUniform(name: "u_clock", float: 0)]
        return shader
    }
}

/// Behind the pages: the market street, with small lights floating up into the sky.
final class StreetScene: LivingScene {
    private struct Light {
        let node, glow: SKSpriteNode
        let x, speed, start, near: Double
    }

    private let street = SKSpriteNode()
    private var lights: [Light] = []
    private var drift = 0.0

    override func build() {
        street.zPosition = -10
        addChild(street)
        let texture = SKTexture(imageNamed: "Lantern")
        for i in 0..<9 {
            let near = Double(i % 3) / 2, width = 11 + near * 15
            let glow = SKSpriteNode(texture: .glow, size: CGSize(width: width * 4.2, height: width * 4.2))
            glow.color = UIColor(Color(hex: "#FF9A3D")); glow.colorBlendFactor = 1; glow.blendMode = .add; glow.alpha = 0.32 + near * 0.12
            let node = SKSpriteNode(texture: texture, size: CGSize(width: width, height: width * texture.size().height / max(1, texture.size().width)))
            node.color = UIColor(Color(hex: "#FFB65C")); node.colorBlendFactor = 0.85; node.alpha = 0.55 + near * 0.4
            node.zPosition = 1
            glow.addChild(node)
            node.position = CGPoint(x: 0, y: -width * 0.3)
            addChild(glow)
            lights.append(Light(node: node, glow: glow, x: (Double(i) * 0.381 + 0.09).truncatingRemainder(dividingBy: 1),
                                speed: 7 + near * 9, start: (Double(i) * 0.618).truncatingRemainder(dividingBy: 1), near: near))
        }
    }

    override func look() {
        street.texture = SKTexture(imageNamed: "MarketNight")
        street.shader = StreetShader.make()
        layout()
    }

    override func rest() { drift = 0; advance(0, SceneMotion.Reading()) }
    override func layout() { if street.texture != nil { street.cover(size, margin: 14) } }

    override func advance(_ time: Double, _ motion: SceneMotion.Reading) {
        drift += (motion.tilt - drift) * min(1, time * 4)
        street.position.x = size.width / 2 + CGFloat(drift * 14)
        street.shader?.uniformNamed("u_clock")?.floatValue = Float(clock)
        let foot = Double(size.height) * 0.3, room = Double(size.height) * 0.7 + 80
        for light in lights {
            let up = (light.start * room + clock * light.speed).truncatingRemainder(dividingBy: room)
            light.glow.position = CGPoint(x: light.x * Double(size.width) + sin(clock * 0.3 + light.start * 20) * 14 + drift * 50 * (0.3 + light.near),
                                          y: foot + up)
            light.glow.setScale(1 + 0.05 * sin(clock * 3 + light.start * 30))
            // They fade in over the roofs.
            light.glow.alpha = (0.4 + light.near * 0.3) * min(1, up / 90)
            light.node.zRotation = drift * 0.6 + sin(clock * 0.8 + light.start * 12) * 0.06
        }
    }
}

/// The month's lanterns: one for each thing you spend on, brighter the more it took.
final class LanternScene: LivingScene {
    struct Lamp: Equatable {
        let category: SpendCategory
        /// Its picture, so a new one gets a new lantern.
        let icon: CategoryInfo.Icon
        /// Its part of the biggest one, from 0 to 1.
        var share: Double
    }

    var lamps: [Lamp] = [] {
        didSet {
            guard lamps != oldValue else { return }
            if lamps.map(\.category) != oldValue.map(\.category) || lamps.map(\.icon) != oldValue.map(\.icon) { hang() }
            if still || parked { settle(); redraw() }
        }
    }
    /// Where a finger is, from 0 to 1: the lanterns it passes swing.
    var finger: Double? {
        didSet {
            guard let finger, let oldValue, finger != oldValue, !still else { return }
            for i in hung.indices where abs(place(i).x / max(1, size.width) - finger) < 0.09 {
                hung[i].swing.nudge(finger > oldValue ? 1.6 : -1.6)
            }
        }
    }

    /// A double tap: a wish lantern rises from where you tapped.
    var treat: Treat? {
        didSet { if let treat, treat != oldValue, !still { wish(at: treat) } }
    }

    private func wish(at treat: Treat) {
        let start = CGPoint(x: treat.x * Double(size.width), y: treat.y * Double(size.height))
        let glow = SKSpriteNode(texture: .glow, size: CGSize(width: 96, height: 96))
        glow.color = UIColor(Color(hex: "#FFA646")); glow.colorBlendFactor = 1; glow.blendMode = .add
        glow.position = start; glow.zPosition = 6; glow.alpha = 0; glow.setScale(0.4)
        let lantern = SKSpriteNode(imageNamed: "Lantern"), shape = lantern.size
        lantern.size = CGSize(width: 24, height: 24 * shape.height / max(1, shape.width))
        lantern.color = UIColor(Color(hex: Self.paper[treat.count % Self.paper.count])); lantern.colorBlendFactor = 0.7
        lantern.position.y = -6
        glow.addChild(lantern)
        addChild(glow)
        let side: CGFloat = treat.count.isMultiple(of: 2) ? 1 : -1
        let drift = SKAction.sequence([.moveBy(x: 14 * side, y: 0, duration: 1.3), .moveBy(x: -22 * side, y: 0, duration: 1.7), .moveBy(x: 16 * side, y: 0, duration: 1.6)])
        drift.timingMode = .easeInEaseOut
        let up = SKAction.moveBy(x: 0, y: size.height - start.y + 60, duration: 4.6)
        up.timingMode = .easeIn
        glow.run(.sequence([.group([.fadeAlpha(to: 1, duration: 0.35), .scale(to: 1, duration: 0.5)]),
                            .group([up, drift, .scale(to: 0.7, duration: 4.6)]), .removeFromParent()]))
        // The others sway as it goes by.
        for i in hung.indices { hung[i].swing.nudge((Double(place(i).x) > Double(start.x) ? 0.7 : -0.7)) }
    }

    private struct Hung {
        let hook = SKNode()
        let lantern, glow: SKSpriteNode
        var swing: Pendulum
        var light = 0.0
    }

    private let street = SKSpriteNode()
    private let cord = SKShapeNode()
    private var hung: [Hung] = []

    override func build() {
        street.zPosition = -10
        cord.zPosition = 1; cord.lineWidth = 1.5; cord.strokeColor = UIColor(Color(hex: "#160C1A"))
        addChild(street); addChild(cord)
    }

    override func look() {
        street.texture = SKTexture(imageNamed: "MarketNight")
        street.shader = StreetShader.make()
        layout()
    }

    override func layout() {
        guard street.texture != nil else { return }
        street.cover(CGSize(width: size.width, height: size.height), margin: 10)
        // Higher in the picture: open sky for the lanterns, roofs and stalls at the foot.
        street.position.y = -street.size.height * 0.13
        hang()
    }

    /// Where a lantern hooks on: the cord sags in the middle.
    private func place(_ i: Int) -> CGPoint {
        let x = (Double(i) + 0.5) / Double(max(1, lamps.count))
        return CGPoint(x: x * Double(size.width), y: cordHeight(x))
    }
    private func cordHeight(_ x: Double) -> Double { Double(size.height) - 4 - 18 * 4 * x * (1 - x) }

    private func hang() {
        hung.forEach { $0.hook.removeFromParent() }
        let path = CGMutablePath()
        path.addLines(between: stride(from: 0.0, through: 1.0, by: 0.05).map { CGPoint(x: $0 * Double(size.width), y: cordHeight($0)) })
        cord.path = path
        let texture = SKTexture(imageNamed: "Lantern"), shape = texture.size()
        let slot = Double(size.width) / Double(max(1, lamps.count))
        hung = lamps.indices.map { i in
            let width = min(slot * 0.86, Double(size.height) * 0.4)
            let lantern = SKSpriteNode(texture: texture, size: CGSize(width: width, height: width * shape.height / max(1, shape.width)))
            lantern.anchorPoint = CGPoint(x: 0.5, y: 1)
            lantern.color = UIColor(Color(hex: Self.paper[i % Self.paper.count]))
            let glow = SKSpriteNode(texture: .glow, size: CGSize(width: width * 3, height: width * 3))
            glow.color = UIColor(Color(hex: "#FFA646")); glow.colorBlendFactor = 1; glow.blendMode = .add
            glow.position = CGPoint(x: 0, y: -width * 0.72)
            let one = Hung(lantern: lantern, glow: glow, swing: Pendulum(pace: 4.6 + Double(i % 3) * 0.5))
            one.hook.position = place(i); one.hook.zPosition = 2
            // Behind the paper, so its colour stays true.
            lantern.zPosition = 1; glow.zPosition = 0
            one.hook.addChild(lantern); one.hook.addChild(glow)
            if let picture = Self.emblem(lamps[i].icon) {
                let fit = width * 0.5 / max(1, picture.size.width, picture.size.height)
                let mark = SKSpriteNode(texture: SKTexture(image: picture), size: CGSize(width: picture.size.width * fit, height: picture.size.height * fit))
                mark.position = CGPoint(x: 0, y: -width * 0.72); mark.zPosition = 3
                one.hook.addChild(mark)
            }
            addChild(one.hook)
            return one
        }
        settle()
    }

    /// Silk colours for the paper, left to right.
    private static let paper = ["#FF5A3C", "#FFC23D", "#FF8A3D", "#F78FB3", "#6FD3BE"]

    /// The category's own picture, icon or emoji.
    private static func emblem(_ icon: CategoryInfo.Icon) -> UIImage? {
        switch icon {
        case .art(let name): return UIImage(named: name)
        case .symbol(let name):
            return UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 60, weight: .semibold))?
                .withTintColor(UIColor(Color(hex: "#4A1D12")), renderingMode: .alwaysOriginal)
        case .emoji(let emoji):
            let text = emoji as NSString, font: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 80)]
            let size = text.size(withAttributes: font)
            return UIGraphicsImageRenderer(size: size).image { _ in text.draw(at: .zero, withAttributes: font) }
        }
    }

    override func rest() {
        for i in hung.indices {
            hung[i].swing = Pendulum(pace: hung[i].swing.pace)
            hung[i].hook.zRotation = 0
        }
        settle()
    }

    /// Everything where it ends up, at once.
    private func settle() {
        for i in hung.indices where lamps.indices.contains(i) { hung[i].light = lamps[i].share }
        shine()
    }

    private func shine() {
        for (i, one) in hung.enumerated() {
            let flicker = 1 + 0.06 * sin(clock * 7 + Double(i) * 2.1) + 0.04 * sin(clock * 11.3 + Double(i))
            // Even an unlit one shows its colour.
            one.lantern.colorBlendFactor = 0.92
            one.lantern.alpha = 1
            one.glow.alpha = (0.04 + 0.9 * one.light) * flicker
            one.lantern.color = UIColor(Color(hex: Self.paper[i % Self.paper.count])).dimmed((0.36 + 0.64 * one.light) * (1 + (flicker - 1) * 0.5))
        }
    }

    override func advance(_ time: Double, _ motion: SceneMotion.Reading) {
        street.shader?.uniformNamed("u_clock")?.floatValue = Float(clock)
        for i in hung.indices where lamps.indices.contains(i) {
            hung[i].light += (lamps[i].share - hung[i].light) * min(1, time * 5)
            // A light breeze, never quite in step.
            let breeze = sin(clock * 0.9 + Double(i) * 0.8) * 0.045
            hung[i].swing.step(time, tilt: motion.tilt * 0.9 + breeze, push: motion.push)
            hung[i].hook.zRotation = hung[i].swing.angle
        }
        shine()
    }
}

private extension UIColor {
    func dimmed(_ amount: Double) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r * amount, green: g * amount, blue: b * amount, alpha: a)
    }
}
