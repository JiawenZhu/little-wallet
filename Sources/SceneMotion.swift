import CoreMotion
import UIKit

/// How the phone is held and shaken, for the living themes. Read each frame by the scene on screen; the sensors
/// only run while a scene is showing. Nothing is saved.
@MainActor
final class SceneMotion {
    static let shared = SceneMotion()
    private let manager = CMMotionManager()
    private var users = 0

    struct Reading: Equatable {
        /// Which way is down on the screen, in radians: 0 upright, positive when the right side dips.
        var tilt = 0.0
        /// A push to the right, in g.
        var push = 0.0
        /// How hard it's being shaken, in g.
        var shake = 0.0
    }

    func start() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 60
        manager.startDeviceMotionUpdates()
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { manager.stopDeviceMotionUpdates() }
    }

    func read(in orientation: UIInterfaceOrientation) -> Reading {
        #if DEBUG
        // `-demo-tilt 0.3` rocks the simulator, which has no sensors.
        let rock = UserDefaults.standard.double(forKey: "demo-tilt")
        if rock != 0 { return Reading(tilt: rock * sin(CACurrentMediaTime() * 1.3)) }
        #endif
        guard let motion = manager.deviceMotion else { return Reading() }
        return Self.reading(gravity: (motion.gravity.x, motion.gravity.y),
                            moved: (motion.userAcceleration.x, motion.userAcceleration.y), orientation: orientation)
    }

    /// Turns the phone's own axes into the screen's.
    static func reading(gravity: (Double, Double), moved: (Double, Double), orientation: UIInterfaceOrientation) -> Reading {
        func turn(_ v: (Double, Double)) -> (x: Double, y: Double) {
            switch orientation {
            // Home side on the right: the screen's right is the phone's bottom.
            case .landscapeRight: return (-v.1, v.0)
            case .landscapeLeft: return (v.1, -v.0)
            case .portraitUpsideDown: return (-v.0, -v.1)
            default: return (v.0, v.1)
            }
        }
        let g = turn(gravity), a = turn(moved)
        // Lying flat there's no sideways "down", so the tilt fades out instead of spinning.
        let across = (g.x * g.x + g.y * g.y).squareRoot()
        let sideways = max(-1, min(1, g.x / max(across, 0.5)))
        return Reading(tilt: asin(sideways), // Core Motion reports the pull you feel, which points away from the push.
                       push: max(-2, min(2, -a.x)), shake: min(2, (a.x * a.x + a.y * a.y).squareRoot()))
    }
}

/// The top of the water in a tank: columns that pull level with gravity and pass their waves along.
struct WaterSurface {
    /// Each column above (or below) the still level, in points, left to right.
    private(set) var heights: [Double]
    private var speeds: [Double]
    var width: Double

    init(width: Double, columns: Int = 40) {
        self.width = width
        heights = Array(repeating: 0, count: columns)
        speeds = heights
    }

    /// `tilt` in radians, `push` sideways in g.
    mutating func step(_ time: Double, tilt: Double, push: Double = 0) {
        guard time > 0, heights.count > 2 else { return }
        let steps = max(1, Int((min(time, 0.1) * 120).rounded(.up))), dt = min(time, 0.1) / Double(steps)
        let slope = tan(max(-0.5, min(0.5, tilt)))
        let last = heights.count - 1
        for _ in 0..<steps {
            // How far each column is from level. Waves travel in this, so the water ends up flat right to the glass.
            let off = heights.indices.map { heights[$0] - slope * (Double($0) / Double(last) - 0.5) * width }
            for i in 0...last {
                let x = Double(i) / Double(last) - 0.5
                let left = off[max(0, i - 1)], right = off[min(last, i + 1)]
                let pull = -42 * off[i] + 700 * (left + right - 2 * off[i])
                // Water piles up behind a push.
                speeds[i] += (pull - 1.5 * speeds[i] - push * 1500 * x) * dt
            }
            for i in 0...last { heights[i] += speeds[i] * dt }
            // The tank never gains or loses water.
            let extra = heights.reduce(0, +) / Double(heights.count)
            for i in 0...last { heights[i] -= extra }
        }
    }

    /// A finger or a drop at `x`, from 0 to 1.
    mutating func splash(at x: Double, _ force: Double) {
        let last = Double(heights.count - 1)
        for i in heights.indices {
            let far = (Double(i) / last - x) * 12
            speeds[i] -= force * exp(-far * far)
        }
    }

    func height(at x: Double) -> Double {
        let at = max(0, min(1, x)) * Double(heights.count - 1), i = Int(at)
        let next = min(heights.count - 1, i + 1)
        return heights[i] + (heights[next] - heights[i]) * (at - Double(i))
    }
}

/// A lantern on its string.
struct Pendulum {
    private(set) var angle = 0.0
    private var speed = 0.0
    /// Longer strings swing slower.
    var pace = 5.0

    init(pace: Double = 5) { self.pace = pace }

    mutating func step(_ time: Double, tilt: Double, push: Double = 0) {
        let steps = max(1, Int((min(time, 0.1) * 120).rounded(.up))), dt = min(time, 0.1) / Double(steps)
        for _ in 0..<steps {
            speed += (-pace * pace * sin(angle - tilt) - 0.9 * speed - push * 26) * dt
            angle += speed * dt
        }
        angle = max(-1.2, min(1.2, angle))
    }

    mutating func nudge(_ force: Double) { speed += force }
}

/// How full the tank is: the line on the glass is all of last month.
enum TankLevel {
    static let empty = 0.26, line = 0.8, brim = 0.93

    /// From 0, the sand, to 1, the top of the glass.
    static func fill(spent: Double, lastMonth: Double) -> Double {
        guard spent > 0 else { return empty }
        // Nothing to compare with yet: half full.
        guard lastMonth > 0 else { return 0.55 }
        return min(brim, empty + (line - empty) * spent / lastMonth)
    }
}
