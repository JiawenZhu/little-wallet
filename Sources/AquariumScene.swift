import SpriteKit
import SwiftUI

/// One fish. It's a flat picture bent a little every frame, so the tail sweeps and the body follows.
final class Fish: SKSpriteNode {
    enum Kind: String, CaseIterable {
        case clown = "FishClown", tang = "FishTang", yellow = "FishYellow", idol = "FishIdol", tetra = "FishTetra", turtle = "FishTurtle"
    }

    let kind: Kind
    /// Which way it faces: 1 right, -1 left, and between while it turns.
    var facing: CGFloat = 1
    var beat: Double = .random(in: 0...6)
    /// Seconds left of a mouthful, and of being pleased about it.
    var gulp = 0.0, joy = 0.0
    private static let columns = 7

    init(_ kind: Kind, length: CGFloat) {
        self.kind = kind
        let texture = SKTexture(imageNamed: kind.rawValue)
        let picture = texture.size()
        super.init(texture: texture, color: .clear, size: CGSize(width: length, height: length * picture.height / max(1, picture.width)))
        subdivisionLevels = 2
    }
    required init?(coder: NSCoder) { nil }

    /// `effort` 1 is cruising.
    func swim(_ time: Double, effort: Double) {
        beat += time * (kind == .turtle ? 2.2 : 7) * effort
        let n = Self.columns
        var from: [SIMD2<Float>] = [], to: [SIMD2<Float>] = []
        for row in 0...1 {
            var x: Float = 0
            for column in 0...n {
                let along = Float(column) / Float(n)
                // Strongest at the tail, on the left of the picture, and nothing at the nose.
                let bend = pow(1 - along, 2)
                from.append(SIMD2(along, Float(row)))
                let sweep = Float(sin(beat + Double(along) * 3.2))
                let lift = bend * sweep * (kind == .turtle ? 0.03 : 0.05)
                to.append(SIMD2(x, Float(row) + lift))
                // A tail swinging towards you looks shorter.
                x += (1 / Float(n)) * (1 - bend * 0.3 * abs(sweep) * (kind == .turtle ? 0.3 : 1))
            }
            // Keep the nose where it is.
            let short = 1 - to[to.count - 1].x
            for i in (to.count - n - 1)..<to.count { to[i].x += short }
        }
        warpGeometry = SKWarpGeometryGrid(columns: n, rows: 1, sourcePositions: from, destinationPositions: to)
        gulp = max(0, gulp - time)
        joy = max(0, joy - time)
        yScale = 1 + 0.16 * sin(gulp / 0.22 * .pi)
        xScale = abs(facing) < 0.12 ? (facing < 0 ? -0.12 : 0.12) : facing
    }
}

/// Clear water: the picture bends gently, sunlight dances on the sand.
enum WaterShader {
    static func make(sun: Float) -> SKShader {
        let shader = SKShader(source: """
        void main() {
            vec2 uv = v_tex_coord;
            float t = u_clock;
            float deep = 1.0 - smoothstep(0.05, 0.34, uv.y);
            vec2 bent = uv + vec2(sin(uv.y * 26.0 + t * 0.9) + sin(uv.y * 47.0 - t * 1.4) * 0.5,
                                  cos(uv.x * 19.0 + t * 0.8)) * 0.0022;
            vec4 color = texture2D(u_texture, clamp(bent, 0.002, 0.998));
            // The sand lies flat, so its light is squashed towards the back.
            vec2 p = mod(vec2(uv.x * 2.0, uv.y * mix(2.6, 7.0, deep)) * 6.2831, 6.2831) - 250.0;
            vec2 i = p;
            float c = 1.0;
            for (int n = 0; n < 4; n++) {
                float s = t * 0.55 * (1.0 - 3.5 / float(n + 1));
                i = p + vec2(cos(s - i.x) + sin(s + i.y), sin(s - i.y) + cos(s + i.x));
                c += 1.0 / length(vec2(p.x / (sin(i.x + s) / 0.005), p.y / (cos(i.y + s) / 0.005)));
            }
            c = 1.17 - pow(c / 4.0, 1.4);
            float light = clamp(pow(abs(c), 8.0), 0.0, 1.0);
            // Slow beams from above.
            float beam = sin((uv.x + uv.y * 0.35) * 15.0 + t * 0.32) * sin((uv.x + uv.y * 0.22) * 23.0 - t * 0.21);
            float glow = light * (0.05 + deep * 0.34) + max(beam, 0.0) * 0.1 * smoothstep(0.25, 1.0, uv.y);
            gl_FragColor = vec4(min(color.rgb + vec3(0.8, 1.0, 0.95) * glow * u_sun, 1.0), 1.0);
        }
        """)
        shader.uniforms = [SKUniform(name: "u_clock", float: 0), SKUniform(name: "u_sun", float: sun)]
        return shader
    }
}

/// Behind the pages: the open reef, with fish crossing at different depths.
final class ReefScene: LivingScene {
    private struct Lane {
        let fish: Fish
        /// How high it swims, from 0 to 1; points a second; where it starts; how near it is.
        let height, speed, start, near: Double
        let right: Bool
    }

    private let water = SKSpriteNode()
    private var lanes: [Lane] = []
    private var drift = 0.0

    override func build() {
        water.zPosition = -10
        addChild(water)
        func lane(_ kind: Fish.Kind, _ length: CGFloat, _ height: Double, _ speed: Double, _ start: Double, _ near: Double, right: Bool) {
            let fish = Fish(kind, length: length)
            fish.zPosition = near * 5
            fish.facing = right ? 1 : -1
            addChild(fish)
            lanes.append(Lane(fish: fish, height: height, speed: speed, start: start, near: near, right: right))
        }
        lane(.tetra, 34, 0.93, 17, 0.15, 0.1, right: true)
        lane(.tetra, 30, 0.915, 17, 0.07, 0.1, right: true)
        lane(.tetra, 32, 0.945, 17, 0.02, 0.1, right: true)
        lane(.turtle, 116, 0.6, 13, 0.55, 0.9, right: false)
        lane(.yellow, 62, 0.4, 21, 0.3, 0.6, right: true)
        lane(.idol, 74, 0.28, 16, 0.75, 0.8, right: false)
        lane(.tang, 70, 0.17, 24, 0.5, 1, right: true)
        lane(.clown, 58, 0.075, 15, 0.35, 1, right: false)
    }

    override func look() {
        water.texture = SKTexture(imageNamed: night ? "AquaNight" : "AquaDay")
        water.shader = WaterShader.make(sun: night ? 0.45 : 0.8)
        for lane in lanes {
            // Far fish take on the water's colour.
            lane.fish.color = UIColor(Color(hex: night ? "#0B3A5C" : "#3FC3DC"))
            lane.fish.colorBlendFactor = (1 - lane.near) * 0.55 + (night ? 0.22 : 0)
        }
        layout()
    }

    override func rest() { drift = 0; advance(0, SceneMotion.Reading()) }
    override func layout() { if water.texture != nil { water.cover(size, margin: 14) } }

    override func advance(_ time: Double, _ motion: SceneMotion.Reading) {
        drift += (motion.tilt - drift) * min(1, time * 4)
        water.position.x = size.width / 2 + CGFloat(drift * 14)
        water.shader?.uniformNamed("u_clock")?.floatValue = Float(clock)
        for lane in lanes {
            // Worked out from the clock alone, so every tab shows the same fish in the same place.
            let room = Double(size.width) + 260
            let gone = (lane.start * room + clock * lane.speed).truncatingRemainder(dividingBy: room)
            let x = lane.right ? gone - 130 : room - gone - 130
            let y = lane.height * Double(size.height) + sin(clock * 0.5 + lane.start * 9) * 12
            lane.fish.position = CGPoint(x: x + drift * 46 * lane.near, y: y)
            lane.fish.swim(time, effort: 0.8 + lane.speed / 60)
            lane.fish.zRotation = cos(clock * 0.5 + lane.start * 9) * 0.05 * (lane.right ? 1 : -1)
        }
    }
}

/// The month's tank: the water stands as high as what you've spent, stays level when you tilt, and has fish in it.
final class TankScene: LivingScene {
    /// How full, from 0 to 1.
    var fill = TankLevel.empty {
        didSet {
            guard fill != oldValue else { return }
            if still || parked { shownFill = fill; advance(0, SceneMotion.Reading()); redraw() }
            // New depth to explore.
            if abs(fill - oldValue) > 0.08 { for i in swimmers.indices { swimmers[i].wait = .random(in: 0...1.2) } }
        }
    }
    /// The empty part of the tank, the same colour as the card above it.
    static func airColor(night: Bool) -> Color { Color(hex: night ? "#0A2F44" : "#0B5872") }
    /// Where a finger is on the glass, from 0 to 1.
    var finger: Double? {
        didSet {
            guard let finger, finger != oldValue, !still else { return }
            surface.splash(at: finger, 34)
        }
    }

    /// A double tap: a pinch of food where you tapped.
    var treat: Treat? {
        didSet { if let treat, treat != oldValue, !still { feed(at: treat) } }
    }
    private struct Flake {
        enum Stage { case falling, floating, sinking, resting }
        let node: SKSpriteNode
        var stage = Stage.falling
        var fall: CGFloat = 0
        /// Seconds left in this stage.
        var time: Double
        let sway: Double
    }
    private var flakes: [Flake] = []
    var flakesLeft: Int { flakes.count }
    private(set) var eaten = 0

    private struct Swimmer {
        let fish: Fish
        var goal: CGPoint
        var speed: CGVector = .zero
        var wait: Double
        let pace: CGFloat
    }

    private let reef = SKSpriteNode()
    private let air = SKShapeNode()
    private let top = SKShapeNode()
    private let edge = SKShapeNode()
    private var swimmers: [Swimmer] = []
    private var bubbles: [(node: SKSpriteNode, speed: CGFloat, sway: Double)] = []
    private var surface = WaterSurface(width: 340)
    private var shownFill = TankLevel.empty

    override func build() {
        shownFill = fill
        reef.zPosition = -10
        air.zPosition = 6; air.lineWidth = 0
        top.zPosition = 7; top.lineWidth = 0
        edge.zPosition = 8; edge.lineWidth = 1.6; edge.lineCap = .round
        [reef, air, top, edge].forEach(addChild)
        for (kind, length, pace) in [(Fish.Kind.idol, 62.0, 26.0), (.tang, 56, 34), (.yellow, 46, 30), (.clown, 44, 28), (.tetra, 27, 40), (.tetra, 25, 42), (.tetra, 26, 38)] {
            let fish = Fish(kind, length: length)
            fish.position = CGPoint(x: .random(in: 0.12...0.88) * size.width, y: .random(in: 0.08...0.22) * size.height)
            fish.facing = Bool.random() ? 1 : -1
            fish.zPosition = CGFloat.random(in: 0...4)
            addChild(fish)
            swimmers.append(Swimmer(fish: fish, goal: fish.position, wait: .random(in: 0...2), pace: pace))
        }
        for _ in 0..<9 {
            let bubble = SKSpriteNode(texture: Self.bubble, size: CGSize(width: 1, height: 1))
            let width = CGFloat.random(in: 3...7)
            bubble.size = CGSize(width: width, height: width)
            bubble.position = CGPoint(x: .random(in: 0...1) * size.width, y: .random(in: 0...0.2) * size.height)
            bubble.zPosition = 5
            addChild(bubble)
            bubbles.append((bubble, .random(in: 16...34), .random(in: 0...6)))
        }
    }

    private static let bubble: SKTexture = {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { context in
            let ring = CGRect(x: 2, y: 2, width: 20, height: 20)
            UIColor.white.withAlphaComponent(0.16).setFill(); context.cgContext.fillEllipse(in: ring)
            UIColor.white.withAlphaComponent(0.75).setStroke(); context.cgContext.setLineWidth(1.6); context.cgContext.strokeEllipse(in: ring)
            UIColor.white.setFill(); context.cgContext.fillEllipse(in: CGRect(x: 7, y: 6, width: 5, height: 5))
        }
        return SKTexture(image: image)
    }()

    override func look() {
        reef.texture = SKTexture(imageNamed: night ? "AquaNight" : "AquaDay")
        reef.shader = WaterShader.make(sun: night ? 0.6 : 0.9)
        air.fillColor = UIColor(Self.airColor(night: night))
        top.fillColor = UIColor(Color(hex: night ? "#3FB5CF" : "#B9F3FA")).withAlphaComponent(night ? 0.5 : 0.62)
        edge.strokeColor = UIColor.white.withAlphaComponent(night ? 0.75 : 0.95)
        swimmers.forEach { $0.fish.color = UIColor(Color(hex: "#0B3A5C")); $0.fish.colorBlendFactor = night ? 0.15 : 0 }
        layout()
    }

    override func rest() {
        surface = WaterSurface(width: Double(size.width))
        shownFill = fill
        advance(0, SceneMotion.Reading())
    }

    /// A wider tank spreads everyone out.
    override func didChangeSize(_ oldSize: CGSize) {
        if oldSize.width > 1, oldSize.height > 1, size.width > 1, size.height > 1 {
            let x = size.width / oldSize.width, y = size.height / oldSize.height
            for i in swimmers.indices {
                swimmers[i].fish.position.x *= x; swimmers[i].fish.position.y *= y
                swimmers[i].goal.x *= x; swimmers[i].goal.y *= y
            }
            for bubble in bubbles { bubble.node.position.x *= x; bubble.node.position.y *= y }
        }
        super.didChangeSize(oldSize)
    }

    override func layout() {
        guard reef.texture != nil else { return }
        reef.cover(size, margin: 8)
        surface.width = Double(size.width)
    }

    override func advance(_ time: Double, _ motion: SceneMotion.Reading) {
        let before = shownFill
        shownFill += (fill - shownFill) * (time > 0 ? min(1, time * 2.6) : 0)
        // Water pouring in or out stirs the top.
        if abs(shownFill - before) > 0.0008 { surface.splash(at: .random(in: 0.1...0.9), .random(in: 2...10)) }
        surface.step(time, tilt: motion.tilt, push: motion.push)
        reef.shader?.uniformNamed("u_clock")?.floatValue = Float(clock)
        drawSurface(motion.tilt)
        let places = swimmers.map(\.fish.position)
        drop(time)
        let meals = share(places)
        for i in swimmers.indices { steer(&swimmers[i], i, places, meals[i], time, motion) }
        eat()
        for i in bubbles.indices { rise(i, time) }
    }

    private func level(_ x: CGFloat) -> CGFloat {
        let along = Double(x / max(1, size.width))
        let ripple = sin(along * 17 + clock * 2.1) * 0.9 + sin(along * 29 - clock * 2.9) * 0.5
        return size.height * shownFill + CGFloat(surface.height(at: along) + ripple)
    }

    private func drawSurface(_ tilt: Double) {
        // Right up to both walls.
        let count = max(2, Int(size.width / 6))
        let points = (0...count).map { i in
            let x = -2 + (size.width + 4) * CGFloat(i) / CGFloat(count)
            return CGPoint(x: x, y: level(x))
        }
        guard let first = points.first, let end = points.last else { return }
        // The far edge of the water, seen through the near glass.
        let back = points.map { point in
            CGPoint(x: point.x, y: size.height * shownFill + 8 + (level(size.width - point.x) - size.height * shownFill) * -0.55)
        }
        let line = CGMutablePath(); line.addLines(between: points)
        edge.path = line
        let sheet = CGMutablePath(); sheet.addLines(between: points + back.reversed()); sheet.closeSubpath()
        top.path = sheet
        let sky = CGMutablePath()
        sky.addLines(between: zip(points, back).map { CGPoint(x: $0.x, y: max($0.y, min($1.y, $0.y + 14)) - 1) } +
                     [CGPoint(x: end.x, y: size.height + 4), CGPoint(x: first.x, y: size.height + 4)])
        sky.closeSubpath()
        air.path = sky
    }

    private func steer(_ s: inout Swimmer, _ index: Int, _ places: [CGPoint], _ meal: CGPoint?, _ time: Double, _ motion: SceneMotion.Reading) {
        let half = s.fish.size
        let ceiling = max(half.height * 0.6 + 6, size.height * fill - half.height * 0.5 - 12)
        let floor = min(ceiling, half.height * 0.5 + 8)
        s.wait -= time
        if s.wait <= 0 || hypot(s.goal.x - s.fish.position.x, s.goal.y - s.fish.position.y) < 14 {
            s.goal = CGPoint(x: .random(in: half.width * 0.6...max(half.width * 0.6 + 1, size.width - half.width * 0.6)), y: .random(in: floor...ceiling))
            s.wait = .random(in: 4...9)
        }
        var dx = s.goal.x - s.fish.position.x, dy = min(s.goal.y, ceiling) - s.fish.position.y
        let far = max(1, hypot(dx, dy))
        dx /= far; dy /= far
        var pace = s.pace
        if let meal {
            // Mouth first: stop short by most of a body length, and slow down on arrival.
            let side: CGFloat = abs(meal.x - s.fish.position.x) > half.width * 0.15 ? (meal.x > s.fish.position.x ? 1 : -1) : (s.fish.facing > 0 ? 1 : -1)
            let to = CGVector(dx: meal.x - side * half.width * 0.4 - s.fish.position.x, dy: meal.y - s.fish.position.y)
            let gap = max(1, hypot(to.dx, to.dy))
            dx = to.dx / gap; dy = to.dy / gap * 1.6
            pace = min(s.pace * 4.2, max(26, gap * 3.2))
        } else if s.fish.joy > 0 { pace *= 1.8 }
        // Curious about a finger, startled by a shake.
        if let finger, meal == nil {
            // Each takes its own spot around it.
            let spot = CGFloat(index - places.count / 2) * 26
            let toward = CGFloat(finger) * size.width + spot - s.fish.position.x
            if abs(toward) > 30 { dx = toward > 0 ? 1 : -1; dy *= 0.4; pace *= 1.7 }
        }
        // Room to swim: they steer around each other.
        for (other, place) in places.enumerated() where other != index {
            let away = CGVector(dx: s.fish.position.x - place.x, dy: s.fish.position.y - place.y)
            let near = 1 - hypot(away.dx, away.dy * 1.4) / 52
            guard near > 0 else { continue }
            // Closer together over food, but not on top of each other.
            let manners: CGFloat = meal == nil ? 1 : 0.8
            dx += (away.dx >= 0 ? 0.5 : -0.5) * near * manners
            dy += (away.dy >= 0 ? 1.6 : -1.6) * near * manners
        }
        pace *= 1 + CGFloat(motion.shake) * 3
        let ease = CGFloat(min(1, time * (meal == nil ? 1.8 : 5)))
        s.speed.dx += (dx * pace - s.speed.dx) * ease
        s.speed.dy += (dy * pace * 0.55 - s.speed.dy) * ease
        s.fish.position.x += s.speed.dx * CGFloat(time)
        s.fish.position.y += s.speed.dy * CGFloat(time)
        s.fish.position.x = min(max(s.fish.position.x, half.width * 0.4), size.width - half.width * 0.4)
        // Never out of the water, even in a wave.
        s.fish.position.y = min(max(s.fish.position.y, floor), max(floor, level(s.fish.position.x) - half.height * (meal == nil ? 0.5 : 0.32) - 4))
        if abs(s.speed.dx) > 4 {
            let want: CGFloat = s.speed.dx > 0 ? 1 : -1
            s.fish.facing += (want - s.fish.facing) * CGFloat(min(1, time * (meal == nil ? 5 : 9)))
        }
        let lean = max(-0.35, min(0.35, atan2(s.speed.dy, max(10, abs(s.speed.dx)))))
        s.fish.zRotation = lean * (s.fish.facing > 0 ? 1 : -1)
        s.fish.swim(time, effort: 0.6 + Double(hypot(s.speed.dx, s.speed.dy)) / 45)
    }

    // MARK: - Feeding

    private func feed(at treat: Treat) {
        // Plenty is enough: the oldest crumbs make room.
        while flakes.count > 26 { flakes.removeFirst().node.removeFromParent() }
        let x = CGFloat(treat.x) * size.width
        let from = max(CGFloat(treat.y) * size.height, level(x) + 26)
        for i in 0..<10 {
            let wide = CGFloat.random(in: 6...9.5)
            let node = SKSpriteNode(texture: Self.flake, size: CGSize(width: wide, height: wide * 0.8))
            node.color = UIColor(Color(hex: ["#E8622C", "#F2A33A", "#C9452B", "#8DB14A"][i % 4])); node.colorBlendFactor = 1
            node.position = CGPoint(x: min(max(x + .random(in: -52...52), 8), size.width - 8), y: from + .random(in: 0...34))
            node.zRotation = .random(in: 0...6)
            node.zPosition = 5.5
            // In front of the empty glass while it falls.
            if node.position.y > level(node.position.x) { node.zPosition = 9 }
            addChild(node)
            flakes.append(Flake(node: node, time: .random(in: 0.15...1.1), sway: .random(in: 0...6)))
        }
    }

    private static let flake: SKTexture = {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 26, height: 20)).image { context in
            UIColor.white.setFill(); context.cgContext.fillEllipse(in: CGRect(x: 1, y: 1, width: 24, height: 18))
            UIColor.black.withAlphaComponent(0.16).setFill(); context.cgContext.fillEllipse(in: CGRect(x: 4, y: 9, width: 19, height: 9))
        }
        return SKTexture(image: image)
    }()

    /// Falls, plops, floats a moment, then sinks and rests on the sand.
    private func drop(_ time: Double) {
        guard time > 0 else { return }
        for i in flakes.indices {
            let node = flakes[i].node, top = level(node.position.x)
            switch flakes[i].stage {
            case .falling:
                flakes[i].fall += 620 * CGFloat(time)
                node.position.y -= flakes[i].fall * CGFloat(time)
                node.zRotation += CGFloat(time) * 5
                if node.position.y <= top {
                    flakes[i].stage = .floating
                    node.position.y = top; node.zPosition = 5.5
                    surface.splash(at: Double(node.position.x / max(1, size.width)), 9)
                }
            case .floating:
                node.position.y = top - 1
                flakes[i].time -= time
                if flakes[i].time <= 0 { flakes[i].stage = .sinking }
            case .sinking:
                node.position.y = min(node.position.y - 15 * CGFloat(time), top - 1)
                node.position.x = min(max(node.position.x + CGFloat(sin(clock * 2.2 + flakes[i].sway) * 9 * time), 5), size.width - 5)
                node.zRotation += CGFloat(time) * 0.8
                if node.position.y < 9 { flakes[i].stage = .resting; flakes[i].time = 7 }
            case .resting:
                flakes[i].time -= time
                node.alpha = min(1, max(0, flakes[i].time))
            }
        }
        flakes.removeAll { flake in
            guard flake.stage == .resting, flake.time <= 0 else { return false }
            flake.node.removeFromParent()
            return true
        }
    }

    /// Who goes for which flake: the nearest one that isn't already crowded.
    private func share(_ places: [CGPoint]) -> [CGPoint?] {
        let ready = flakes.filter { $0.stage != .falling }.map(\.node.position)
        guard !ready.isEmpty else { return Array(repeating: nil, count: places.count) }
        var taken = Array(repeating: 0, count: ready.count)
        return places.map { place in
            let best = ready.indices.min { a, b in
                hypot(ready[a].x - place.x, ready[a].y - place.y) + CGFloat(taken[a]) * 90 < hypot(ready[b].x - place.x, ready[b].y - place.y) + CGFloat(taken[b]) * 90
            }!
            taken[best] += 1
            return ready[best]
        }
    }

    private func eat() {
        for swimmer in swimmers where swimmer.fish.gulp <= 0 {
            let fish = swimmer.fish
            let mouth = CGPoint(x: fish.position.x + fish.facing * fish.size.width * 0.4, y: fish.position.y)
            guard let i = flakes.firstIndex(where: {
                $0.stage != .falling && abs($0.node.position.x - mouth.x) < 9 && abs($0.node.position.y - mouth.y) < max(9, fish.size.height * 0.36)
            }) else { continue }
            let node = flakes.remove(at: i).node
            eaten += 1
            fish.gulp = 0.22; fish.joy = 3
            // In it goes, with a few crumbs.
            node.run(.sequence([.group([.move(to: mouth, duration: 0.09), .scale(to: 0.1, duration: 0.11)]), .removeFromParent()]))
            for _ in 0..<3 {
                let crumb = SKSpriteNode(texture: Self.flake, size: CGSize(width: 2.6, height: 2.6))
                crumb.color = node.color; crumb.colorBlendFactor = 1
                crumb.position = mouth; crumb.zPosition = 5.5
                addChild(crumb)
                crumb.run(.sequence([.group([.moveBy(x: .random(in: -12...12), y: .random(in: -10...8), duration: 0.7), .fadeOut(withDuration: 0.7)]), .removeFromParent()]))
            }
        }
    }

    private func rise(_ i: Int, _ time: Double) {
        let (node, speed, sway) = bubbles[i]
        node.position.y += speed * CGFloat(time)
        node.position.x += CGFloat(sin(clock * 2 + sway) * 6 * time)
        if node.position.y > level(node.position.x) - 4 {
            node.position = CGPoint(x: .random(in: 0.06...0.94) * size.width, y: -.random(in: 4...120))
        }
    }
}
