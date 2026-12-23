import XCTest
@testable import LittleWallet

/// Penny only writes messages. These check who they're for, how much, and that she never offers to move money.
@MainActor
final class PennyActionTests: XCTestCase {
    private func setup(sam: String = "sent", jing: String = "paid") -> SplitService {
        let splits = SplitService(defaults: UserDefaults(suiteName: "penny-\(UUID().uuidString)")!)
        let me = SplitPerson(id: "me", name: "Evan", colorIndex: 0, isMe: true)
        splits.adopt(SentSplit(id: "tj", title: "Trader Joe's run", method: "Apple Card", createdAt: .now, total: "40.00", itemIDs: [],
                               people: [me, SplitPerson(id: "sam", name: "Sam Lee", colorIndex: 1, contact: "sam@example.com"),
                                        SplitPerson(id: "jing", name: "Jing Allen", colorIndex: 2, contact: "4155550134")],
                               shares: ["sam": SplitShare(name: "Sam Lee", total: "15.74", status: sam),
                                        "jing": SplitShare(name: "Jing Allen", total: "9.60", status: jing)]))
        return splits
    }

    func testRemindWritesAMessageForEachFriendWhoOwes() throws {
        XCTAssertTrue(PennyPlanner.isAction("Remind everyone who hasn't paid"))
        let plan = try XCTUnwrap(PennyPlanner.reply(to: "Remind everyone who hasn't paid", splits: setup()).plan)
        XCTAssertEqual(plan.kind, .remind)
        XCTAssertEqual(plan.lines.map(\.name), ["Sam Lee"], "Jing already paid")
        let line = plan.lines[0]
        XCTAssertEqual(line.cents, 1574)
        XCTAssertEqual(line.to, "sam@example.com")
        XCTAssertEqual(line.splitIDs, ["tj"])
        XCTAssertTrue(line.message.contains("Hi Sam!"))
        XCTAssertTrue(line.message.contains("$15.74"))
        XCTAssertTrue(line.message.contains("Trader Joe's run"))
    }

    func testRequestReadsWhoHowMuchAndWhatFor() throws {
        for said in ["Ask Sam for $45 for his half of the Airbnb", "Request $45 from Sam for his half of the Airbnb", "Invoice Sam $45 for his half of the Airbnb"] {
            let line = try XCTUnwrap(PennyPlanner.reply(to: said, splits: setup()).plan?.lines.first, said)
            XCTAssertEqual(line.name, "Sam Lee")
            XCTAssertEqual(line.cents, 4500)
            XCTAssertEqual(line.note, "Half of the Airbnb", "keeps capitals")
            XCTAssertTrue(line.message.contains("$45.00 for half of the Airbnb"))
        }
    }

    func testTyposAndMisheardWordsStillWork() {
        for said in ["remnd Sam", "re mind Sam", "Reqest Sam $5", "in voice Jing $10"] { XCTAssertTrue(PennyPlanner.isAction(said), said) }
        XCTAssertFalse(PennyPlanner.isAction("How much did I spend around the holidays?"))
        XCTAssertFalse(PennyPlanner.isAction("What was my biggest bill this month?"), "a question, not a request")
        XCTAssertEqual(PennyPlanner.amount(in: PennyPlanner.normalized("request jing 5")), 500)
    }

    func testRemindingAFriendWhoPaidSaysSo() {
        let reply = PennyPlanner.reply(to: "Remind Jing", splits: setup())
        XCTAssertNil(reply.plan)
        XCTAssertTrue(reply.text.contains("doesn't owe you"))
        XCTAssertNil(PennyPlanner.reply(to: "Remind everyone", splits: setup(sam: "paid")).plan)
    }

    func testAskOffersFriendsThenAmountsAndRemembersTheQuestion() throws {
        let splits = setup()
        let people = PennyPlanner.knownPeople(splits).map(\.name)
        var context = PennyContext()
        let who = PennyPlanner.reply(to: "request", splits: splits, context: &context)
        XCTAssertNil(who.plan)
        XCTAssertEqual(who.followUps.map(\.text), ["Ask Sam", "Ask Jing"])
        XCTAssertTrue(who.followUps.allSatisfy(\.isChoice), "drawn as Penny's box")

        XCTAssertTrue(PennyPlanner.isAction("Jing", context: context, people: people))
        let howMuch = PennyPlanner.reply(to: "Jing", splits: splits, context: &context)
        XCTAssertEqual(howMuch.followUps.map(\.action), ["$5", "$10", "$20", "$50"])
        let line = try XCTUnwrap(PennyPlanner.reply(to: "18.50", splits: splits, context: &context).plan?.lines.first)
        XCTAssertEqual(line.name, "Jing Allen")
        XCTAssertEqual(line.cents, 1850)
        XCTAssertNil(context.waiting)
    }

    func testANewQuestionOrNeverMindLeavesTheRequest() {
        let splits = setup()
        var context = PennyContext()
        _ = PennyPlanner.reply(to: "request", splits: splits, context: &context)
        XCTAssertFalse(PennyPlanner.isAction("How much did I spend this month?", context: context, people: ["Sam Lee"]))
        let stop = PennyPlanner.reply(to: "never mind", splits: splits, context: &context)
        XCTAssertNil(stop.plan)
        XCTAssertTrue(stop.text.contains("Nothing was sent"))
        XCTAssertNil(context.waiting)
    }

    func testSheNeverOffersToMoveMoney() {
        for said in ["Refund Jing $5", "Pay Sam back $20", "Send Sam $20", "Reimburse Jing $12"] {
            XCTAssertTrue(PennyPlanner.isAction(said), said)
            let reply = PennyPlanner.reply(to: said, splits: setup())
            XCTAssertNil(reply.plan, said)
            XCTAssertTrue(reply.text.contains("can't move money"), said)
        }
        XCTAssertFalse(PennyPlanner.menu.contains { $0.text.localizedCaseInsensitiveContains("refund") })
    }
}
