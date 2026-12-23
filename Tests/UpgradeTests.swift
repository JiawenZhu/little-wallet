import XCTest
@testable import LittleWallet

/// Data saved by versions 1–12, when the app still connected to PayPal and Venmo. None of it may be lost.
@MainActor
final class UpgradeTests: XCTestCase {
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "upgrade-\(UUID().uuidString)")! }

    func testPaymentsImportedFromPayPalStillOpen() throws {
        let defaults = fresh()
        let json = """
        [{"id":"6B1F0E0C-3C2B-4F57-9C0B-0A2B3C4D5E6F","date":780000000,"merchant":"Sam Lee","amount":12.5,"currencySymbol":"$","card":"PayPal",
          "category":"other","source":"paypal","items":[],"externalID":"CAP1"},
         {"id":"7B1F0E0C-3C2B-4F57-9C0B-0A2B3C4D5E6F","date":780000100,"merchant":"Uber","amount":18,"currencySymbol":"$","card":"Venmo",
          "category":"transport","source":"tap","items":[]}]
        """
        defaults.set(Data(json.utf8), forKey: "little-wallet-transactions-v1")
        let store = WalletStore(defaults: defaults)
        XCTAssertEqual(store.transactions.map(\.merchant).sorted(), ["Sam Lee", "Uber"])
        XCTAssertEqual(store.transactions.first { $0.merchant == "Sam Lee" }?.source, .imported)
        XCTAssertEqual(store.transactions.first { $0.merchant == "Uber" }?.card, "Venmo", "what it was paid with is kept")
        store.add(merchant: "Target", amount: 5, source: .manual)
        XCTAssertEqual(WalletStore(defaults: defaults).transactions.count, 3, "and they survive the next save")
    }

    func testPaymentsThatCannotBeReadAreKeptAside() {
        let defaults = fresh()
        let broken = Data("[{\"merchant\":1}]".utf8)
        defaults.set(broken, forKey: "little-wallet-transactions-v1")
        let store = WalletStore(defaults: defaults)
        store.add(merchant: "Target", amount: 5, source: .manual)
        XCTAssertEqual(defaults.data(forKey: "little-wallet-transactions-v1-unread"), broken)
    }

    func testFriendsAndSplitsStillOpen() throws {
        let person = { (id: String, name: String, venmo: String) in "{\"id\":\"\(id)\",\"name\":\"\(name)\",\"colorIndex\":1,\"isMe\":false,\"venmo\":\"\(venmo)\"}" }
        let people = try JSONDecoder().decode([SplitPerson].self, from: Data("[\(person("a", "Sam", "3125550199")),\(person("b", "Jing", "jing-allen")),\(person("c", "Alex", "alex@example.com"))]".utf8))
        XCTAssertEqual(people.map(\.contact), ["3125550199", nil, "alex@example.com"], "a username can't be messaged")
        let split = """
        {"id":"v-1","title":"Dinner","method":"PayPal","createdAt":780000000,"total":"30.00","itemIDs":[],"people":[\(person("a", "Sam", "3125550199"))],
         "shares":{"a":{"name":"Sam","total":"15.00","status":"opened","link":"https://example.com/s/v-1"}}}
        """
        let old = try JSONDecoder().decode(SentSplit.self, from: Data(split.utf8))
        XCTAssertEqual(SettleBalance.from([old]).first?.owed, 1500)
        XCTAssertNil(old.bill)
        XCTAssertNil(old.shares["a"]?.paidBefore)
        let again = try JSONDecoder().decode(SentSplit.self, from: JSONEncoder().encode(old))
        XCTAssertEqual(again, old, "saved the new way, nothing changes")
    }

    func testAnOldChatDropsBoxesPennyNoLongerOffers() throws {
        let defaults = fresh()
        let chat = PennyChat(defaults: defaults)
        let box = { (text: String, request: String) in AskQuestion(text: text, symbol: "bell", intent: .act(request), action: "Go") }
        chat.turns = [PennyTurn(question: "Refund", answer: Insight(text: "Which one?", followUps: [box("Refund Sam", "refund Sam $5 #CAP1"), box("Remind Sam", "remind Sam")]))]
        chat.context.action = .init(kind: "refund", names: ["Sam Lee"], cents: 500, reason: nil)
        chat.context.pending = .init(kind: "payout", names: [], cents: nil, reason: nil)
        chat.save()
        let later = PennyChat(defaults: defaults)
        XCTAssertEqual(later.turns.first?.answer?.followUps.map(\.text), ["Remind Sam"])
        XCTAssertNil(later.context.action)
        XCTAssertNil(later.context.pending)
    }
}
