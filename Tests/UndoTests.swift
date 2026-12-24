import XCTest
@testable import LittleWallet

/// Deleting offers Undo for a few seconds, and Undo brings everything back.
@MainActor
final class UndoTests: XCTestCase {
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "undo-\(UUID().uuidString)")! }
    private var photo: UIImage { UIGraphicsImageRenderer(size: CGSize(width: 40, height: 80)).image { $0.fill(CGRect(x: 0, y: 0, width: 40, height: 80)) } }

    func testUndoBringsBackThePaymentAndItsReceipt() {
        let defaults = fresh(), store = WalletStore(defaults: defaults), center = UndoCenter()
        let old = store.add(merchant: "Target", amount: 64.2, date: .now.addingTimeInterval(-86_400), card: "Debit", source: .tap,
                            items: [LineItem(name: "Lamp", price: 64.2)], note: "Desk")
        store.add(merchant: "Uber", amount: 18, source: .manual)
        store.attachReceipt(photo, to: old.id)
        let before = store.transactions

        center.deletePayment(old, from: store)
        XCTAssertEqual(center.offer?.title, "Payment deleted")
        XCTAssertEqual(center.offer?.detail, "Target · $64.20")
        XCTAssertFalse(ReceiptVault.has(old.id))
        XCTAssertEqual(WalletStore(defaults: defaults).transactions.map(\.merchant), ["Uber"], "deleted at once, even if the app closes")

        center.undo()
        XCTAssertNil(center.offer)
        XCTAssertEqual(store.transactions, before)
        XCTAssertEqual(WalletStore(defaults: defaults).transactions.map(\.id), before.map(\.id), "and saved again")
        XCTAssertTrue(ReceiptVault.has(old.id))
        XCTAssertNotNil(ReceiptVault.thumbnail(old.id))
        center.undo()
        XCTAssertEqual(store.transactions.count, 2, "pressing twice adds nothing")
        ReceiptVault.remove(old.id)
    }

    func testAPaymentBroughtBackStillHasItsSplit() {
        let store = WalletStore(defaults: fresh()), service = SplitService(defaults: fresh()), center = UndoCenter()
        let tx = store.add(merchant: "Dinner", amount: 40, source: .manual)
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true), sam = SplitPerson(id: "f1", name: "Sam", colorIndex: 1)
        let split = service.record(title: "Dinner", method: "Cash", people: [me, sam], itemIDs: [tx.id], emojis: "", totals: ["me": 2000, "f1": 2000], bill: 4000)
        service.markPaid(split: split.id, person: "f1", via: "Cash")
        center.deletePayment(tx, from: store)
        center.undo()
        XCTAssertEqual(service.netted(store.transactions).first?.spent, 20)

        let saved = service.splits
        center.deleteSplit(split, from: service)
        XCTAssertTrue(service.splits.isEmpty)
        center.undo()
        XCTAssertEqual(service.splits, saved, "with who has paid, not the copy from before")

        center.deleteSplit(split, from: service)
        center.splitWasReplaced()
        center.undo()
        XCTAssertTrue(service.splits.isEmpty, "splitting anew takes the offer away, so nobody is asked twice")
    }

    func testUndoBringsBackABillInItsPlace() {
        let defaults = fresh(), store = WalletStore(defaults: defaults), center = UndoCenter()
        let later = Date.now.addingTimeInterval(5 * 86_400)
        for name in ["Rent", "Power", "Gym"] { store.startRecurring(Recurring(merchant: name, amount: 30, start: later)) }
        let before = store.recurring
        center.stopBill(before[1], in: store)
        XCTAssertEqual(store.recurring.map(\.merchant), ["Rent", "Gym"])
        center.undo()
        XCTAssertEqual(store.recurring, before)
        XCTAssertEqual(WalletStore(defaults: defaults).recurring, before)
    }

    func testOnlyTheNewestCanComeBack() {
        let store = WalletStore(defaults: fresh()), center = UndoCenter()
        let first = store.add(merchant: "Shell", amount: 40, source: .manual), second = store.add(merchant: "Target", amount: -24.2, source: .manual)
        for tx in [first, second] { store.attachReceipt(photo, to: tx.id); center.deletePayment(tx, from: store) }
        XCTAssertEqual(center.offer?.title, "Refund deleted")
        center.undo()
        XCTAssertEqual(store.transactions.map(\.id), [second.id])
        XCTAssertTrue(ReceiptVault.has(second.id), "the newer photo isn't erased with the older one")
        ReceiptVault.putBack(first.id)
        XCTAssertFalse(ReceiptVault.has(first.id), "the older photo is gone for good")
        ReceiptVault.remove(second.id)
    }

    func testTheOfferEndsByItselfAndErasesThePhoto() async throws {
        let store = WalletStore(defaults: fresh()), center = UndoCenter(seconds: 0.05)
        let tx = store.add(merchant: "Shell", amount: 40, source: .manual)
        store.attachReceipt(photo, to: tx.id)
        center.deletePayment(tx, from: store)
        for _ in 0..<100 where center.offer != nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNil(center.offer)
        ReceiptVault.putBack(tx.id)
        XCTAssertFalse(ReceiptVault.has(tx.id))
        center.undo()
        XCTAssertTrue(store.transactions.isEmpty)
    }
}
