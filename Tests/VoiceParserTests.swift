import XCTest
@testable import LittleWallet

final class VoiceParserTests: XCTestCase {
    private let friends = ["Sam", "Kate Bell"]

    func testOnePricedItem() {
        let plan = VoiceParser.parse("$13 strawberry")
        XCTAssertEqual(plan.lines, [.init(name: "Strawberry", cents: 1300)])
        XCTAssertFalse(plan.wantsSplit)
    }

    func testSeveralItemsAndTheShop() {
        let plan = VoiceParser.parse("I bought strawberries for $13 and milk 4 dollars at Trader Joe's")
        XCTAssertEqual(plan.store, "Trader Joe's")
        XCTAssertEqual(plan.lines, [.init(name: "Strawberries", cents: 1300), .init(name: "Milk", cents: 400)])
        XCTAssertEqual(plan.totalCents, 1700)
    }

    func testSplitWithFriendsMatchesMisheardNames() {
        let plan = VoiceParser.parse("Split $13 strawberries with Sam and Kit", friends: friends)
        XCTAssertTrue(plan.wantsSplit)
        XCTAssertEqual(plan.people, ["Sam", "Kate Bell"])
        XCTAssertEqual(plan.lines, [.init(name: "Strawberries", cents: 1300)])
        XCTAssertEqual(plan.shares, [434, 433, 433], "Three people, exact to the cent")
    }

    func testSpokenNumbersAndNoFood() {
        let plan = VoiceParser.parse("Seven dollars split up")
        XCTAssertTrue(plan.wantsSplit)
        XCTAssertEqual(plan.lines, [.init(name: "Payment", cents: 700)])
    }

    func testSplitUpAnItem() {
        let plan = VoiceParser.parse("Split up strawberry $13")
        XCTAssertTrue(plan.wantsSplit)
        XCTAssertEqual(plan.lines, [.init(name: "Strawberry", cents: 1300)])
    }

    func testQuantityAndEach() {
        XCTAssertEqual(VoiceParser.parse("2 milks $4 each").lines, [.init(name: "Milks", quantity: 2, cents: 800)])
    }

    func testAndInsideAName() {
        XCTAssertEqual(VoiceParser.parse("mac and cheese $5").lines, [.init(name: "Mac and cheese", cents: 500)])
    }

    func testSplitSomeWaysWithoutNames() {
        let plan = VoiceParser.parse("split three ways eggs six dollars")
        XCTAssertEqual(plan.headcount, 3)
        XCTAssertEqual(plan.lines, [.init(name: "Eggs", cents: 600)])
        XCTAssertEqual(plan.shares, [200, 200, 200])
    }

    func testBetweenMeAndFriends() {
        let plan = VoiceParser.parse("Twenty five dollars at Costco split between me, Sam and Kate", friends: friends)
        XCTAssertEqual(plan.store, "Costco")
        XCTAssertEqual(plan.people, ["Sam", "Kate Bell"])
        XCTAssertEqual(plan.lines, [.init(name: "Payment", cents: 2500)])
        XCTAssertEqual(plan.shares, [834, 833, 833])
    }

    func testDollarsAndCents() {
        XCTAssertEqual(VoiceParser.parse("bread 3 dollars and 50 cents").lines, [.init(name: "Bread", cents: 350)])
    }

    func testAmountsOverAHundredInWords() {
        let said = ["two hundred fifty dollars": 25_000, "one hundred twenty five dollars": 12_500,
                    "a hundred dollars": 10_000, "two thousand dollars": 200_000,
                    "a hundred and fifty dollars": 15_000, "one hundred and five dollars": 10_500,
                    "one thousand two hundred and thirty four dollars": 123_400, "nineteen hundred bucks": 190_000,
                    "twelve thousand five hundred dollars": 1_250_000, "one hundred twenty-five dollars": 12_500,
                    "two hundred dollars and fifty cents": 20_050]
        for (text, cents) in said {
            XCTAssertEqual(VoiceParser.parse(text).lines, [.init(name: "Payment", cents: cents)], text)
        }
        XCTAssertEqual(VoiceParser.amounts(in: "rent two thousand dollars and lamp a hundred and fifty dollars"), [200_000, 15_000])
    }

    func testAThousandWithAComma() {
        XCTAssertEqual(VoiceParser.parse("$1,250 rent").lines, [.init(name: "Rent", cents: 125_000)])
        XCTAssertEqual(VoiceParser.parse("Sofa $1,250.50 at Costco").lines, [.init(name: "Sofa", cents: 125_050)])
        XCTAssertEqual(VoiceParser.amounts(in: "1,250 dollars"), [125_000])
    }

    func testAndStillSeparatesTwoThings() {
        XCTAssertEqual(VoiceParser.parse("shoes one hundred and two shirts forty dollars").lines,
                       [.init(name: "Shoes", cents: 10_000), .init(name: "Shirts", quantity: 2, cents: 4_000)])
        XCTAssertEqual(VoiceParser.parse("jacket two hundred and socks ten dollars").lines,
                       [.init(name: "Jacket", cents: 20_000), .init(name: "Socks", cents: 1_000)])
        XCTAssertEqual(VoiceParser.parse("jacket for a hundred and fifty, socks ten dollars").lines,
                       [.init(name: "Jacket", cents: 15_000), .init(name: "Socks", cents: 1_000)])
        XCTAssertEqual(VoiceParser.numbersFromWords("a Thousand Island dressing"), "a Thousand Island dressing")
        XCTAssertEqual(VoiceParser.numbersFromWords("twelve fifty"), "12 50")
    }

    func testModelAnswersAreTidied() {
        let raw = VoicePlan(store: " ", lines: [.init(name: "avocados", quantity: 3, cents: 600), .init(name: "Nothing", cents: 0)],
                            people: ["me", "Kit", "Sam"])
        let plan = VoiceParser.tidy(raw, friends: friends)
        XCTAssertEqual(plan.lines, [.init(name: "Avocados", quantity: 3, cents: 600)])
        XCTAssertEqual(plan.people, ["Kate Bell", "Sam"])
        XCTAssertTrue(plan.wantsSplit)
    }
}
