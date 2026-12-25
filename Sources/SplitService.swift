import Foundation
import SwiftUI
import Combine

/// Someone a bill can be split with: you, people in your household, or friends you added before.
struct SplitPerson: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var colorIndex: Int
    var isMe = false
    /// Phone number or email, when known, so a request in Messages goes straight to them.
    var contact: String? = nil

    var color: Color { SplitPerson.palette[colorIndex % SplitPerson.palette.count] }
    var hex: String { SplitPerson.hexes[colorIndex % SplitPerson.hexes.count] }
    var initial: String { String(name.prefix(1)).uppercased() }

    /// Green is yours; every friend gets the next colour no one else has.
    static let hexes = ["#5E8B4A", "#E08A4F", "#4F7FB8", "#C9637A", "#9A6FC4", "#D1A23B", "#3E9C94", "#B5654A",
                        "#5A6FD6", "#E06C9F", "#7FA83A", "#2F8FC9", "#8C6A4F", "#D9574A"]
    static let palette = hexes.map { Color(hex: $0) }

    /// One colour each for the first friends; after that, two colours blended, so every avatar still looks different.
    var colors: [Color] { SplitPerson.colors(for: colorIndex) }
    var avatar: AnyShapeStyle { SplitPerson.fill(colors) }

    static func colors(for index: Int) -> [Color] {
        let count = palette.count, first = index % count
        guard index >= count else { return [palette[first]] }
        var second = (first + 1 + 3 * (index / count)) % count
        if second == first { second = (second + 1) % count }
        return [palette[first], palette[second]]
    }

    static func fill(_ colors: [Color]) -> AnyShapeStyle {
        colors.count > 1
            ? AnyShapeStyle(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            : AnyShapeStyle(colors.first ?? palette[0])
    }
}

extension SplitPerson {
    private enum OlderKeys: String, CodingKey { case venmo }

    /// Friends saved by earlier versions kept a phone, an email or a payment username under another name. The
    /// phone and email still reach them; a username doesn't, so it's left behind.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        colorIndex = try values.decode(Int.self, forKey: .colorIndex)
        isMe = try values.decodeIfPresent(Bool.self, forKey: .isMe) ?? false
        let older = try? decoder.container(keyedBy: OlderKeys.self).decodeIfPresent(String.self, forKey: .venmo)
        contact = (try values.decodeIfPresent(String.self, forKey: .contact) ?? older).flatMap(Contact.clean)
    }
}

/// A way to reach someone in Messages: a US phone number or an email.
enum Contact {
    /// "(312) 555-0199" → "3125550199", " Sam@Example.com " → "sam@example.com"; nil when it's neither.
    static func clean(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil { return text.lowercased() }
        guard text.allSatisfy({ $0.isNumber || " +-().\u{00A0}".contains($0) }) else { return nil }
        let digits = text.filter(\.isNumber)
        if digits.count == 11, digits.hasPrefix("1") { return String(digits.dropFirst()) }
        // Numbers from other countries keep their plus sign, even ten digits long like +65 9123 4567.
        if text.hasPrefix("+") { return (8...15).contains(digits.count) ? "+" + digits : nil }
        return digits.count == 10 ? digits : nil
    }

    /// How a saved phone or email reads in the app.
    static func label(_ contact: String) -> String {
        guard contact.count == 10, contact.allSatisfy(\.isNumber) else { return contact }
        let d = Array(contact)
        return "(\(String(d[0..<3]))) \(String(d[3..<6]))-\(String(d[6..<10]))"
    }
}

/// One friend's part of a split.
struct SplitShare: Codable, Equatable {
    var name: String
    var total: String
    /// "sent" (saved, not asked yet), "requested" or "paid". Splits from earlier versions may also say "opened".
    var status: String
    var paidVia: String?
    /// Cents this friend had already paid when the bill was split again. Nil when it wasn't, or nobody had paid.
    var paidBefore: Int? = nil

    var cents: Int { Int(((Double(total) ?? 0) * 100).rounded()) }
    var isPaid: Bool { status == "paid" }
    /// What they have handed over so far.
    var paidCents: Int { isPaid ? max(cents, paidBefore ?? 0) : paidBefore ?? 0 }
    /// What they still owe.
    var owedCents: Int { max(0, cents - paidCents) }
    /// Paid beyond their share, because the bill came down after they paid. Yours to give back.
    var overpaidCents: Int { max(0, paidCents - cents) }
}

/// A bill that was split: kept on the phone so you can see who has paid.
struct SentSplit: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var method: String
    var createdAt: Date
    var total: String
    var itemIDs: [UUID]
    var people: [SplitPerson]
    var shares: [String: SplitShare]
    /// What was bought, as emoji, for the message.
    var emojis: String? = nil
    /// What the payment came to when it was split, in cents. Splits from earlier versions don't have it.
    var bill: Int? = nil
    /// The payment that was split. Its items can be edited or removed afterwards; this stays. Splits from earlier
    /// versions get it from `linkPayments`, while their items are still there.
    var paymentID: UUID? = nil

    /// Whether this is a split of that payment, or of something on it.
    func belongs(to tx: Payment) -> Bool {
        if let paymentID { return paymentID == tx.id }
        return !Set(itemIDs).isDisjoint(with: tx.splitIDs)
    }

    var paidCount: Int { shares.values.filter(\.isPaid).count }
    var isSettled: Bool { !shares.isEmpty && paidCount == shares.count }
}

/// A split whose payment changed afterwards, so its shares no longer fit.
struct ChangedSplit: Identifiable, Equatable {
    let split: SentSplit
    let payment: Payment
    var id: String { split.id }
    /// What was split, and what the payment comes to now.
    var was: Int { split.bill ?? split.totalCents }
    var now: Int { payment.cents }
}

/// What a split item shows on the shelf: friends still owe you, or everyone has paid.
enum SplitMark: Equatable {
    case waiting, settled
}

/// Bills split with friends, who they were split with, and who has paid. All of it stays on this phone.
@MainActor
final class SplitService: ObservableObject {
    static let shared: SplitService = {
        #if DEBUG
        // Made-up splits for screenshots never mix with real ones.
        if ProcessInfo.processInfo.arguments.contains("-demo-wallet") { return SplitService(defaults: .demo("little-wallet-demo-splits")) }
        #endif
        return SplitService()
    }()

    @Published private(set) var splits: [SentSplit] = []
    @Published private(set) var friends: [SplitPerson] = []

    private let splitsKey = "little-wallet-splits-v1"
    private let friendsKey = "little-wallet-split-friends-v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: splitsKey), let list = try? JSONDecoder().decode([SentSplit].self, from: data) { splits = list }
        if let data = defaults.data(forKey: friendsKey), let list = try? JSONDecoder().decode([SplitPerson].self, from: data) { friends = list }
        // Friends saved before colours were handed out one each may share one; give them their own.
        var used: Set<Int> = [0]
        var changed = false
        for index in friends.indices {
            if used.contains(friends[index].colorIndex) {
                friends[index].colorIndex = (1...).first { !used.contains($0) }!
                changed = true
            }
            used.insert(friends[index].colorIndex)
        }
        if changed { saveFriends() }
    }

    /// The first colour no friend has yet. Yours is 0.
    private var nextColor: Int {
        let used = Set(friends.map(\.colorIndex))
        return (1...).first { !used.contains($0) }!
    }

    /// The splits of a payment, newest first.
    func splits(for tx: Payment) -> [SentSplit] {
        splits.filter { $0.belongs(to: tx) }.sorted { $0.createdAt > $1.createdAt }
    }

    /// Whether a payment was split, and whether everyone has paid. Nil when it never was.
    func mark(for tx: Payment) -> SplitMark? {
        let found = splits(for: tx)
        guard !found.isEmpty else { return nil }
        return found.allSatisfy(\.isSettled) ? .settled : .waiting
    }

    /// The payment a split belongs to, while it's still in the wallet.
    static func payment(for split: SentSplit, in payments: [Payment]) -> Payment? {
        payments.first { split.belongs(to: $0) }
    }

    /// Splits from earlier versions knew their payment only by its items, and lost it when those were removed.
    /// This writes the payment down while it can still be found.
    func linkPayments(_ payments: [Payment]) {
        var changed = false
        for index in splits.indices where splits[index].paymentID == nil {
            guard let tx = Self.payment(for: splits[index], in: payments) else { continue }
            splits[index].paymentID = tx.id
            changed = true
        }
        if changed { saveSplits() }
    }

    /// The payment, when its amount changed after it was split, so the shares no longer fit. Nil when they do.
    static func changedPayment(for split: SentSplit, in payments: [Payment]) -> Payment? {
        guard let tx = payment(for: split, in: payments), tx.cents > 0 else { return nil }
        // Before the bill was saved with the split, only a split of the whole payment shows what it was.
        guard let bill = split.bill ?? (split.itemIDs.contains(tx.id) ? split.totalCents : nil) else { return nil }
        return bill == tx.cents ? nil : tx
    }

    /// The splits among these whose payment changed since, newest first.
    static func changed(_ splits: [SentSplit], in payments: [Payment]) -> [ChangedSplit] {
        splits.sorted { $0.createdAt > $1.createdAt }.compactMap { split in
            changedPayment(for: split, in: payments).map { ChangedSplit(split: split, payment: $0) }
        }
    }

    @discardableResult
    func rememberFriend(named raw: String, contact: String? = nil) -> SplitPerson? {
        let name = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !name.isEmpty else { return nil }
        let contact = contact.flatMap(Contact.clean)
        if let index = friends.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            if let contact, friends[index].contact == nil {
                friends[index].contact = contact
                saveFriends()
            }
            return friends[index]
        }
        let person = SplitPerson(id: "f" + UUID().uuidString.prefix(8).lowercased(), name: name, colorIndex: nextColor, contact: contact)
        friends.append(person)
        saveFriends()
        return person
    }

    /// Saves a friend's phone or email. Returns false when it's neither.
    @discardableResult
    func setContact(_ raw: String, for id: String) -> Bool {
        guard let index = friends.firstIndex(where: { $0.id == id }) else { return false }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { friends[index].contact = nil; saveFriends(); return true }
        guard let contact = Contact.clean(trimmed) else { return false }
        friends[index].contact = contact
        saveFriends()
        return true
    }

    /// Their phone or email as saved now; it may have been added after the split.
    /// The split's own copy counts only for a friend since forgotten: one that was removed stays removed.
    func contact(for person: SplitPerson) -> String? {
        if let friend = friends.first(where: { $0.id == person.id }) { return friend.contact }
        return person.contact
    }

    func forget(_ person: SplitPerson) {
        friends.removeAll { $0.id == person.id }
        saveFriends()
    }

    /// An emoji for a line: the thing's own when it's a common one, else the category's.
    static func emoji(for name: String, category: SpendCategory) -> String {
        let name = name.lowercased()
        let known: [(String, String)] = [
            ("pudding", "🍮"), ("chow fun", "🍜"), ("noodle", "🍜"), ("ramen", "🍜"), ("pho ", "🍜"), ("dumpling", "🥟"),
            ("strawberr", "🍓"), ("blueberr", "🫐"), ("banana", "🍌"), ("grape", "🍇"), ("lemon", "🍋"), ("orange", "🍊"),
            ("avocado", "🥑"), ("tomato", "🍅"), ("carrot", "🥕"), ("broccoli", "🥦"), ("lettuce", "🥬"), ("spinach", "🥬"),
            ("pepper", "🫑"), ("corn", "🌽"), ("potato", "🥔"), ("mushroom", "🍄"), ("cheese", "🧀"), ("butter", "🧈"),
            ("yogurt", "🥣"), ("milk", "🥛"), ("egg", "🥚"), ("bread", "🍞"), ("sourdough", "🍞"), ("baguette", "🥖"),
            ("croissant", "🥐"), ("salmon", "🐟"), ("fish", "🐟"), ("shrimp", "🍤"), ("chicken", "🍗"), ("bacon", "🥓"),
            ("steak", "🥩"), ("beef", "🥩"), ("pizza", "🍕"), ("dumpling", "🥟"), ("ice cream", "🍨"), ("juice", "🧃"),
            ("coffee", "☕️"), ("tea", "🍵"), ("cola", "🥤"), ("soda", "🥤"), ("water", "💧"), ("apple", "🍎"),
        ]
        return known.first { name.contains($0.0) }?.1 ?? category.emoji
    }

    /// Marks a share paid once the money reaches you, by cash, bank or Apple Cash.
    func markPaid(split id: String, person: String, via: String = "marked by you") {
        guard let index = splits.firstIndex(where: { $0.id == id }) else { return }
        splits[index].shares[person]?.status = "paid"
        splits[index].shares[person]?.paidVia = via
        saveSplits()
    }

    /// Takes back a "paid" tapped by mistake.
    func markUnpaid(split id: String, person: String) {
        guard let index = splits.firstIndex(where: { $0.id == id }), splits[index].shares[person]?.isPaid == true else { return }
        splits[index].shares[person]?.status = "requested"
        splits[index].shares[person]?.paidVia = nil
        // Paid in full before splitting again: that payment is the one being taken back.
        if let share = splits[index].shares[person], (share.paidBefore ?? 0) >= share.cents { splits[index].shares[person]?.paidBefore = nil }
        saveSplits()
    }

    /// You returned what a friend had paid beyond their share. Someone no longer on the bill leaves the split.
    func markReturned(split id: String, person: String) {
        guard let index = splits.firstIndex(where: { $0.id == id }), let share = splits[index].shares[person], share.overpaidCents > 0 else { return }
        if share.cents > 0 {
            splits[index].shares[person]?.paidBefore = nil
        } else {
            splits[index].shares[person] = nil
            splits[index].people.removeAll { $0.id == person }
        }
        saveSplits()
    }

    /// Saves a split: each friend's exact share in cents, ready to ask for.
    /// Splitting again passes the old split's id, so nobody owes for the same bill twice, and what friends already
    /// paid counts towards their new share. `bill` is the payment's amount in cents, to notice when it changes, and
    /// `payment` its id, so the split stays with it when its items change.
    @discardableResult
    func record(title: String, method: String, people: [SplitPerson], itemIDs: [UUID], emojis: String,
                     totals: [String: Int], bill: Int? = nil, payment: UUID? = nil, replacing old: String? = nil) -> SentSplit {
        let id = "s" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16).lowercased()
        var shares: [String: SplitShare] = [:]
        for person in people where !person.isMe {
            let cents = totals[person.id] ?? 0
            guard cents > 0 else { continue }
            shares[person.id] = SplitShare(name: person.name, total: String(format: "%d.%02d", cents / 100, cents % 100),
                                           status: "sent")
        }
        var people = people
        if let before = old.flatMap({ id in splits.first { $0.id == id } }) {
            for (person, share) in before.shares where share.paidCents > 0 {
                // Someone who paid and is no longer on the bill stays until they get it back.
                var new = shares[person] ?? SplitShare(name: share.name, total: "0.00", status: "sent")
                new.paidBefore = share.paidCents
                if new.owedCents == 0 { new.status = "paid"; new.paidVia = share.paidVia }
                shares[person] = new
                if !people.contains(where: { $0.id == person }) { people += before.people.filter { $0.id == person } }
            }
        }
        let total = totals.values.reduce(0, +)
        let split = SentSplit(id: id, title: title, method: method, createdAt: .now,
                              total: String(format: "%d.%02d", total / 100, total % 100), itemIDs: itemIDs,
                              people: people, shares: shares, emojis: emojis, bill: bill, paymentID: payment)
        if let old { splits.removeAll { $0.id == old } }
        splits.append(split)
        saveSplits()
        return split
    }

    /// You asked this friend for their share.
    func markRequested(split id: String, person: String) {
        guard let index = splits.firstIndex(where: { $0.id == id }), splits[index].shares[person]?.isPaid == false else { return }
        splits[index].shares[person]?.status = "requested"
        saveSplits()
    }

    /// Keeps a split that was made elsewhere (tests, or a restored backup).
    func adopt(_ split: SentSplit) {
        splits.removeAll { $0.id == split.id }
        splits.append(split)
        saveSplits()
    }

    func delete(_ id: String) {
        splits.removeAll { $0.id == id }
        saveSplits()
    }

    private func saveSplits() {
        if let data = try? JSONEncoder().encode(splits) { defaults.set(data, forKey: splitsKey) }
    }

    private func saveFriends() {
        if let data = try? JSONEncoder().encode(friends) { defaults.set(data, forKey: friendsKey) }
    }
}

extension SplitService {
    /// The payments with `paidBack` filled in: every share a friend has actually paid, on the payment it splits.
    func netted(_ payments: [Payment]) -> [Payment] {
        var owner: [UUID: UUID] = [:]
        for tx in payments { for line in tx.splitIDs { owner[line] = tx.id } }
        let known = Set(payments.map(\.id))
        var back: [UUID: Int] = [:]
        for split in splits {
            // The same rule as `belongs(to:)`, without going through every payment for every split.
            let found = split.paymentID.map { known.contains($0) ? $0 : nil } ?? split.itemIDs.lazy.compactMap({ owner[$0] }).first
            guard let tx = found else { continue }
            back[tx, default: 0] += split.shares.values.reduce(0) { $0 + $1.paidCents }
        }
        return payments.map { tx in
            var tx = tx
            let cents = back[tx.id] ?? 0
            tx.paidBack = cents > 0 && !tx.isRefund ? min(tx.amount, Double(cents) / 100) : nil
            return tx
        }
    }
}

/// Splits `total` cents by `weights` so the parts always add up exactly (largest remainders).
enum SplitMath {
    static func spread(_ total: Int, weights: [Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard sum > 0 else { return weights.indices.map { $0 == 0 ? total : 0 } }
        let exact = weights.map { Double(total) * Double($0) / Double(sum) }
        var parts = exact.map { Int($0.rounded(.down)) }
        var left = total - parts.reduce(0, +)
        let order = exact.indices.sorted { a, b in
            let fa = exact[a] - exact[a].rounded(.down), fb = exact[b] - exact[b].rounded(.down)
            return fa != fb ? fa > fb : a < b
        }
        for i in order where left > 0 {
            parts[i] += 1
            left -= 1
        }
        return parts
    }

    /// Each person's total in cents, given each line's price and who shares it.
    static func totals(lines: [(cents: Int, people: [String])], people: [String]) -> [String: Int] {
        var result = Dictionary(uniqueKeysWithValues: people.map { ($0, 0) })
        for line in lines where !line.people.isEmpty {
            for (person, part) in zip(line.people, spread(line.cents, weights: line.people.map { _ in 1 })) {
                result[person, default: 0] += part
            }
        }
        return result
    }
}

extension Color {
    /// "#RRGGBB"
    init(hex: String) {
        let value = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
