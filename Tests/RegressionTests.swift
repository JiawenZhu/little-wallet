import XCTest
@testable import LittleWallet

/// Bugs found in review. Each test is the way a person would have hit one.
@MainActor
final class RegressionTests: XCTestCase {
    private func fresh() -> UserDefaults { UserDefaults(suiteName: "regression-\(UUID().uuidString)")! }
    private func day(_ month: Int, _ day: Int) -> Date { Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9))! }

    func testEditingAPaidBackPaymentNeverSavesThePayback() throws {
        let defaults = fresh(), store = WalletStore(defaults: defaults), splits = SplitService(defaults: fresh())
        let dinner = store.add(merchant: "Dinner", amount: 80, source: .manual)
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true), sam = SplitPerson(id: "f1", name: "Sam Lee", colorIndex: 1)
        let split = splits.record(title: "Dinner", method: "Cash", people: [me, sam], itemIDs: [dinner.id], emojis: "", totals: ["me": 4000, "f1": 4000])
        splits.markPaid(split: split.id, person: "f1", via: "Cash")
        var shown = try XCTUnwrap(splits.netted(store.transactions).first)
        XCTAssertEqual(shown.spent, 40)
        shown.note = "Birthday"
        store.update(shown)
        splits.delete(split.id)
        XCTAssertEqual(splits.netted(store.transactions).first?.spent, 80)
        XCTAssertEqual(WalletStore(defaults: defaults).transactions.first?.spent, 80, "also after a relaunch")
    }

    func testAShopNumberIsNotAnAmount() {
        let tap = TapReader.read(merchant: "$9.44", amount: "CVS 1234", card: "Apple Card")
        XCTAssertEqual(tap.amount, 9.44, accuracy: 0.001)
        XCTAssertEqual(tap.merchant, "CVS 1234")
        XCTAssertEqual(TapReader.read(merchant: "BP", amount: "BP 88", card: "").amount, 0, "asks for the amount instead of guessing")
        XCTAssertEqual(TapReader.read(merchant: "Kiosk", amount: "9,44 kr", card: "").amount, 9.44, accuracy: 0.001)
    }

    func testAnAmountLearnedElsewhereIsntOverwritten() {
        let defaults = fresh()
        let automation = WalletStore(defaults: defaults)
        automation.add(merchant: "Chipotle", amount: 0, source: .tap)
        let app = WalletStore(defaults: defaults)
        automation.add(merchant: "Chipotle", amount: 9.44, card: "Apple Card", source: .tap)
        app.add(merchant: "Rent", amount: 1500, source: .manual)
        for store in [app, WalletStore(defaults: defaults)] {
            XCTAssertEqual(store.transactions.first { $0.merchant == "Chipotle" }?.cents, 944)
            XCTAssertEqual(store.transactions.count, 2)
        }
    }

    func testANewRhythmDoesntFillInPastDays() {
        let store = WalletStore(defaults: fresh())
        var bill = store.startRecurring(Recurring(merchant: "Gym", amount: 39, start: day(11, 1)), now: day(11, 1))
        bill.every = .weekly
        store.updateRecurring(bill, now: day(11, 24))
        XCTAssertEqual(store.transactions.count, 1)
        XCTAssertGreaterThan(store.recurring[0].next, day(11, 24))
    }

    func testSearchForgivesApostrophesAccentsAndCommas() {
        let payments = [Payment(merchant: "Trader Joe's", amount: 21.65), Payment(merchant: "Café Rio", amount: 1234.56)]
        for words in ["Trader Joe’s", "trader joes", "TRADER JOE'S"] { XCTAssertEqual(PaymentFilter(words: words)(payments).map(\.amount), [21.65], words) }
        for words in ["cafe", "1,234.56", "1234.56", "$1,234.56"] { XCTAssertEqual(PaymentFilter(words: words)(payments).map(\.amount), [1234.56], words) }
    }

    func testSeeAllShowsTheWholeMonth() {
        let router = AppRouter()
        router.activityWords = "uber"
        router.activityCard = "Cash"
        router.seePayments(in: day(12, 1))
        XCTAssertEqual(router.activityWords, "")
        XCTAssertNil(router.activityCard)
    }

    // MARK: - Penny

    private func twoSams() -> SplitService {
        let splits = SplitService(defaults: fresh())
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true)
        splits.record(title: "Lunch", method: "Cash", people: [me, SplitPerson(id: "a", name: "Sam Lee", colorIndex: 1), SplitPerson(id: "b", name: "Sam Park", colorIndex: 2),
                      SplitPerson(id: "c", name: "Jing Allen", colorIndex: 3)], itemIDs: [UUID()], emojis: "", totals: ["me": 500, "a": 500, "b": 700, "c": 900])
        return splits
    }

    func testPennyAsksWhichSam() throws {
        let splits = twoSams()
        let which = PennyPlanner.reply(to: "Ask Sam for $45 for the Airbnb", splits: splits)
        XCTAssertNil(which.plan)
        XCTAssertEqual(which.followUps.map(\.text), ["Sam Lee", "Sam Park"])
        guard case .act(let request) = try XCTUnwrap(which.followUps.last).intent else { return XCTFail("not a request") }
        let lines = try XCTUnwrap(PennyPlanner.reply(to: request, splits: splits).plan).lines
        XCTAssertEqual(lines.map(\.name), ["Sam Park"])
        XCTAssertEqual(lines.first?.cents, 4500)
        XCTAssertEqual(lines.first?.note, "The Airbnb")
        XCTAssertEqual(PennyPlanner.reply(to: "Remind Sam Lee", splits: splits).plan?.lines.map(\.cents), [500])
        XCTAssertEqual(PennyPlanner.reply(to: "Remind everyone", splits: splits).plan?.lines.count, 3)
    }

    func testAnAmountTileKeepsWhatItsFor() throws {
        let splits = twoSams()
        var context = PennyContext()
        let howMuch = PennyPlanner.reply(to: "Ask Jing to pay for the Airbnb", splits: splits, context: &context)
        guard case .act(let request) = try XCTUnwrap(howMuch.followUps.first).intent else { return XCTFail("not a request") }
        let line = try XCTUnwrap(PennyPlanner.reply(to: request, splits: splits, context: &context).plan?.lines.first)
        XCTAssertEqual(line.cents, 500)
        XCTAssertEqual(line.note, "The Airbnb")
    }

    func testAFriendAddedAgainIsStillOnePerson() {
        let splits = twoSams()
        let known = PennyPlanner.knownPeople(splits).count
        _ = splits.rememberFriend(named: "Jing Allen")
        XCTAssertEqual(PennyPlanner.knownPeople(splits).count, known)
        XCTAssertEqual(PennyPlanner.reply(to: "Remind Jing", splits: splits).plan?.lines.map(\.cents), [900], "the old split still counts")
    }
}
