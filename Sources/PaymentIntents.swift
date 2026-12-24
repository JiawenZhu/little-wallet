import AppIntents
import Foundation

/// Reads what the Shortcuts automation hands over. Each blank should hold one thing, but a blank set to the whole
/// Shortcut Input, or to the wrong detail, puts the amount somewhere else; it's found there instead of being lost.
enum TapReader {
    static func read(merchant: String, amount: String, card: String) -> (merchant: String, amount: Double, card: String) {
        let clean = { (text: String) in text.trimmingCharacters(in: .whitespacesAndNewlines) }
        var shop = clean(merchant)
        let written = clean(amount)
        // "$9.44", "9.44", "9.44 kr": nothing but the figure. "CVS 1234" is a shop with its number, not a price.
        let words = written.filter(\.isLetter)
        let plain = words.isEmpty || currencies.contains(words.lowercased())
        if let value = priced(written) ?? (plain ? WalletStore.amount(written) : nil), value > 0 {
            return (stripped(shop), isNegative(written) ? -value : value, clean(card))
        }
        for other in [merchant, card] {
            if let value = priced(other), value > 0 {
                // The blanks were swapped: the amount's blank may hold the shop.
                if stripped(shop).isEmpty { shop = words.isEmpty ? "" : written }
                return (stripped(shop), value, stripped(clean(card)))
            }
        }
        return (shop, 0, clean(card))
    }

    /// "-$5.00", "−5.00" or "$-5.00": money coming back. Only a minus that starts the amount counts, not a dash after a name.
    static func isNegative(_ amount: String) -> Bool {
        amount.trimmingCharacters(in: .whitespacesAndNewlines).range(of: #"^(?:[$€£¥]\s?)?[-−]"#, options: .regularExpression) != nil
    }

    private static let currencies = Set(Locale.commonISOCurrencyCodes.map { $0.lowercased() })
        .union(["kr", "zł", "kč", "fr", "ft", "lei", "tl", "rs", "rm", "dollar", "dollars"])

    private static let price = #"(?:[$€£¥]\s?\d[\d.,]*|(?<![\w.,])\d[\d.,]*\s?(?:USD|EUR|GBP|CAD|AUD|JPY|CNY)\b|\b(?:USD|EUR|GBP|CAD|AUD|JPY|CNY)\s?\d[\d.,]*)"#

    /// A figure with its currency written next to it.
    private static func priced(_ text: String) -> Double? {
        text.range(of: price, options: .regularExpression).map { WalletStore.amount(text[$0].trimmingCharacters(in: CharacterSet(charactersIn: ".,"))) }
    }

    /// The text without a price in it.
    private static func stripped(_ text: String) -> String {
        guard text.range(of: price, options: .regularExpression) != nil else { return text }
        return text.replacingOccurrences(of: price, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–·,|")))
    }
}

/// Tells an open Little Wallet that the automation just saved a tap, even when it ran in its own process.
enum TapSignal {
    private static let name = "com.jiawenzhu.littlewallet.tap-saved" as CFString

    static func send() {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name), nil, nil, true)
    }

    /// Call once, when the app starts.
    static func listen() {
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            Task { @MainActor in WalletStore.shared.reloadSaved() }
        }, name, nil, .deliverImmediately)
    }
}

/// What the Shortcuts "Payment" automation runs after every Apple Pay tap: it saves the payment without
/// opening the app.
struct LogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Save Payment"
    static var description = IntentDescription("Save a payment to Little Wallet. Add it to a Wallet Payment automation to track every tap.")
    static var openAppWhenRun = false

    @Parameter(title: "Merchant", default: "")
    var merchant: String

    @Parameter(title: "Amount", default: "")
    var amount: String

    @Parameter(title: "Card", default: "")
    var card: String

    /// Reads like a sentence in Shortcuts, which also helps Siri pick the right blanks when it builds the shortcut.
    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$amount) from \(\.$merchant), paid with \(\.$card)")
    }

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let tap = TapReader.read(merchant: merchant, amount: amount, card: card)
        let (saved, soFar) = await MainActor.run {
            let store = WalletStore.shared
            store.reloadSaved()
            let saved = store.add(merchant: tap.merchant, amount: tap.amount, card: tap.card, source: .tap)
            let spent = SplitService.shared.netted(store.transactions)
                .filter { Calendar.current.isDate($0.date, equalTo: saved.date, toGranularity: .month) }.reduce(0) { $0 + $1.spent }
            return (saved, spent)
        }
        TapSignal.send()
        await TapNotifier.saved(saved, monthSoFar: soFar)
        return .result(dialog: saved.cents == 0 ? "Saved \(saved.merchant). Open Little Wallet to add the amount."
            : saved.isRefund ? "Saved a \(saved.unsignedAmount) refund from \(saved.merchant)."
                                                : "Saved \(saved.formattedAmount) at \(saved.merchant).")
    }
}

struct LittleWalletShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogPaymentIntent(),
                    phrases: ["Save a payment to \(.applicationName)", "Track a payment with \(.applicationName)",
                              "Save a card tap to \(.applicationName)", "Log a payment in \(.applicationName)"],
                    shortTitle: "Save Payment", systemImageName: "creditcard.fill")
    }
}
