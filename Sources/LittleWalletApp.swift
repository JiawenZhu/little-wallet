import SwiftUI

@main
struct LittleWalletApp: App {
    @StateObject private var store = WalletStore.shared
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var phase
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @AppStorage(AppStyle.key) private var style = AppStyle.classic

    init() { Theme.style = .saved }

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .onOpenURL { url in if !CashRelay.shared.handle(url) { _ = store.handleIncomingURL(url) } }
                .onChange(of: phase, initial: true) { _, now in
                    if now == .active { store.reloadSaved(); store.logDueRecurring(); SplitService.shared.linkPayments(store.transactions) }
                }
                .preferredColorScheme(style.scheme(appearance))
                .tint(Theme.accent)
        }
    }
}

#if DEBUG
extension WalletStore {
    /// Screenshots and design checks only (`-demo-wallet`): a believable month, never saved over real data.
    static func demo() -> WalletStore {
        let name = "little-wallet-demo"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = WalletStore(defaults: defaults)
        let now = Date.now
        func at(_ daysAgo: Int, _ hour: Int) -> Date {
            let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!
            return Calendar.current.date(bySettingHour: hour, minute: 12, second: 0, of: day)!
        }
        let rows: [(String, Double, Int, Int, String, PaymentSource, [LineItem])] = [
            ("Trader Joe's", 21.65, 0, 10, "Apple Card", .tap, [LineItem(name: "Strawberries", quantity: 2, price: 10.83),
                                                                 LineItem(name: "Greek yogurt", price: 5.49), LineItem(name: "Milk", price: 5.33)]),
            ("Uber", 18.40, 0, 8, "Apple Card", .tap, []),
            ("Blue Bottle Coffee", 6.75, 1, 9, "Debit", .tap, []),
            ("Chipotle", 13.00, 1, 13, "Apple Card", .voice, []),
            ("Netflix", 15.49, 2, 7, "Apple Card", .tap, []),
            ("Whole Foods Market", 38.40, 3, 18, "Debit", .tap, []),
            ("Shell", 42.10, 4, 17, "Apple Card", .tap, []),
            ("Target", 64.20, 5, 15, "Debit", .tap, []),
            ("CVS Pharmacy", 12.35, 6, 11, "Cash", .manual, []),
            ("Comcast", 79.99, 7, 9, "Debit", .manual, []),
            ("AMC Theatres", 31.50, 8, 20, "Apple Card", .tap, []),
            ("Costco", 112.80, 9, 16, "Apple Card", .tap, []),
            ("Sushi Ran", 86.00, 10, 19, "Apple Card", .voice, []),
            // The month before, so there's something to compare with.
            ("Whole Foods Market", 71.20, 25, 18, "Debit", .tap, []), ("Uber", 23.10, 27, 22, "Apple Card", .tap, []),
            ("Costco", 148.35, 29, 14, "Apple Card", .tap, []), ("Blue Bottle Coffee", 7.25, 31, 9, "Debit", .tap, []),
            ("Netflix", 15.49, 32, 7, "Apple Card", .tap, []), ("Zara", 89.90, 34, 16, "Apple Card", .tap, []),
            ("Shell", 46.70, 36, 17, "Apple Card", .tap, []), ("Comcast", 79.99, 37, 9, "Debit", .manual, []),
            ("Sushi Ran", 62.00, 40, 19, "Apple Card", .tap, []), ("Trader Joe's", 54.15, 43, 11, "Apple Card", .tap, []),
            ("AMC Theatres", 28.00, 46, 20, "Apple Card", .tap, []), ("CVS Pharmacy", 18.60, 49, 12, "Cash", .manual, []),
        ]
        for row in rows {
            let saved = store.add(merchant: row.0, amount: row.1, date: at(row.2, row.3), card: row.4, source: row.5, items: row.6)
            // Receipt photos for screenshots, from `-scan-image <path>`.
            if ["Trader Joe's", "Costco", "Sushi Ran"].contains(row.0), let path = UserDefaults.standard.string(forKey: "demo-receipt"),
               let photo = UIImage(contentsOfFile: path) {
                store.attachReceipt(photo, to: saved.id)
            }
        }
        // Part of the Target trip, returned (`-demo-refund`).
        if ProcessInfo.processInfo.arguments.contains("-demo-refund") {
            store.add(merchant: "Target", amount: -24.20, date: max(now, at(0, 11)), card: "Debit", source: .manual)
        }
        // Two bills still to come and one paused.
        let calendar = Calendar.current
        store.recurring = [
            Recurring(merchant: "Electric bill", amount: 84.20, category: .bills, card: "Debit", every: .monthly,
                      start: calendar.date(byAdding: .day, value: -27, to: now)!, logged: 1),
            Recurring(merchant: "Spotify", amount: 11.99, category: .fun, card: "Apple Card", every: .monthly,
                      start: calendar.date(byAdding: .day, value: -18, to: now)!, logged: 1),
            Recurring(merchant: "Gym", amount: 39.00, category: .health, card: "Debit", every: .monthly,
                      start: calendar.date(byAdding: .day, value: -10, to: now)!, logged: 1, paused: true),
        ]
        // A split with one friend still to pay, so Penny has someone to remind (`-demo-splits`).
        let edited = UserDefaults.standard.double(forKey: "demo-changed-split")
        if ProcessInfo.processInfo.arguments.contains("-demo-splits"), edited == 0 {
            let me = SplitPerson(id: "me", name: "Evan", colorIndex: 0, isMe: true)
            let sam = SplitPerson(id: "demo-sam", name: "Sam Lee", colorIndex: 1)
            let jing = SplitPerson(id: "demo-jing", name: "Jing Allen", colorIndex: 2)
            SplitService.shared.adopt(SentSplit(id: "demo-tj", title: "Trader Joe's run", method: "Apple Card", createdAt: at(1, 18), total: "21.65",
                                                itemIDs: [], people: [me, sam, jing], shares: [
                                                    "demo-sam": SplitShare(name: "Sam Lee", total: "7.22", status: "requested"),
                                                    "demo-jing": SplitShare(name: "Jing Allen", total: "7.21", status: "sent"),
                                                ]))
        }
        // The newest payment, split three ways with Sam paid, then edited (`-demo-changed-split 27.65`).
        if edited > 0, var tx = store.transactions.first {
            let service = SplitService.shared, me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true)
            if let sam = service.rememberFriend(named: "Sam Lee"), let jing = service.rememberFriend(named: "Jing Allen") {
                let parts = SplitMath.spread(tx.cents, weights: [1, 1, 1])
                let split = service.record(title: tx.merchant, method: tx.card, people: [me, sam, jing], itemIDs: [tx.id], emojis: "🍓",
                                           totals: [me.id: parts[0], sam.id: parts[1], jing.id: parts[2]], bill: tx.cents)
                service.markPaid(split: split.id, person: sam.id, via: "Apple Cash")
                tx.amount = edited
                store.update(tx)
            }
        }
        // The newest payment, split by item with Sam paid, then every item removed (`-demo-removed-items`).
        if ProcessInfo.processInfo.arguments.contains("-demo-removed-items"), var tx = store.transactions.first {
            let service = SplitService.shared, me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true)
            if let sam = service.rememberFriend(named: "Sam Lee") {
                let split = service.record(title: tx.merchant, method: tx.card, people: [me, sam], itemIDs: tx.items.map(\.id), emojis: "🍓",
                                           totals: [me.id: tx.cents - 1082, sam.id: 1082], bill: tx.cents, payment: tx.id)
                service.markPaid(split: split.id, person: sam.id, via: "Apple Cash")
                tx.items = []
                store.update(tx)
            }
        }
        if ProcessInfo.processInfo.arguments.contains("-demo-film") { filmData(at: at) }
        return store
    }

    /// The commercial's cast (`-demo-film`): Sam, Alex and Maya, with invented splits.
    private static func filmData(at: (Int, Int) -> Date) {
        let me = SplitPerson(id: "me", name: "You", colorIndex: 0, isMe: true)
        let service = SplitService.shared
        let sam = service.rememberFriend(named: "Sam Lee", contact: "sam@example.com") ?? me
        let alex = service.rememberFriend(named: "Alex Kim", contact: "alex@example.com") ?? me
        let maya = service.rememberFriend(named: "Maya Chen", contact: "maya@example.com") ?? me
        service.adopt(SentSplit(id: "demo-tj", title: "Trader Joe's run", method: "Apple Card", createdAt: at(0, 9), total: "84.00", itemIDs: [],
                                people: [me, sam, alex], shares: [
                                    sam.id: SplitShare(name: sam.name, total: "28.00", status: "requested"),
                                    alex.id: SplitShare(name: alex.name, total: "28.00", status: "sent"),
                                ]))
        service.adopt(SentSplit(id: "demo-dinner", title: "Golden Dragon dinner", method: "Apple Card", createdAt: at(2, 19), total: "61.92", itemIDs: [],
                                people: [me, alex, maya], shares: [
                                    alex.id: SplitShare(name: alex.name, total: "20.64", status: "sent"),
                                    maya.id: SplitShare(name: maya.name, total: "20.64", status: "paid", paidVia: "Apple Cash"),
                                ]))
    }
}

extension UserDefaults {
    /// Made-up data for screenshots, emptied each time it's opened.
    static func demo(_ name: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
#endif
