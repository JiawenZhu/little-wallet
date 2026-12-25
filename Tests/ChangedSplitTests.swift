import XCTest
@testable import LittleWallet

/// Changing a payment's amount after splitting it: the person is told, and can split again without losing what was paid.
@MainActor
final class ChangedSplitTests: XCTestCase {
    private let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true)
    private let sam = SplitPerson(id: "f1", name: "Sam", colorIndex: 1), jing = SplitPerson(id: "f2", name: "Jing", colorIndex: 2)
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "changed-\(UUID().uuidString)")! }

    /// $40 split evenly with Sam, then edited.
    private func dinner(now amount: Double, samPaid: Bool = false) -> (WalletStore, SplitService, SentSplit) {
        let store = WalletStore(defaults: fresh()), service = SplitService(defaults: fresh())
        var tx = store.add(merchant: "Dinner", amount: 40, source: .manual)
        let split = service.record(title: "Dinner", method: "Cash", people: [me, sam], itemIDs: [tx.id], emojis: "",
                                   totals: ["me": 2000, "f1": 2000], bill: tx.cents)
        if samPaid { service.markPaid(split: split.id, person: "f1", via: "Cash") }
        tx.amount = amount
        store.update(tx)
        return (store, service, service.splits[0])
    }

    @discardableResult
    private func again(_ service: SplitService, _ store: WalletStore, people: [SplitPerson], totals: [String: Int]) -> SentSplit {
        service.record(title: "Dinner", method: "Cash", people: people, itemIDs: [store.transactions[0].id], emojis: "", totals: totals,
                       bill: store.transactions[0].cents, replacing: service.splits[0].id)
    }

    func testAnEditedAmountIsNoticedAndPutBackIsFine() {
        let (store, _, split) = dinner(now: 60)
        XCTAssertEqual(SplitService.changedPayment(for: split, in: store.transactions)?.cents, 6000)
        var tx = store.transactions[0]
        tx.amount = 40
        tx.merchant = "Supper"
        store.update(tx)
        XCTAssertNil(SplitService.changedPayment(for: split, in: store.transactions))
        store.delete(tx.id)
        XCTAssertNil(SplitService.changedPayment(for: split, in: store.transactions))
    }

    func testSplitsSavedBeforeTheBillWasKept() {
        let whole = Payment(merchant: "Dinner", amount: 60)
        var old = SentSplit(id: "s", title: "Dinner", method: "Cash", createdAt: .now, total: "40.00", itemIDs: [whole.id], people: [], shares: [:])
        XCTAssertNotNil(SplitService.changedPayment(for: old, in: [whole]))
        // By item, the total may leave things out, so nothing is claimed.
        let item = LineItem(name: "Soup", price: 40)
        old.itemIDs = [item.id]
        XCTAssertNil(SplitService.changedPayment(for: old, in: [Payment(merchant: "Dinner", amount: 60, items: [item])]))
    }

    func testAnUnpaidShareIsReplaced() {
        let (store, service, _) = dinner(now: 60)
        let split = again(service, store, people: [me, sam], totals: ["me": 3000, "f1": 3000])
        XCTAssertEqual(service.splits.map(\.id), [split.id])
        XCTAssertEqual(SettleBalance.from(service.splits).first?.owed, 3000)
        XCTAssertNil(SplitService.changedPayment(for: split, in: store.transactions))
    }

    func testWhatWasPaidCountsTowardsABiggerShare() throws {
        let (store, service, _) = dinner(now: 60, samPaid: true)
        let split = again(service, store, people: [me, sam], totals: ["me": 3000, "f1": 3000])
        let balance = try XCTUnwrap(SettleBalance.from(service.splits).first)
        XCTAssertEqual([balance.owed, balance.paid], [1000, 2000])
        XCTAssertEqual(service.netted(store.transactions)[0].spent, 40, accuracy: 0.001)
        XCTAssertEqual(PennyPlanner.unpaid(service, only: nil, about: "").map(\.cents), [1000], "Penny asks for the rest only")
        service.markPaid(split: split.id, person: "f1", via: "Cash")
        XCTAssertEqual(service.netted(store.transactions)[0].spent, 30, accuracy: 0.001)
        service.markUnpaid(split: split.id, person: "f1")
        XCTAssertEqual(service.splits[0].shares["f1"]?.owedCents, 1000, "only the second payment is taken back")
    }

    func testASmallerShareSaysWhatToGiveBack() {
        let (store, service, _) = dinner(now: 30, samPaid: true)
        let split = again(service, store, people: [me, sam], totals: ["me": 1500, "f1": 1500])
        XCTAssertTrue(split.isSettled)
        XCTAssertEqual(split.shares["f1"]?.overpaidCents, 500)
        XCTAssertEqual(service.netted(store.transactions)[0].spent, 10, accuracy: 0.001)
        service.markReturned(split: split.id, person: "f1")
        XCTAssertEqual(service.splits[0].shares["f1"]?.overpaidCents, 0)
        XCTAssertEqual(service.netted(store.transactions)[0].spent, 15, accuracy: 0.001)
    }

    func testSomeoneWhoPaidAndLeftTheBillIsNotForgotten() {
        let (store, service, _) = dinner(now: 60, samPaid: true)
        let split = again(service, store, people: [me, jing], totals: ["me": 3000, "f2": 3000])
        XCTAssertEqual(split.people.map(\.id), ["me", "f2", "f1"])
        XCTAssertEqual(split.shares["f1"]?.overpaidCents, 2000)
        service.markReturned(split: split.id, person: "f1")
        XCTAssertEqual(service.splits[0].people.map(\.id), ["me", "f2"])
        XCTAssertNil(service.splits[0].shares["f1"])
    }

    func testPennySuggestsSplittingAgainBeforeReminding() throws {
        let (store, service, split) = dinner(now: 60)
        for said in ["Remind everyone who hasn't paid", "Remind Sam", "Remind Sam about dinner"] {
            let reply = PennyPlanner.reply(to: said, splits: service, payments: store.transactions)
            XCTAssertNil(reply.plan, "\(said): no message asks for the old $20")
            XCTAssertEqual(reply.changed.map(\.id), [split.id])
            XCTAssertEqual([reply.changed[0].was, reply.changed[0].now], [4000, 6000])
            XCTAssertTrue(reply.text.contains("$60.00") && reply.text.contains("$40.00") && reply.text.contains("Split it again"), reply.text)
        }
        again(service, store, people: [me, sam], totals: ["me": 3000, "f1": 3000])
        let after = PennyPlanner.reply(to: "Remind Sam", splits: service, payments: store.transactions)
        XCTAssertEqual(try XCTUnwrap(after.plan).lines.map(\.cents), [3000])
        XCTAssertTrue(after.changed.isEmpty)
    }

    func testPennyStillRemindsAboutBillsThatDidNotChange() throws {
        let (store, service, split) = dinner(now: 60)
        let taxi = store.add(merchant: "Taxi", amount: 18, source: .manual)
        let ride = service.record(title: "Taxi", method: "Cash", people: [me, sam], itemIDs: [taxi.id], emojis: "", totals: ["me": 900, "f1": 900], bill: 1800)
        let reply = PennyPlanner.reply(to: "Remind Sam", splits: service, payments: store.transactions)
        let line = try XCTUnwrap(reply.plan?.lines.first)
        XCTAssertEqual(line.cents, 900)
        XCTAssertEqual(line.splitIDs, [ride.id], "Dinner isn't marked as asked")
        XCTAssertFalse(line.message.contains("Dinner"), line.message)
        XCTAssertEqual(reply.changed.map(\.id), [split.id])
        XCTAssertTrue(reply.text.contains("left out Dinner"), reply.text)
    }

    func testAskingChecksForSharesThatAreOutOfDate() {
        let (store, service, split) = dinner(now: 60)
        let ask = { MoneyRequest(person: self.sam, contact: nil, splits: service.splits).changed(in: store.transactions).map(\.id) }
        XCTAssertEqual(ask(), [split.id])
        service.markPaid(split: split.id, person: "f1")
        XCTAssertEqual(ask(), [], "nothing is owed, so nothing is asked")
        service.markUnpaid(split: split.id, person: "f1")
        again(service, store, people: [me, sam], totals: ["me": 3000, "f1": 3000])
        XCTAssertEqual(ask(), [])
    }

    func testCarriedMoneySurvivesARelaunch() {
        let defaults = fresh(), service = SplitService(defaults: defaults), item = UUID()
        let first = service.record(title: "Lunch", method: "Cash", people: [me, sam], itemIDs: [item], emojis: "", totals: ["me": 1000, "f1": 1000], bill: 2000)
        service.markPaid(split: first.id, person: "f1")
        service.record(title: "Lunch", method: "Cash", people: [me, sam], itemIDs: [item], emojis: "", totals: ["me": 1500, "f1": 1500], bill: 3000, replacing: first.id)
        XCTAssertEqual(SplitService(defaults: defaults).splits, service.splits)
    }
}
