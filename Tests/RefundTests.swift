import XCTest
@testable import LittleWallet

/// Money that comes back: kept as a negative amount, so it lowers every total it belongs to.
@MainActor
final class RefundTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func at(_ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))! }
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "refund-\(UUID().uuidString)")! }

    private var bought: Payment { Payment(date: at(11, 2), merchant: "Target", amount: 64.20, card: "Debit", category: .shopping) }
    private var returned: Payment { Payment(date: at(11, 5), merchant: "Target", amount: -24.20, card: "Debit", category: .shopping) }
    private var lunch: Payment { Payment(date: at(11, 3), merchant: "Chipotle", amount: 13, card: "Debit", category: .dining) }

    func testARefundIsSavedAndReadBack() throws {
        let defaults = fresh()
        let saved = WalletStore(defaults: defaults).add(merchant: "Target", amount: -24.20, category: .shopping, source: .manual)
        XCTAssertTrue(saved.isRefund)
        XCTAssertEqual(saved.formattedAmount, "-$24.20")
        let again = try XCTUnwrap(WalletStore(defaults: defaults).transactions.first)
        XCTAssertEqual(again.cents, -2420)
        XCTAssertEqual(again.spent, -24.20, accuracy: 0.001)
    }

    func testARefundLowersTheMonthAndItsCategory() {
        let all = [bought, returned, lunch]
        XCTAssertEqual(MonthPace(payments: all, month: at(11, 1), now: at(11, 10), calendar: calendar).total, 53, accuracy: 0.001)
        XCTAssertEqual(all.spentByCategory[.shopping] ?? 0, 40, accuracy: 0.001)
        XCTAssertEqual(all.spentByCategory[.dining] ?? 0, 13, accuracy: 0.001)
    }

    func testSharesIgnoreACategoryThatOnlyGotMoneyBack() {
        XCTAssertEqual([returned, lunch].grossSpent, 13, accuracy: 0.001, "dining is all of what was spent, not more than all")
    }

    func testARefundLowersTheReport() {
        let report = ExpenseReport(payments: [bought, returned, lunch], start: at(11, 1), end: at(11, 30))
        XCTAssertEqual(report.payments.count, 3)
        XCTAssertEqual(report.total, 53, accuracy: 0.001)
        XCTAssertEqual(report.groups.first { $0.category == .shopping }?.total ?? 0, 40, accuracy: 0.001)
        XCTAssertEqual(report.averagePayment, 38.60, accuracy: 0.001, "the average is of what was bought")
        XCTAssertTrue(report.csv().contains(",-24.20,0.00,-24.20,"), report.csv())
    }

    func testReturnedItemsAddUpToTheRefund() {
        var tx = returned
        tx.items = [LineItem(name: "Lamp", price: 20), LineItem(name: "Bulb")]
        XCTAssertEqual(tx.splitLines.map { Int((($0.price ?? 0) * 100).rounded()) }, [-2000, -420])
    }

    func testFriendsNeverPayBackARefund() {
        let service = SplitService(defaults: fresh())
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true), sam = SplitPerson(id: "f1", name: "Sam", colorIndex: 1)
        let split = service.record(title: "Target", method: "", people: [me, sam], itemIDs: [returned.id], emojis: "", totals: [me.id: 1000, sam.id: 1000])
        service.markPaid(split: split.id, person: sam.id, via: "Cash")
        XCTAssertEqual(service.netted([returned]).first?.spent ?? 0, -24.20, accuracy: 0.001)
    }

    func testPennyCountsRefundsApart() {
        let analyst = Analyst(payments: [bought, returned, lunch], now: at(11, 10), calendar: calendar)
        XCTAssertEqual(analyst.total(.thisMonth), 53, accuracy: 0.001)
        XCTAssertTrue(analyst.answer(.total(.thisMonth, nil, nil)).text.contains("across 2 payments and 1 refund"))
        XCTAssertTrue(analyst.answer(.habit("Target")).text.contains("1 time "), "a return isn't a visit")
        XCTAssertEqual(analyst.biggest(.thisMonth).count, 2)
        let onlyBack = Analyst(payments: [returned], now: at(11, 10), calendar: calendar)
        XCTAssertTrue(onlyBack.answer(.categories(.thisMonth)).text.hasPrefix("No spending"))
        XCTAssertTrue(onlyBack.answer(.merchants(.thisMonth)).text.hasPrefix("No spending"))
    }

    func testRefundsCanBeSearched() {
        XCTAssertEqual(PaymentFilter(words: "refund")([bought, returned, lunch]).map(\.id).count, 1)
        XCTAssertEqual(PaymentFilter(words: "24.20")([bought, returned]).count, 1)
    }

    func testOnlyAnAmountWrittenWithAMinusIsATapRefund() {
        let read = { (amount: String) in TapReader.read(merchant: "Target", amount: amount, card: "Debit").amount }
        XCTAssertEqual(read("-$24.20"), -24.20, accuracy: 0.001)
        XCTAssertEqual(read("−24.20"), -24.20, accuracy: 0.001)
        XCTAssertEqual(read("$-24.20"), -24.20, accuracy: 0.001)
        XCTAssertEqual(read("$24.20"), 24.20, accuracy: 0.001)
        XCTAssertEqual(TapReader.read(merchant: "Target - $24.20", amount: "", card: "Debit").amount, 24.20, accuracy: 0.001, "a dash after a name isn't a minus")
    }

    func testARefundTapDoesNotSwallowThePurchase() {
        let store = WalletStore(defaults: fresh())
        store.add(merchant: "Target", amount: 24.20, source: .tap)
        store.add(merchant: "Target", amount: -24.20, source: .tap)
        XCTAssertEqual(store.transactions.count, 2)
        store.add(merchant: "Target", amount: -24.20, source: .tap)
        XCTAssertEqual(store.transactions.count, 2, "the same refund delivered twice is one")
    }

    func testShortDollarsPutTheMinusFirst() {
        XCTAssertEqual(shortDollars(-24.2), "-$24")
        XCTAssertEqual(shortDollars(-1500), "-$1.5k")
    }
}
