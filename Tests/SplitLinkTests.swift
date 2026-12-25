import XCTest
@testable import LittleWallet

/// A split stays with its payment, whatever happens to the items it was shared out by.
@MainActor
final class SplitLinkTests: XCTestCase {
    private let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true), sam = SplitPerson(id: "f1", name: "Sam", colorIndex: 1)
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "link-\(UUID().uuidString)")! }

    /// $40 split by item with Sam, who paid $25 of it.
    private func dinner(linked: Bool, in defaults: UserDefaults) -> (WalletStore, SplitService, Payment) {
        let store = WalletStore(defaults: fresh()), service = SplitService(defaults: defaults)
        let tx = store.add(merchant: "Dinner", amount: 40, source: .manual,
                           items: [LineItem(name: "Soup", price: 15), LineItem(name: "Noodles", price: 25)])
        let split = service.record(title: "Dinner", method: "Cash", people: [me, sam], itemIDs: tx.items.map(\.id), emojis: "",
                                   totals: ["me": 1500, "f1": 2500], bill: tx.cents, payment: linked ? tx.id : nil)
        service.markPaid(split: split.id, person: "f1", via: "Cash")
        return (store, service, tx)
    }

    private func check(_ service: SplitService, _ store: WalletStore, line: UInt = #line) {
        let tx = store.transactions[0]
        XCTAssertEqual(service.netted([tx])[0].spent, 15, accuracy: 0.001, line: line)
        XCTAssertEqual(service.mark(for: tx), .settled, line: line)
        XCTAssertEqual(service.splits(for: tx).count, 1, line: line)
        XCTAssertEqual(SplitService.payment(for: service.splits[0], in: store.transactions)?.id, tx.id, line: line)
        XCTAssertNil(SplitService.changedPayment(for: service.splits[0], in: store.transactions), "the amount is the same", line: line)
    }

    func testRemovingEveryItemKeepsTheSplit() {
        var (store, service, tx) = dinner(linked: true, in: fresh())
        check(service, store)
        tx.items = []
        store.update(tx)
        check(service, store)
        tx.items = [LineItem(name: "Everything", price: 40)]
        store.update(tx)
        check(service, store)
        tx.amount = 50
        store.update(tx)
        XCTAssertNotNil(SplitService.changedPayment(for: service.splits[0], in: store.transactions), "a new amount is still noticed")
    }

    func testOldSplitsLearnTheirPaymentAndKeepIt() throws {
        let defaults = fresh()
        var (store, service, tx) = dinner(linked: false, in: defaults)
        let saved = try XCTUnwrap(defaults.data(forKey: "little-wallet-splits-v1"))
        XCTAssertFalse(String(decoding: saved, as: UTF8.self).contains("paymentID"), "saved the way earlier versions did")
        check(service, store)
        service = SplitService(defaults: defaults)
        service.linkPayments(store.transactions)
        XCTAssertEqual(service.splits[0].paymentID, tx.id)
        tx.items = []
        store.update(tx)
        check(SplitService(defaults: defaults), store)
    }

    func testASplitBelongsToOnePaymentOnly() {
        let (store, service, tx) = dinner(linked: true, in: fresh())
        let lunch = store.add(merchant: "Lunch", amount: 12, source: .manual)
        XCTAssertNil(service.mark(for: lunch))
        XCTAssertNil(service.netted([lunch])[0].paidBack)
        store.delete(tx.id)
        XCTAssertNil(SplitService.payment(for: service.splits[0], in: store.transactions))
        store.restore(tx)
        XCTAssertEqual(SplitService.payment(for: service.splits[0], in: store.transactions)?.id, tx.id, "Undo brings the split back too")
    }

    func testASplitOfSomethingNotInTheWalletIsLeftAlone() {
        let service = SplitService(defaults: fresh())
        service.adopt(SentSplit(id: "s", title: "Dinner", method: "Cash", createdAt: .now, total: "40.00", itemIDs: [], people: [], shares: [:]))
        service.linkPayments([Payment(merchant: "Dinner", amount: 40)])
        XCTAssertNil(service.splits[0].paymentID)
    }
}
