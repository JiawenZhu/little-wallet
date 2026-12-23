import SwiftUI
import XCTest
@testable import LittleWallet

/// The living themes: water that behaves like water, and words you can read in every colour set.
@MainActor
final class ThemeTests: XCTestCase {
    func testWaterStaysLevelWithGravityAndNeverLeaks() {
        var water = WaterSurface(width: 340)
        for _ in 0..<60 { water.step(1 / 60, tilt: 0.3, push: 0.8) }
        XCTAssertEqual(water.heights.reduce(0, +), 0, accuracy: 0.001)
        for _ in 0..<900 { water.step(1 / 60, tilt: 0.3) }
        // The right side dips, so the water is deeper there: a straight line at the tilt's slope.
        XCTAssertEqual(water.height(at: 1) - water.height(at: 0), tan(0.3) * 340, accuracy: 1)
        for _ in 0..<900 { water.step(1 / 60, tilt: 0) }
        XCTAssertLessThan(water.heights.map(abs).max()!, 0.5)
    }

    func testWaterSurvivesHardShakingAndStalledFrames() {
        var water = WaterSurface(width: 340)
        for i in 0..<600 {
            water.step(i.isMultiple(of: 50) ? 3 : 1 / 60, tilt: i.isMultiple(of: 2) ? 1.5 : -1.5, push: i.isMultiple(of: 3) ? 2 : -2)
            water.splash(at: Double(i % 10) / 10, 40)
        }
        XCTAssertTrue(water.heights.allSatisfy { $0.isFinite && abs($0) < 400 })
    }

    func testFishGatherAndFinishTheirFood() {
        let tank = TankScene(size: CGSize(width: 380, height: 216))
        tank.fill = 0.8
        func run(_ seconds: Double) { for _ in 0..<Int(seconds * 60) { tank.advance(1 / 60, SceneMotion.Reading()) } }
        run(4)
        tank.treat = Treat(count: 1, x: 0.8, y: 0.9)
        XCTAssertEqual(tank.flakesLeft, 10)
        run(2.5)
        let near = tank.children.compactMap { $0 as? Fish }.filter { abs($0.position.x - 0.8 * 380) < 110 }
        XCTAssertGreaterThanOrEqual(near.count, 5)
        run(18)
        XCTAssertEqual(tank.flakesLeft, 0)
        XCTAssertGreaterThanOrEqual(tank.eaten, 8)
        // The same double tap is never served twice.
        tank.treat = Treat(count: 1, x: 0.8, y: 0.9)
        XCTAssertEqual(tank.flakesLeft, 0)
        for i in 2...20 { tank.treat = Treat(count: i, x: 0.5, y: 0.5) }
        XCTAssertLessThanOrEqual(tank.flakesLeft, 36)
    }

    func testStillTankIsLevelAndSpreadsToFit() {
        let tank = TankScene(size: CGSize(width: 320, height: 320))
        let before = tank.children.compactMap { $0 as? Fish }.map(\.position.x)
        tank.still = true
        tank.size = CGSize(width: 640, height: 216)
        let after = tank.children.compactMap { $0 as? Fish }.map(\.position.x)
        XCTAssertEqual(before.count, 7)
        for (a, b) in zip(before, after) { XCTAssertEqual(b, a * 2, accuracy: 30) }
    }

    func testWaterLagsBehindAPushToTheRight() {
        var water = WaterSurface(width: 340)
        for _ in 0..<10 { water.step(1 / 60, tilt: 0, push: 1) }
        XCTAssertGreaterThan(water.height(at: 0), water.height(at: 1))
    }

    func testLanternsHangStraightDown() {
        var lantern = Pendulum()
        for _ in 0..<900 { lantern.step(1 / 60, tilt: 0.4) }
        XCTAssertEqual(lantern.angle, 0.4, accuracy: 0.02)
    }

    func testTankLevel() {
        XCTAssertEqual(TankLevel.fill(spent: 0, lastMonth: 500), TankLevel.empty)
        XCTAssertEqual(TankLevel.fill(spent: 500, lastMonth: 500), TankLevel.line, accuracy: 0.0001)
        XCTAssertEqual(TankLevel.fill(spent: 9_000, lastMonth: 500), TankLevel.brim)
        XCTAssertLessThan(TankLevel.fill(spent: 100, lastMonth: 500), TankLevel.fill(spent: 200, lastMonth: 500))
        XCTAssertEqual(TankLevel.fill(spent: 40, lastMonth: 0), 0.55)
    }

    func testTiltFollowsTheScreenNotThePhone() {
        let still = (0.0, 0.0)
        XCTAssertEqual(SceneMotion.reading(gravity: (0, -1), moved: still, orientation: .portrait).tilt, 0, accuracy: 0.001)
        XCTAssertGreaterThan(SceneMotion.reading(gravity: (0.3, -0.95), moved: still, orientation: .portrait).tilt, 0.2)
        XCTAssertEqual(SceneMotion.reading(gravity: (0, 1), moved: still, orientation: .portraitUpsideDown).tilt, 0, accuracy: 0.001)
        // An iPad on its side is upright too, whichever side.
        XCTAssertEqual(SceneMotion.reading(gravity: (-1, 0), moved: still, orientation: .landscapeRight).tilt, 0, accuracy: 0.001)
        XCTAssertEqual(SceneMotion.reading(gravity: (1, 0), moved: still, orientation: .landscapeLeft).tilt, 0, accuracy: 0.001)
        // Moving right, you feel a pull to the left: that's a push to the right.
        XCTAssertGreaterThan(SceneMotion.reading(gravity: (0, -1), moved: (-0.5, 0), orientation: .portrait).push, 0.4)
        // Flat on a table: hardly any tilt.
        XCTAssertLessThan(abs(SceneMotion.reading(gravity: (0.02, 0.01), moved: still, orientation: .portrait).tilt), 0.05)
    }

    func testEveryThemeIsReadable() {
        for style in AppStyle.allCases {
            let c = style.colors
            for look in [UIUserInterfaceStyle.light, .dark] {
                let pairs: [(String, Color, Color)] = [
                    ("ink on card", c.ink, c.card), ("ink on page", c.ink, c.background), ("secondary on card", c.secondary, c.card),
                    ("secondary on page", c.secondary, c.background), ("accent on card", c.accent, c.card), ("accent on soft", c.accent, c.softAccent),
                    ("coral on soft", c.coral, c.softCoral), ("danger on card", c.danger, c.card), ("white on button", .white, c.fill),
                ]
                for (name, words, behind) in pairs {
                    XCTAssertGreaterThanOrEqual(contrast(words, behind, look), 4.5, "\(style.title), \(look == .dark ? "dark" : "light"): \(name)")
                }
            }
        }
    }

    func testAnUnknownSavedThemeFallsBackToClassic() {
        XCTAssertNil(AppStyle(rawValue: "volcano"))
        XCTAssertEqual(AppStyle.market.scheme(.light), .dark)
        XCTAssertEqual(AppStyle.aquarium.scheme(.light), .light)
        XCTAssertNil(AppStyle.classic.scheme(.system))
    }

    func testScenesHaveAllTheirArt() {
        for name in Fish.Kind.allCases.map(\.rawValue) + ["AquaDay", "AquaNight", "MarketNight", "Lantern"] {
            XCTAssertNotNil(UIImage(named: name), name)
        }
    }

    private func contrast(_ a: Color, _ b: Color, _ look: UIUserInterfaceStyle) -> Double {
        func light(_ color: Color) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, alpha: CGFloat = 0
            UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: look)).getRed(&r, green: &g, blue: &bl, alpha: &alpha)
            let parts = [r, g, bl].map { $0 <= 0.03928 ? Double($0) / 12.92 : pow((Double($0) + 0.055) / 1.055, 2.4) }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        let x = light(a), y = light(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
