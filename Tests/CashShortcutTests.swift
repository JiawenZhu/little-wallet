import XCTest
@testable import LittleWallet

/// The one-tap Apple Cash request: what the shortcut is handed, once, and only while it's fresh.
@MainActor
final class CashShortcutTests: XCTestCase {
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "cash-\(UUID().uuidString)")! }

    func testItIsHandedOverOnce() throws {
        let defaults = fresh()
        try XCTUnwrap(PendingCash(name: "Sam Lee", contact: "3125550199", cents: 922)).save(in: defaults)
        let taken = try XCTUnwrap(PendingCash.take(from: defaults))
        XCTAssertEqual([taken.name, taken.contact], ["Sam Lee", "+13125550199"])
        XCTAssertEqual(taken.cents, 922)
        XCTAssertNil(PendingCash.take(from: defaults), "running the shortcut again asks for nothing")
    }

    func testAnOldRequestIsForgotten() throws {
        let defaults = fresh()
        for age in [PendingCash.lifetime + 1, -60] {
            try XCTUnwrap(PendingCash(name: "Sam", contact: "sam@example.com", cents: 100, savedAt: Date(timeIntervalSinceNow: -age))).save(in: defaults)
            XCTAssertNil(PendingCash.take(from: defaults))
        }
    }

    func testNothingToAskOrNobodyToAsk() {
        XCTAssertNil(PendingCash(name: "Sam", contact: nil, cents: 100))
        XCTAssertNil(PendingCash(name: "Sam", contact: "", cents: 100))
        XCTAssertNil(PendingCash(name: "Sam", contact: "3125550199", cents: 0))
        XCTAssertEqual(PendingCash(name: "Kim", contact: "+442071234567", cents: 100)?.contact, "+442071234567")
    }

    func testTheShortcutGetsTheAmountAndTheFriend() async throws {
        try XCTUnwrap(PendingCash(name: "Sam Lee", contact: "3125550199", cents: 922)).save()
        let value = try await GetCashRequestIntent().perform().value
        XCTAssertEqual(value?.amount, 9.22)
        XCTAssertEqual(value?.contact, "+13125550199")
        do {
            _ = try await GetCashRequestIntent().perform()
            XCTFail("nothing is waiting")
        } catch {}
    }

    func testItRunsTheShortcutByNameAndComesBack() throws {
        let id = UUID(), url = CashShortcut.run(id)
        XCTAssertTrue(url.absoluteString.hasPrefix("shortcuts://x-callback-url/run-shortcut?name=Little%20Wallet%20Request&"))
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(items.map(\.name), ["name", "x-success", "x-cancel", "x-error"], "the links inside don't spill out")
        for (item, outcome) in zip(items.dropFirst(), [CashRelay.Outcome.done, .cancelled, .failed]) {
            let relay = CashRelay()
            XCTAssertTrue(relay.handle(try XCTUnwrap(URL(string: try XCTUnwrap(item.value)))))
            XCTAssertEqual(relay.last?.outcome, outcome)
            XCTAssertEqual(relay.last?.id, id)
        }
        XCTAssertFalse(CashRelay().handle(URL(string: "littlewallet://pay?amount=5")!))
    }

    func testALateAnswerLeavesTheNextRequestAlone() throws {
        let sam = try XCTUnwrap(PendingCash(name: "Sam", contact: "sam@example.com", cents: 500))
        let kim = try XCTUnwrap(PendingCash(name: "Kim", contact: "kim@example.com", cents: 700))
        kim.save()
        let relay = CashRelay(), late = try XCTUnwrap(URL(string: "littlewallet-cash://back?result=failed&id=\(sam.id.uuidString)"))
        _ = relay.handle(late)
        let first = relay.last
        _ = relay.handle(late)
        XCTAssertNotEqual(relay.last, first, "the same ending twice is still noticed twice")
        XCTAssertEqual(PendingCash.take()?.name, "Kim")
    }

    func testARemovedNumberStaysRemoved() throws {
        let service = SplitService(defaults: fresh())
        let sam = try XCTUnwrap(service.rememberFriend(named: "Sam", contact: "3125550199"))
        XCTAssertEqual(service.contact(for: sam), "3125550199")
        service.setContact("", for: sam.id)
        XCTAssertNil(service.contact(for: sam), "the split's old copy isn't used")
        service.forget(sam)
        XCTAssertEqual(service.contact(for: sam), "3125550199")
    }
}
