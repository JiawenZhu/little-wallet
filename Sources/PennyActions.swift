import SwiftUI

/// Messages Penny has written for you: who they're for, how much, and what they say. Nothing goes out until you
/// open one in Messages and tap send yourself.
struct PennyPlan: Identifiable, Equatable {
    enum Kind: Equatable { case remind, request }

    struct Line: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var colorIndex = 1
        var cents: Int
        /// What it's for: "Trader Joe's, Dinner" or "The Airbnb".
        var note: String
        /// Phone or email, when saved. Without one you pick the person in Messages.
        var to: String?
        var personID: String?
        /// The unpaid splits this covers, marked as asked once it's sent.
        var splitIDs: [String] = []
        /// The words of the message.
        var message = ""
    }

    var id = UUID()
    var kind: Kind
    var lines: [Line]

    var total: Int { lines.reduce(0) { $0 + $1.cents } }

    var title: String {
        switch kind {
        case .remind: return lines.count == 1 ? "Reminder for \(PennyPlanner.firstName(lines[0].name))" : "\(lines.count) reminders"
        case .request: return lines.count == 1 ? "Request to \(PennyPlanner.firstName(lines[0].name))" : "\(lines.count) requests"
        }
    }

    var symbol: String { kind == .remind ? "bell.fill" : "text.bubble.fill" }
}

extension PennyPlan.Kind {
    var memoryName: String { self == .remind ? "remind" : "request" }
}

/// Reads requests like "remind everyone who hasn't paid" or "ask Sam for $45 for the Airbnb" with plain rules, and
/// writes the messages.
enum PennyPlanner {
    static func isAction(_ raw: String) -> Bool { kind(of: normalized(raw)) != nil }

    /// Also "make it $30" and "same for Alex" right after a plan, and the answer to a question Penny just asked
    /// ("Who should I ask?" → "Sam", "the $40 one", "ok").
    static func isAction(_ raw: String, context: PennyContext, people: [String] = []) -> Bool {
        if isAction(raw) || (context.action != nil && isChange(normalized(raw))) { return true }
        guard context.waiting != nil else { return false }
        return answersPending(normalized(raw), people: people)
    }

    /// Whether a message reads as the answer to Penny's question rather than a new one.
    static func answersPending(_ text: String, people: [String]) -> Bool {
        if isCancel(text) || isYes(text) { return true }
        if text.contains("?") || text.hasPrefix("how ") || text.hasPrefix("what ") || text.hasPrefix("where ") { return false }
        if amount(in: text) != nil { return true }
        return people.contains { mentions($0, in: text) }
    }

    static func isYes(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        return ["ok", "okay", "k", "yes", "yeah", "yep", "sure", "please", "go ahead", "do it", "ok please", "yes please", "show me"].contains(t)
    }

    static func isCancel(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        return ["no", "nope", "cancel", "never mind", "nevermind", "stop", "forget it", "not now", "no thanks"].contains(t)
    }

    // MARK: - Forgiving words

    /// The action words Penny understands, and how far a typo or a mis-heard word may be from them.
    private static let verbs: [(word: String, distance: Int)] = [("remind", 1), ("request", 1), ("invoice", 2)]

    /// Lowercases and fixes what typing and dictation get wrong: "re mind Sam" means "remind Sam", "in voice" is
    /// "invoice", and a bare "5" after an action word is "$5".
    static func normalized(_ raw: String) -> String {
        var text = raw.lowercased().replacingOccurrences(of: "’", with: "'")
        for (from, to) in [("in voice", "invoice"), ("re mind", "remind"), ("re-mind", "remind")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        // Word by word: a near miss of an action word becomes that word.
        text = text.split(separator: " ", omittingEmptySubsequences: false).map { word -> String in
            let core = word.trimmingCharacters(in: .punctuationCharacters)
            guard core.count >= 5, core.allSatisfy(\.isLetter), !verbs.contains(where: { $0.word == core }) else { return String(word) }
            let close = verbs.map { ($0.word, distance(core, $0.word), $0.distance) }.filter { $0.1 <= $0.2 }.min { $0.1 < $1.1 }
            return close.map { word.replacingOccurrences(of: core, with: $0.0) } ?? String(word)
        }.joined(separator: " ")
        // "request jing 5" → "$5", when no amount is written another way.
        if amount(in: text) == nil, let range = text.range(of: #"(?<![\w.$])\d{1,6}(\.\d{1,2})?(?![\w.%])"#, options: .regularExpression) {
            text.replaceSubrange(range, with: "$" + text[range])
        }
        return text
    }

    /// Levenshtein distance, for typos.
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        guard !a.isEmpty, !b.isEmpty else { return max(a.count, b.count) }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var previous = row[0]
            row[0] = i
            for j in 1...b.count {
                let saved = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] == b[j - 1] ? 0 : 1))
                previous = saved
            }
        }
        return row[b.count]
    }

    private static func isChange(_ text: String) -> Bool {
        text.range(of: #"^(actually |no,? )?(make it|change it|make that|change that)\b|\bsame for\b|\b(too|as well)[.!?]?$|^(also|and) (ask|request|remind|invoice)\b"#, options: .regularExpression) != nil
    }

    private static func spoken(_ text: String) -> Bool {
        text.range(of: #"\b(him|her|them|he|she|they|that person|those people)\b"#, options: .regularExpression) != nil
    }

    private enum Wanted: String { case remind, request, menu, cannot }

    private static func kind(of text: String) -> Wanted? {
        let bare = text.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        let matches = { (pattern: String) in text.range(of: pattern, options: .regularExpression) != nil }
        if ["what can you do", "what else can you do", "help", "actions"].contains(bare) { return .menu }
        if matches(#"\b(remind|nudge|chase up|follow up with)\b"#) { return .remind }
        // Only as a command, so "my biggest bill this month" stays a question.
        let polite = #"^(please |can you |could you |also |and )*"#
        if matches(polite + #"(request|invoice|bill|charge)\b"#) || matches(polite + #"ask \w+.*(\bfor\b|\$|\bto pay\b)"#) || bare == "ask" { return .request }
        if matches(polite + #"(refund\b|reimburse\b|send \w+ \$|send money\b|pay \w+( and \w+)* back\b|pay back\b)"#) { return .cannot }
        return nil
    }

    /// Whether a saved suggestion is still something Penny can write.
    static func canWrite(_ request: String) -> Bool {
        switch kind(of: normalized(request)) {
        case .remind?, .request?, .menu?: return true
        case .cannot?, nil: return false
        }
    }

    // MARK: - Answering

    /// Answers with the conversation in mind, and remembers who and what the plan was about.
    @MainActor
    static func reply(to raw: String, splits: SplitService, payments: [Payment] = [], context: inout PennyContext) -> Insight {
        var text = normalized(raw)
        var request = raw
        // Finishing what Penny just asked about: "Sam", "$5", "ok" or "never mind".
        if let waiting = context.waiting, kind(of: text) == nil {
            context.pending = nil
            if isCancel(text) { return Insight(text: "No problem. Nothing was sent.") }
            let said = isYes(text) ? "" : " " + raw.trimmingCharacters(in: .whitespaces)
            let dollars = waiting.cents.map { String(format: " $%.2f", Double($0) / 100) } ?? ""
            request = verb(waiting.kind) + (waiting.names.isEmpty ? "" : " " + waiting.names.joined(separator: " and ")) + said
                + (amount(in: text) == nil ? dollars : "") + (waiting.reason.map { " for \($0)" } ?? "")
            text = normalized(request)
        }
        let people = knownPeople(splits)
        var who = named(in: text, people: people).sure.map(\.name)
        if who.isEmpty, spoken(text) {
            who = context.people
            guard !who.isEmpty else { return Insight(text: "Who do you mean? Tell me their name and I'll take it from there.") }
            // Say their names in the request, so the plan below finds them.
            request += " " + who.joined(separator: " and ")
        }
        if let last = context.action, isChange(text) {
            let said = amount(in: text)
            let cents = said ?? last.cents
            let dollars = cents.map { String(format: " $%.2f", Double($0) / 100) } ?? ""
            // A new amount is a request of its own: a reminder always says exactly what's owed.
            let action = said == nil ? verb(last.kind) : "request"
            request = "\(action) \((who.isEmpty ? last.names : who).joined(separator: " and "))\(action == "remind" ? "" : dollars)"
                + (action == "remind" ? "" : last.reason.map { " for \($0)" } ?? "")
        }
        let answer = reply(to: request, splits: splits, payments: payments)
        // A question back ("Who should I ask?") keeps the action open for the next message.
        if answer.plan == nil, let wanted = kind(of: normalized(request)), wanted == .request, answer.text.contains("?") {
            let asked = normalized(request)
            context.pending = .init(kind: wanted.rawValue, names: named(in: asked, people: people).sure.map(\.name),
                                    cents: amount(in: asked), reason: reason(in: request))
            context.pendingAt = .now
        } else {
            context.pending = nil
        }
        if let plan = answer.plan {
            let names = plan.lines.map(\.name)
            context.people = names
            context.action = .init(kind: plan.kind.memoryName, names: names,
                                   cents: Set(plan.lines.map(\.cents)).count == 1 ? plan.lines.first?.cents : nil,
                                   reason: plan.kind == .request ? plan.lines.first?.note : nil)
            context.updated = .now
        }
        return answer
    }

    /// The word for a saved action. Chats from earlier versions may hold ones that no longer exist.
    private static func verb(_ kind: String) -> String { kind == "remind" ? "remind" : "request" }

    /// `payments` shows which splits are out of date: those are split again first, not asked for at the old share.
    @MainActor
    static func reply(to raw: String, splits: SplitService, payments: [Payment] = []) -> Insight {
        let text = normalized(raw)
        let people = knownPeople(splits)
        let (named, unsure) = named(in: text, people: people)
        // Two friends called Sam: ask which one, instead of writing to both.
        if !unsure.isEmpty, let wanted = kind(of: text), wanted == .remind || wanted == .request {
            let rest = (wanted == .request ? amount(in: text).map { String(format: " $%.2f", Double($0) / 100) } ?? "" : "")
                + (wanted == .request ? reason(in: raw).map { " for \($0)" } ?? "" : "")
            return Insight(text: "Which \(firstName(unsure[0].name)) do you mean?", followUps: unsure.map { person in
                AskQuestion(text: person.name, symbol: "person.fill",
                            intent: .act("\(wanted.rawValue) \((named + [person]).map(\.name).joined(separator: " and "))\(rest)"),
                            who: person.name, color: person.colorIndex, action: "Pick")
            })
        }

        switch kind(of: text) {
        case .remind?:
            let everyone = named.isEmpty || ["everyone", "everybody", "all of them", "who hasn't", "who hasnt"].contains(where: text.contains)
            let only = everyone ? nil : ids(of: named, in: splits)
            var lines = unpaid(splits, only: only, about: text)
            let covered = Set(lines.flatMap(\.splitIDs))
            let changed = SplitService.changed(splits.splits.filter { covered.contains($0.id) }, in: payments)
            if !changed.isEmpty {
                let everyLine = lines
                lines = unpaid(splits, only: only, about: text, skipping: Set(changed.map(\.id)))
                if lines.isEmpty { return Insight(text: splitFirst(changed, asking: everyLine), changed: changed) }
            }
            guard !lines.isEmpty else {
                return Insight(text: named.isEmpty ? "Everyone's paid up. Nobody to remind!"
                    : "\(ListFormatter.localizedString(byJoining: named.map(\.name))) \(named.count == 1 ? "doesn't" : "don't") owe you anything right now.")
            }
            return Insight(headline: money(lines.reduce(0) { $0 + $1.cents }),
                           text: lines.count == 1 ? "I wrote \(firstName(lines[0].name)) a friendly reminder. Open it in Messages and send it when you're ready."
                               : "\(lines.count) friends still owe you. I wrote each of them a friendly reminder to send in Messages.",
                           plan: PennyPlan(kind: .remind, lines: lines), changed: changed).leavingOut(changed)

        case .request?:
            let cents = amount(in: text)
            guard !named.isEmpty else {
                let why = reason(in: raw).map { " for \($0)" } ?? ""
                let friends = people.prefix(4).map { person in
                    let dollars = cents.map { String(format: " $%.2f", Double($0) / 100) } ?? ""
                    return AskQuestion(text: "Ask \(firstName(person.name))\(cents.map { " for \(money($0))" } ?? "")", symbol: "text.bubble.fill",
                                       intent: .act("request \(person.name)\(dollars)\(why)"), who: person.name,
                                       detail: cents == nil ? "Pick an amount next" : "I'll write the message", color: person.colorIndex, action: "Pick")
                }
                return Insight(text: friends.isEmpty ? "Who should I ask, and how much? Split a payment with a friend first and I'll remember them."
                    : "Who should I ask, and how much? Tap a friend, or say “Ask Sam for $45 for the Airbnb”.", followUps: Array(friends))
            }
            guard let cents else {
                let who = named.map { firstName($0.name) }.joined(separator: " and ")
                return Insight(text: "How much should I ask \(who) for? Tap an amount, or say one like “$20 for dinner”.",
                               followUps: amounts(for: named.map(\.name), reason: reason(in: raw)))
            }
            let note = reason(in: raw).map { String($0.prefix(1).uppercased() + $0.dropFirst()) } ?? "Shared cost"
            let lines = named.map { person in
                PennyPlan.Line(name: person.name, colorIndex: person.colorIndex, cents: cents, note: note, to: splits.contact(for: person),
                               personID: person.id, message: MoneyMessage.ask(friend: person.name, cents: cents, reason: reason(in: raw)))
            }
            return Insight(headline: money(cents * lines.count),
                           text: lines.count == 1 ? "Here's a message for \(firstName(lines[0].name)). Open it in Messages and send it when you're ready."
                               : "Here's a message for each of them. Open them in Messages and send when you're ready.",
                           plan: PennyPlan(kind: .request, lines: lines))

        case .cannot?:
            return Insight(text: "I can't move money, so you'd send that one yourself. I can write the messages that get you paid back, though.",
                           followUps: menu)

        case .menu?, nil:
            return Insight(text: "Ask me anything about your spending, or let me write a message to a friend. Nothing is sent until you send it.",
                           followUps: menu)
        }
    }

    /// Every share asked about is out of date.
    private static func splitFirst(_ changed: [ChangedSplit], asking lines: [PennyPlan.Line]) -> String {
        let who = lines.count == 1 ? firstName(lines[0].name) : "everyone"
        guard changed.count == 1 else { return "\(changed.count) bills changed after you split them. Split them again first, so I ask \(who) for the right amount." }
        return "\(changed[0].split.title) is now \(money(changed[0].now)), but you split \(money(changed[0].was)). Split it again first, so I ask \(who) for the right amount."
    }

    /// Penny's box of things to do.
    static let menu: [AskQuestion] = [
        AskQuestion(text: "Remind who owes me", symbol: "bell.fill", intent: .act("remind everyone who hasn't paid"),
                    detail: "A friendly note for each friend", action: "Go", icon: "🔔"),
        AskQuestion(text: "Ask a friend for money", symbol: "text.bubble.fill", intent: .act("request"),
                    detail: "I'll write the message", action: "Go", icon: "💬"),
    ]

    /// Amounts to tap instead of typing.
    static func amounts(for names: [String], reason: String?) -> [AskQuestion] {
        [5, 10, 20, 50].map { dollars in
            AskQuestion(text: "Request \(names.map(firstName).joined(separator: " and ")) $\(dollars)", symbol: "dollarsign.circle.fill",
                        intent: .act("request \(names.joined(separator: " and ")) $\(dollars)\(reason.map { " for \($0)" } ?? "")"), who: nil, detail: nil, action: "$\(dollars)", icon: "💵")
        }
    }

    static func firstName(_ name: String) -> String { name.split(separator: " ").first.map(String.init) ?? name }

    // MARK: - Reading the request

    static func amount(in text: String) -> Int? {
        let patterns = [#"\$\s?(\d{1,6}(?:\.\d{1,2})?)"#, #"(\d{1,6}(?:\.\d{1,2})?)\s?(?:dollars|bucks|usd)\b"#]
        for pattern in patterns {
            if let range = text.range(of: pattern, options: .regularExpression) {
                let number = text[range].filter { $0.isNumber || $0 == "." }
                if let value = Double(number), value > 0 { return Int((value * 100).rounded()) }
            }
        }
        return nil
    }

    /// "… for his half of the Airbnb" → "half of the Airbnb".
    static func reason(in raw: String) -> String? {
        // "Ask Sam for $45 for the Airbnb": the first "for" that isn't followed by the amount.
        var rest = raw[...], found: Substring?
        while let range = rest.range(of: #"\bfor\b"#, options: [.regularExpression, .caseInsensitive]) {
            rest = rest[range.upperBound...]
            let next = rest.trimmingCharacters(in: .whitespaces)
            if next.range(of: #"^(\$\s?\d[\d.,]*|\d[\d.,]*\s?(dollars|bucks|usd)\b|\d[\d.,]*(?=\s+for\b|$))"#, options: [.regularExpression, .caseInsensitive]) == nil {
                found = rest
                break
            }
        }
        guard let found else { return nil }
        var tail = found.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for word in ["his ", "her ", "their ", "my ", "our "] where tail.lowercased().hasPrefix(word) { tail = String(tail.dropFirst(word.count)) }
        tail = tail.replacingOccurrences(of: #"\$\s?\d+(\.\d{1,2})?"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return tail.count >= 2 && !tail.allSatisfy({ $0.isNumber || $0 == "." }) && amount(in: tail.lowercased()) == nil ? String(tail.prefix(80)) : nil
    }

    static func mentions(_ name: String, in text: String) -> Bool {
        let escaped = NSRegularExpression.escapedPattern(for: firstName(name).lowercased())
        return text.range(of: "\\b\(escaped)\\b", options: .regularExpression) != nil
    }

    // MARK: - Who and what

    /// The friends a request names. A full name beats a first name; friends who share the first name used are `unsure`.
    static func named(in text: String, people: [SplitPerson]) -> (sure: [SplitPerson], unsure: [SplitPerson]) {
        let has = { (name: String) in
            text.range(of: "\\b\(NSRegularExpression.escapedPattern(for: name.lowercased()))\\b", options: .regularExpression) != nil
        }
        var full = people.filter { has($0.name) }
        // "Sam Lee" also contains the friend saved as just "Sam".
        full = full.filter { person in !full.contains { $0.name.count > person.name.count && $0.name.lowercased().hasPrefix(person.name.lowercased() + " ") } }
        let taken = Set(full.map { firstName($0.name).lowercased() })
        let loose = Dictionary(grouping: people.filter { mentions($0.name, in: text) && !taken.contains(firstName($0.name).lowercased()) },
                               by: { firstName($0.name).lowercased() })
        let unsure = loose.values.first { $0.count > 1 } ?? []
        let clear = Set(full.map(\.id) + loose.values.filter { $0.count == 1 }.flatMap { $0 }.map(\.id))
        return (people.filter { clear.contains($0.id) }, unsure)
    }

    /// Everyone you've split with, each name once: a friend removed and added again is still one person.
    @MainActor
    static func knownPeople(_ splits: SplitService) -> [SplitPerson] {
        var ids = Set<String>(), names = Set<String>()
        return (splits.friends + splits.splits.flatMap(\.people)).filter {
            !$0.isMe && ids.insert($0.id).inserted && names.insert($0.name.lowercased()).inserted
        }
    }

    /// Every id these friends have had, so an old split still counts for a friend who was added again.
    @MainActor
    private static func ids(of named: [SplitPerson], in splits: SplitService) -> Set<String> {
        let names = Set(named.map { $0.name.lowercased() })
        return Set((splits.friends + splits.splits.flatMap(\.people)).filter { names.contains($0.name.lowercased()) }.map(\.id))
    }

    /// Everyone who still owes, one line each with everything they owe, biggest first.
    @MainActor
    static func unpaid(_ splits: SplitService, only people: Set<String>?, about text: String, skipping: Set<String> = []) -> [PennyPlan.Line] {
        var all = splits.splits.sorted { $0.createdAt > $1.createdAt }
        // "remind them about Trader Joe's" picks that split when its title is mentioned.
        let named = all.filter { split in
            split.title.lowercased().split(separator: " ").contains { $0.count >= 4 && text.contains($0) }
        }
        if !named.isEmpty { all = named }
        all.removeAll { skipping.contains($0.id) }
        return SettleBalance.from(all)
            .filter { $0.owed > 0 && (people?.contains($0.id) ?? true) }
            .map { balance in
                let open = all.filter { $0.shares[balance.id].map { $0.owedCents > 0 } ?? false }
                let titles = open.reduce(into: [String]()) { if !$0.contains($1.title) { $0.append($1.title) } }
                return PennyPlan.Line(name: balance.person.name, colorIndex: balance.person.colorIndex, cents: balance.owed,
                                      note: titles.prefix(2).joined(separator: ", ") + (titles.count > 2 ? " and \(titles.count - 2) more" : ""),
                                      to: splits.contact(for: balance.person), personID: balance.id, splitIDs: open.map(\.id),
                                      message: MoneyMessage.reminder(friend: balance.person.name, owed: balance.owed,
                                                                     splits: open.map { ($0.title, $0.createdAt) }))
            }
    }
}

private extension Insight {
    /// Says which bills a reminder doesn't cover, and why.
    func leavingOut(_ changed: [ChangedSplit]) -> Insight {
        guard !changed.isEmpty else { return self }
        var insight = self
        insight.text += changed.count == 1 ? " I left out \(changed[0].split.title), which changed after you split it."
            : " I left out \(changed.count) bills that changed after you split them."
        return insight
    }
}

// MARK: - The card

/// Penny's messages, one row per friend: open one, read it, send it.
struct PlanCard: View {
    let plan: PennyPlan
    @ObservedObject private var splits = SplitService.shared
    @State private var composing: Composing?
    @ObservedObject private var chat = PennyChat.shared
    private var sent: Set<UUID> { chat.sent.intersection(plan.lines.map(\.id)) }

    private struct Composing: Identifiable {
        let line: PennyPlan.Line
        var id: UUID { line.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: plan.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Theme.coralFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.headline).foregroundStyle(Theme.ink)
                    Text(sent.count == plan.lines.count ? "All sent" : "You send each one yourself").font(.caption).foregroundStyle(Theme.secondary)
                }
                Spacer()
            }
            ForEach(plan.lines) { line in
                Divider()
                row(line)
            }
        }
        .padding(16)
        .cardSurface(22)
        .sensoryFeedback(.success, trigger: sent.count)
        .sheet(item: $composing) { item in
            MessageComposer(draft: MessageDraft(recipients: item.line.to.map { [$0] } ?? [], body: item.line.message)) { done(item.line) }
        }
    }

    private func row(_ line: PennyPlan.Line) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PersonAvatar(name: line.name, colorIndex: line.colorIndex, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(line.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(line.note).font(.caption).foregroundStyle(Theme.secondary).lineLimit(2)
                }
                Spacer(minLength: 6)
                Text(money(line.cents)).font(Theme.number(17)).monospacedDigit().foregroundStyle(Theme.ink)
            }
            if sent.contains(line.id) {
                Label("Sent", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
            } else {
                Text("“\(line.message)”").font(.caption).foregroundStyle(Theme.secondary).lineLimit(3)
                Button { composing = Composing(line: line) } label: {
                    Label("Open in Messages", systemImage: "message.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Open the message to \(line.name)")
                .accessibilityIdentifier("plan-message-\(line.name)")
            }
        }
    }

    private func done(_ line: PennyPlan.Line) {
        withAnimation(.snappy) { _ = chat.sent.insert(line.id) }
        if let person = line.personID { for split in line.splitIDs { splits.markRequested(split: split, person: person) } }
        PennyChat.shared.record(done: "\(plan.kind == .remind ? "Reminder" : "Request") to \(line.name) · \(money(line.cents))")
    }
}

/// Bills whose amount changed after they were split. Each opens ready to split again; then Penny can write the reminder.
struct ChangedSplitsCard: View {
    @ObservedObject var store: WalletStore
    let changed: [ChangedSplit]
    let ask: (AskQuestion) -> Void
    @ObservedObject private var splits = SplitService.shared
    @EnvironmentObject private var router: AppRouter
    @State private var opened: ChangedSplit?

    /// Still out of date: a new split replaces the old one, and the amount may have been put back.
    private var left: [ChangedSplit] { SplitService.changed(splits.splits.filter { split in changed.contains { $0.id == split.id } }, in: store.transactions) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if left.isEmpty {
                Label("The shares are up to date", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(Theme.accent)
                button("Write the reminder", "bell.fill") {
                    ask(AskQuestion(text: "Remind who owes me", symbol: "bell.fill", intent: .act("remind everyone who hasn't paid")))
                }
                .accessibilityIdentifier("changed-remind")
            }
            ForEach(left) { item in
                if item.id != left.first?.id { Divider() }
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.split.title).font(.headline).foregroundStyle(Theme.ink)
                        Text("Split at \(money(item.was)), now \(money(item.now))").font(.subheadline).foregroundStyle(Theme.secondary).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                    button("Split \(money(item.now)) again", "arrow.counterclockwise") { opened = item }
                        .accessibilityIdentifier("changed-split-\(item.split.title)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cardSurface(22)
        .onChange(of: opened != nil) { _, up in router.covered = up }
        .sheet(item: $opened) { SplitSheet(store: store, transactionID: $0.payment.id, opening: $0.split, startsAgain: true) }
        #if DEBUG
        // `-demo-remind again` presses the first button.
        .task {
            guard UserDefaults.standard.string(forKey: "demo-remind") == "again" else { return }
            try? await Task.sleep(for: .seconds(1))
            opened = left.first
            // With `-demo-again-save`, closes the page after it saved, to show the card again.
            guard ProcessInfo.processInfo.arguments.contains("-demo-again-save") else { return }
            try? await Task.sleep(for: .seconds(4))
            opened = nil
        }
        #endif
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}
