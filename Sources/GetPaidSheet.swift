import SwiftUI

/// Money a friend owes, ready to ask for: one split, or everything they owe across several.
struct MoneyRequest: Identifiable {
    var id: String { person.id }
    let person: SplitPerson
    /// Their phone or email. Without one, Messages opens and the person picks the chat.
    var contact: String?
    let cents: Int
    /// The splits this covers, marked as asked once it's sent.
    let splits: [SentSplit]
    /// Already asked for all of it, so a reminder comes first.
    var asked: Bool { !splits.isEmpty && splits.allSatisfy { ["requested", "opened"].contains($0.shares[person.id]?.status) } }

    init(person: SplitPerson, contact: String?, splits: [SentSplit]) {
        self.person = person
        self.contact = contact
        self.splits = splits.filter { ($0.shares[person.id]?.owedCents ?? 0) > 0 }
        cents = self.splits.reduce(0) { $0 + ($1.shares[person.id]?.owedCents ?? 0) }
    }

    /// "9.22": what goes after the dollar sign.
    var amount: String { String(format: "%d.%02d", cents / 100, cents % 100) }

    /// "Trader Joe's and Dinner"
    var what: String {
        let titles = splits.reduce(into: [String]()) { if !$0.contains($1.title) { $0.append($1.title) } }
        return ListFormatter.localizedString(byJoining: Array(titles.prefix(2)) + (titles.count > 2 ? ["\(titles.count - 2) more"] : []))
    }

    /// Opens the chat with this friend.
    var chat: URL {
        let to = (contact ?? "").addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "+@.-_"))) ?? ""
        return URL(string: "sms:" + to) ?? URL(string: "sms:")!
    }

    func words(_ way: Way, from me: String?) -> String {
        if way == .reminder { return MoneyMessage.reminder(friend: person.name, owed: cents, splits: splits.map { ($0.title, $0.createdAt) }) }
        if splits.count == 1 { return MoneyMessage.share(friend: person.name, from: me, title: splits[0].title, emojis: splits[0].emojis, amount: amount) }
        return MoneyMessage.ask(friend: person.name, cents: cents, reason: what)
    }

    enum Way: String, CaseIterable {
        case cash, message, reminder

        var title: String { self == .cash ? "Apple Cash" : rawValue.capitalized }
        var icon: String { self == .cash ? "dollarsign.circle.fill" : self == .message ? "message.fill" : "bell.fill" }

        /// Apple Cash works in the United States only.
        static func offered(in locale: Locale = .current) -> [Way] { locale.region?.identifier == "US" ? allCases : [.message, .reminder] }
    }

    /// The splits in this request whose payment changed since, so the amount asked for is out of date.
    @MainActor
    func changed(in payments: [Payment]) -> [ChangedSplit] { SplitService.changed(splits, in: payments) }

    func firstWay(of ways: [Way]) -> Way { asked ? .reminder : ways.first ?? .message }
}

/// Asking a friend for money, three ways: an Apple Cash request, a message with the split, or a friendly reminder.
/// With the shortcut set up, Apple Cash opens with everything filled in (`CashShortcut`); without it, the chat opens
/// and the steps say what to tap. Nothing is sent from here: the person sends it in Messages.
struct GetPaidSheet: View {
    let request: MoneyRequest
    @ObservedObject private var service = SplitService.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("split-my-name") private var myName = ""
    @State private var way: MoneyRequest.Way
    @State private var opened = false
    @State private var failed = false
    @AppStorage(CashShortcut.readyKey) private var ready = false
    @ObservedObject private var relay = CashRelay.shared
    @State private var settingUp = false
    /// A phone or email typed here, when the friend had none.
    @State private var typed = ""
    @State private var badContact = false
    @State private var editingContact = false
    /// The one-tap request this page started, so another one's answer isn't taken for it.
    @State private var started: UUID?
    @State private var composing: MessageDraft?
    @State private var picture: UIImage?
    private let ways = MoneyRequest.Way.offered()

    init(request: MoneyRequest) {
        self.request = request
        _way = State(initialValue: request.firstWay(of: MoneyRequest.Way.offered()))
    }

    private var first: String { MoneyMessage.firstName(request.person.name) }
    /// As saved now; it may have just been typed.
    private var contact: String? { sentTo ?? service.contact(for: request.person) }
    /// Typed for a friend who is no longer saved, so it's only for this page.
    @State private var sentTo: String?
    private var needsContact: Bool { contact == nil || editingContact }
    private var chat: URL {
        var current = request
        current.contact = contact
        return current.chat
    }
    /// Apple Cash doesn't take less than a dollar.
    private var tooSmall: Bool { way == .cash && request.cents < 100 }
    private var oneTap: Bool { way == .cash && ready }
    private var words: String { request.words(way, from: myName) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero
                    if opened {
                        VStack(spacing: 6) {
                            Text("Did you ask \(first) for \(money(request.cents))?")
                                .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
                            Text("When \(first) pays, tap Paid on the split.")
                                .font(.subheadline).foregroundStyle(Theme.secondary)
                        }
                        .multilineTextAlignment(.center).padding(.top, 8)
                    } else {
                        picker
                        if oneTap { filledIn } else if way == .cash { setupCard; steps } else { preview }
                    }
                }
                .padding(16)
                .readableWidth()
            }
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { actions }
            .navigationTitle("Ask \(first)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .tint(Theme.accent)
        .sensoryFeedback(.selection, trigger: way)
        .sheet(isPresented: $settingUp) { CashSetupSheet() }
        .onChange(of: way) { failed = false }
        .onChange(of: relay.last) { _, event in
            guard let event, event.id == started else { return }
            let outcome = event.outcome
            // Finished or not, only the person knows whether the request was sent; a failure goes back to try again.
            withAnimation(.snappy) { failed = outcome == .failed; opened = outcome == .done }
        }
        .sheet(item: $composing) { draft in MessageComposer(draft: draft) { asked() } }
        .onAppear { picture = card() }
        #if DEBUG
        // `-demo-ask message` picks a way; `-demo-ask-open` presses its button.
        .task {
            if let wanted = UserDefaults.standard.string(forKey: "demo-ask").flatMap(MoneyRequest.Way.init) { way = wanted }
            if ProcessInfo.processInfo.arguments.contains("-demo-cash-setup") { settingUp = true }
            guard ProcessInfo.processInfo.arguments.contains("-demo-ask-open") else { return }
            try? await Task.sleep(for: .seconds(1))
            open()
        }
        #endif
    }

    private var hero: some View {
        VStack(spacing: 8) {
            PersonAvatar(name: request.person.name, colorIndex: request.person.colorIndex, size: 56)
                .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2))
            Text(money(request.cents)).font(Theme.number(48)).monospacedDigit().foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("\(request.person.name) · \(request.what)")
                .font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 22).padding(.horizontal, 16)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var picker: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return row {
            ForEach(ways, id: \.self) { option in
                let on = way == option
                Button { withAnimation(.snappy) { way = option } } label: {
                    (big ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 5))) {
                        Image(systemName: option.icon).font(.system(size: 18, weight: .semibold)).accessibilityHidden(true)
                        Text(option.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? .white : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(on ? AnyShapeStyle(Theme.fill) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("ask-way-\(option.rawValue)")
            }
        }
        .padding(4)
        .cardSurface(20)
    }

    /// Apple's request opens ready to send.
    private var filledIn: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Apple Cash opens with \(money(request.cents)) and \(first) filled in. You check it and send it.", systemImage: "checkmark.seal.fill")
                .font(.body).foregroundStyle(Theme.ink)
            Label("\(first) pays in Messages, with no app to download. You both need Apple Cash.", systemImage: "person.crop.circle.badge.checkmark")
                .font(.body).foregroundStyle(Theme.ink)
            Divider()
            if let contact, !needsContact {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Goes to").font(.footnote).foregroundStyle(Theme.secondary)
                        Text(Contact.label(contact)).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    Button { typed = Contact.label(contact); editingContact = true } label: { Text("Change").quietButton() }
                        .buttonStyle(PressableStyle()).accessibilityLabel("Change where it goes")
                }
            } else {
                Text("Where should it go?").font(.headline).foregroundStyle(Theme.ink)
                TextField("\(first)'s phone or email", text: $typed)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(.horizontal, 14).frame(minHeight: 48)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityIdentifier("ask-contact")
                if badContact {
                    Text("That doesn't look like a phone number or email.").font(.footnote).foregroundStyle(Theme.coral)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Button { settingUp = true } label: { Text("Shortcut help").quietButton() }
                Button { ready = false; failed = false } label: { Text("I don't have the shortcut").quietButton() }
            }
            .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18).cardSurface(22)
    }

    private var setupCard: some View {
        Button { settingUp = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "bolt.fill").font(.title3).foregroundStyle(.white).frame(width: 44, height: 44)
                    .background(Theme.coralFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Make it one tap").font(.headline).foregroundStyle(Theme.ink)
                    Text("Set up once, and Apple Cash opens filled in.").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(Theme.secondary).accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading).padding(14).contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle()).cardSurface(20)
        .accessibilityIdentifier("ask-one-tap-setup")
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 16) {
            step(1, contact == nil ? "In Messages, pick your chat with \(first)." : "Your chat with \(first) opens in Messages.")
            step(2, "Tap + and choose Apple Cash.")
            step(3, "Enter \(money(request.cents)), tap Request, then send it.")
            Divider()
            Text("You and \(first) both need Apple Cash.")
                .font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18).cardSurface(22)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)").font(.subheadline.weight(.bold)).foregroundStyle(Theme.accent).monospacedDigit()
                .frame(minWidth: 28, minHeight: 28).background(Theme.softGreen, in: Circle())
            Text(text).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// What the friend will see, before anything is opened.
    private var preview: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if way == .message, let picture {
                Image(uiImage: picture).resizable().scaledToFit().frame(width: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityLabel("A picture of the split")
            }
            Text(words).font(.body).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 15).padding(.vertical, 11)
                .background(Theme.fill, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6,
                                                                  topTrailingRadius: 20, style: .continuous))
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 36)
            Text("You can change it before sending.").font(.footnote).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            if opened {
                Button("Yes, I asked", action: asked).buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("ask-done")
                Button { withAnimation(.snappy) { opened = false } } label: { Text("Not yet").quietButton().frame(maxWidth: .infinity) }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("ask-not-yet")
            } else {
                if tooSmall {
                    Text("Apple Cash starts at $1. Send a message instead.").font(.footnote).foregroundStyle(Theme.coral)
                }
                if failed {
                    Text(oneTap ? "The shortcut didn't finish. Check its name, its two blanks, and that Apple Cash is set up in Wallet." : "Messages didn't open. Open it yourself and follow the steps.")
                        .font(.footnote).foregroundStyle(Theme.coral).multilineTextAlignment(.center)
                }
                Button(action: open) {
                    Label(oneTap ? "Request \(money(request.cents))" : "Open Messages", systemImage: oneTap ? "dollarsign.circle.fill" : "message.fill")
                }
                    .buttonStyle(PrimaryButtonStyle()).disabled(tooSmall).accessibilityIdentifier("ask-open")
            }
        }
        .readableWidth()
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }

    private func card() -> UIImage? {
        guard request.splits.count == 1 else { return nil }
        let split = request.splits[0]
        return SplitRequestCard(title: split.title, emojis: split.emojis, date: split.createdAt, amount: request.amount,
                                friend: request.person.name, from: myName).png().flatMap(UIImage.init(data:))
    }

    private func open() {
        failed = false
        guard way == .cash else {
            composing = MessageDraft(recipients: contact.map { [$0] } ?? [], body: words, image: way == .message ? picture?.pngData() : nil)
            return
        }
        if ready { requestInOneTap(); return }
        UIApplication.shared.open(chat) { worked in
            // The question is waiting here when they come back from Messages: the app can't see whether they asked.
            withAnimation(.snappy) { failed = !worked; opened = worked }
        }
    }

    private func requestInOneTap() {
        if needsContact {
            let clean = Contact.clean(typed)
            badContact = clean == nil
            guard let clean else { return }
            // Saved for next time, unless the friend has been forgotten since.
            if !service.setContact(clean, for: request.person.id) { sentTo = clean }
            editingContact = false
        }
        guard let pending = PendingCash(name: request.person.name, contact: contact, cents: request.cents) else { return }
        pending.save()
        started = pending.id
        UIApplication.shared.open(CashShortcut.run(pending.id)) { worked in
            if !worked { PendingCash.clear(pending.id) }
            withAnimation(.snappy) { failed = !worked; opened = worked }
        }
    }

    private func asked() {
        for split in request.splits { service.markRequested(split: split.id, person: request.person.id) }
        dismiss()
    }
}

extension View {
    /// Before asking for a share that's out of date: split again first, or ask for the old share anyway.
    func checksShares(_ request: Binding<MoneyRequest?>, payments: [Payment], again: @escaping (SentSplit) -> Void,
                      anyway: @escaping (MoneyRequest) -> Void) -> some View {
        let changed = request.wrappedValue?.changed(in: payments) ?? []
        let title = changed.count == 1 ? "\(changed[0].split.title) is now \(money(changed[0].now))" : "\(changed.count) bills changed"
        return alert(title, isPresented: Binding(get: { request.wrappedValue != nil }, set: { if !$0 { request.wrappedValue = nil } }),
                     presenting: request.wrappedValue) { asked in
            ForEach(changed) { item in
                Button(changed.count == 1 ? "Split it again" : "Split \(item.split.title) again") { again(item.split) }
            }
            Button("Ask for \(money(asked.cents)) anyway") { anyway(asked) }
            Button("Cancel", role: .cancel) {}
        } message: { asked in
            let first = MoneyMessage.firstName(asked.person.name)
            Text(changed.count == 1 ? "You split \(money(changed[0].was)), so \(first)'s share is out of date."
                 : "They changed after you split them, so \(first)'s shares are out of date.")
        }
    }
}
