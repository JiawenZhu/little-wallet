import XCTest
@testable import LittleWallet

/// The month chart, the Activity filters and pausing bills.
@MainActor
final class OverviewTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func at(_ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))! }

    func testPaceAddsUpAndComparesTheSameDays() {
        let payments = [Payment(date: at(11, 2), merchant: "A", amount: 10), Payment(date: at(11, 9), merchant: "B", amount: 5),
                        Payment(date: at(10, 3), merchant: "C", amount: 40), Payment(date: at(10, 30), merchant: "D", amount: 100)]
        let pace = MonthPace(payments: payments, month: at(11, 1), now: at(11, 10), calendar: calendar)
        XCTAssertEqual(pace.current.count, 10, "stops at today")
        XCTAssertEqual(pace.total, 15, accuracy: 0.001)
        XCTAssertEqual(pace.previousSoFar, 40, accuracy: 0.001, "October 30 hasn't had its turn yet")
        XCTAssertEqual(pace.comparison(lastName: "October"), "$25 less than this time in October")
        let past = MonthPace(payments: payments, month: at(10, 1), now: at(11, 10), calendar: calendar)
        XCTAssertEqual(past.current.count, 31)
        XCTAssertEqual(past.total, 140, accuracy: 0.001)
        XCTAssertNil(past.comparison(lastName: "September"), "nothing to compare with")
    }

    func testAPaymentDatedLaterThisMonthStillCounts() {
        let pace = MonthPace(payments: [Payment(date: at(11, 28), merchant: "A", amount: 10)], month: at(11, 1), now: at(11, 10), calendar: calendar)
        XCTAssertEqual(pace.total, 10, accuracy: 0.001, "the total matches the list")
    }

    func testFiltersCombine() {
        let payments = [Payment(date: at(11, 2), merchant: "Trader Joe's", amount: 21.65, card: "Apple Card", category: .groceries, items: [LineItem(name: "Strawberries")]),
                        Payment(date: at(11, 3), merchant: "Uber", amount: 18, card: "Debit", category: .transport, note: "Airport"),
                        Payment(date: at(10, 3), merchant: "Trader Joe's", amount: 9, card: "Debit", category: .groceries)]
        let find = { (filter: PaymentFilter) in filter(payments, calendar: self.calendar).map(\.amount) }
        XCTAssertEqual(find(PaymentFilter(words: "trader")), [21.65, 9])
        XCTAssertEqual(find(PaymentFilter(words: "strawb")), [21.65], "looks inside receipts")
        XCTAssertEqual(find(PaymentFilter(words: "airport")), [18])
        XCTAssertEqual(find(PaymentFilter(words: "21.65")), [21.65])
        XCTAssertEqual(find(PaymentFilter(words: "trader", month: at(10, 1))), [9])
        XCTAssertEqual(find(PaymentFilter(category: .groceries, card: "Apple Card")), [21.65])
        XCTAssertEqual(find(PaymentFilter(words: "nothing like this")), [])
    }

    func testAResumedBillSkipsWhatPassedWhilePaused() throws {
        let store = WalletStore(defaults: UserDefaults(suiteName: "pause-\(UUID().uuidString)")!)
        let bill = store.startRecurring(Recurring(merchant: "Gym", amount: 39, every: .monthly, start: at(8, 5)), now: at(8, 6))
        XCTAssertEqual(store.transactions.count, 1)
        store.setPaused(true, bill: bill.id)
        XCTAssertEqual(store.logDueRecurring(now: at(11, 10)), 0)
        store.setPaused(false, bill: bill.id, now: at(11, 10))
        XCTAssertEqual(store.logDueRecurring(now: at(11, 10)), 0, "no surprise catch-up")
        XCTAssertGreaterThan(try XCTUnwrap(store.recurringBill(bill.id)).next, at(11, 10))
    }

    func testSplittingAgainReplacesTheOldSplit() {
        let service = SplitService(defaults: UserDefaults(suiteName: "again-\(UUID().uuidString)")!)
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true), sam = SplitPerson(id: "f1", name: "Sam", colorIndex: 1), item = UUID()
        let first = service.record(title: "Lunch", method: "Apple Pay", people: [me, sam], itemIDs: [item], emojis: "", totals: [me.id: 1000, sam.id: 1000])
        let second = service.record(title: "Lunch", method: "Apple Pay", people: [me, sam], itemIDs: [item], emojis: "",
                                    totals: [me.id: 1500, sam.id: 500], replacing: first.id)
        XCTAssertEqual(service.splits.map(\.id), [second.id], "Sam owes once, not twice")
    }
}
