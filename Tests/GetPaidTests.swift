import XCTest
@testable import LittleWallet

/// Asking a friend for money: the exact amount, the right chat, and only what they still owe.
@MainActor
final class GetPaidTests: XCTestCase {
    private let sam = SplitPerson(id: "f1", name: "Sam Lee", colorIndex: 1)

    private func split(_ title: String, _ total: String, status: String = "sent", paidBefore: Int? = nil) -> SentSplit {
        SentSplit(id: title, title: title, method: "Cash", createdAt: Date(timeIntervalSince1970: 1_790_000_000), total: "99.00", itemIDs: [], people: [sam],
                  shares: ["f1": SplitShare(name: "Sam Lee", total: total, status: status, paidBefore: paidBefore)])
    }
    private func request(_ splits: [SentSplit], contact: String? = nil) -> MoneyRequest { MoneyRequest(person: sam, contact: contact, splits: splits) }

    func testItAsksForWhatIsStillOwed() {
        let some = request([split("Dinner", "9.22", paidBefore: 722), split("Lunch", "1234.50"), split("Taxi", "8.00", status: "paid")])
        XCTAssertEqual(some.cents, 123_650)
        XCTAssertEqual(some.amount, "1236.50")
        XCTAssertEqual(some.splits.map(\.id), ["Dinner", "Lunch"], "a paid split isn't asked for again")
        XCTAssertEqual(request([split("Gum", "0.05")]).amount, "0.05")
        for way in [MoneyRequest.Way.message, .reminder] {
            let words = some.words(way, from: nil)
            XCTAssertTrue(words.contains("$1,236.50") && words.contains("Dinner") && words.contains("Lunch"), words)
        }
        XCTAssertTrue(request([split("Dinner", "9.22", paidBefore: 722)]).words(.message, from: "Evan").contains("$2.00"))
    }

    func testItOpensTheFriendsChat() {
        let chat = { (contact: String?) in self.request([], contact: contact).chat.absoluteString }
        XCTAssertEqual(chat("3125550199"), "sms:3125550199")
        XCTAssertEqual(chat("+442071234567"), "sms:+442071234567")
        XCTAssertEqual(chat("sam@example.com"), "sms:sam@example.com")
        XCTAssertEqual(chat("a&body=hi@example.com"), "sms:a%26body%3Dhi@example.com", "an address can't add words to the message")
        XCTAssertEqual(chat(nil), "sms:")
    }

    func testARequestComesFirstThenAReminder() {
        let ways = MoneyRequest.Way.allCases
        XCTAssertEqual(request([split("Dinner", "9.00")]).firstWay(of: ways), .cash)
        XCTAssertEqual(request([split("Dinner", "9.00", status: "requested")]).firstWay(of: ways), .reminder)
        XCTAssertEqual(request([split("Dinner", "9.00", status: "requested"), split("Lunch", "5.00")]).firstWay(of: ways), .cash, "Lunch is new")
    }

    func testAppleCashOnlyInTheUnitedStates() {
        XCTAssertTrue(MoneyRequest.Way.offered(in: Locale(identifier: "zh_US")).contains(.cash), "the region counts, not the language")
        XCTAssertEqual(MoneyRequest.Way.offered(in: Locale(identifier: "en_CA")), [.message, .reminder])
    }
}
