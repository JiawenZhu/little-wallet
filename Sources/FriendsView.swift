import SwiftUI

extension SentSplit {
    var totalCents: Int { Int(((Double(total) ?? 0) * 100).rounded()) }
    /// What the person who paid keeps for their own share.
    var myCents: Int { max(0, totalCents - shares.values.reduce(0) { $0 + $1.cents }) }
}

/// One friend's running balance across every split.
struct SettleBalance: Identifiable, Equatable {
    let person: SplitPerson
    var owed = 0
    var paid = 0
    var splits = 0
    var id: String { person.id }

    /// Friends who still owe come first, biggest first; settled friends follow by name.
    static func from(_ splits: [SentSplit]) -> [SettleBalance] {
        var byID: [String: SettleBalance] = [:]
        for split in splits.sorted(by: { $0.createdAt < $1.createdAt }) {
            for person in split.people where !person.isMe {
                guard let share = split.shares[person.id] else { continue }
                var balance = byID[person.id] ?? SettleBalance(person: person)
                balance.paid += share.paidCents
                balance.owed += share.owedCents
                balance.splits += 1
                byID[person.id] = balance
            }
        }
        return byID.values.sorted { a, b in
            a.owed != b.owed ? a.owed > b.owed : a.person.name.localizedCompare(b.person.name) == .orderedAscending
        }
    }
}

/// Friends: who owes you, who has paid, and every bill you split.
struct FriendsView: View {
    @ObservedObject var store: WalletStore
    @ObservedObject private var service = SplitService.shared
    @EnvironmentObject private var router: AppRouter
    @State private var opened: SentSplit?
    /// `opened` goes straight to splitting again.
    @State private var again = false
    @State private var asking: MoneyRequest?
    /// A request with a share that's out of date, until the person says to ask anyway.
    @State private var checking: MoneyRequest?
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private var splits: [SentSplit] { service.splits.sorted { $0.createdAt > $1.createdAt } }
    private var balances: [SettleBalance] { SettleBalance.from(service.splits) }
    private var owed: Int { balances.reduce(0) { $0 + $1.owed } }
    private var paid: Int { balances.reduce(0) { $0 + $1.paid } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if splits.isEmpty {
                        emptyState
                    } else {
                        summary
                        peopleSection
                        splitsSection
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 28)
                .readableWidth()
            }
            .scrollIndicators(.hidden)
            .pageBackground(.friends)
            .navigationTitle("Friends")
            // On iPad the cards sit in a centred column, so the title does too.
            .navigationBarTitleDisplayMode(sizeClass == .regular ? .inline : .large)
        }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.8).delay(0.1)) { grown = true } }
        #if DEBUG
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-open-friendsplit") { opened = splits.first } }
        // `-demo-remind check` presses Remind for the first friend who owes; `again` and `anyway` then answer the question.
        .task {
            guard let answer = UserDefaults.standard.string(forKey: "demo-remind"), router.tab == .friends,
                  let balance = balances.first(where: { $0.owed > 0 }) else { return }
            try? await Task.sleep(for: .seconds(1))
            ask(balance)
            guard answer != "check", let request = checking else { return }
            try? await Task.sleep(for: .seconds(2))
            checking = nil
            if answer == "anyway" { asking = request } else if let split = request.changed(in: store.transactions).first?.split { splitAgain(split) }
        }
        #endif
        .onChange(of: opened != nil || asking != nil) { _, up in router.covered = up }
        .sheet(item: $opened) { split in
            // With its payment still here, a split can be done again from its own page.
            if let tx = SplitService.payment(for: split, in: store.transactions) {
                SplitSheet(store: store, transactionID: tx.id, opening: split, startsAgain: again)
            } else {
                NavigationStack {
                    SentSplitView(split: split)
                        .background(Theme.background.ignoresSafeArea())
                        .navigationTitle(split.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { opened = nil } } }
                }
                .tint(Theme.accent)
            }
        }
        .sheet(item: $asking) { GetPaidSheet(request: $0) }
        .checksShares($checking, payments: store.transactions, again: splitAgain, anyway: { asking = $0 })
    }

    private func ask(_ balance: SettleBalance) {
        let request = request(balance)
        if request.changed(in: store.transactions).isEmpty { asking = request } else { checking = request }
    }

    private func splitAgain(_ split: SentSplit) {
        again = true
        opened = split
    }

    /// Everything this friend owes, across every split.
    private func request(_ balance: SettleBalance) -> MoneyRequest {
        MoneyRequest(person: balance.person, contact: service.contact(for: balance.person), splits: splits)
    }

    private func markAllPaid(_ balance: SettleBalance, via: String) {
        withAnimation(.spring) {
            for split in splits where split.shares[balance.id]?.isPaid == false { service.markPaid(split: split.id, person: balance.id, via: via) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.2.fill").font(.system(size: 32)).foregroundStyle(Theme.accent)
                .frame(width: 80, height: 80).background(Theme.softGreen, in: Circle())
            Text("Shared a bill?").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
            Text("Open any payment and tap Split the bill. Who owes you, and who has paid, shows up here.")
                .font(.subheadline).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(32)
        .cardSurface()
        .padding(.top, 20)
    }

    private var summary: some View {
        let total = owed + paid
        let fraction = total == 0 ? 0 : Double(paid) / Double(total)
        return VStack(alignment: .leading, spacing: 12) {
            Text(owed > 0 ? "Owed to you" : "All settled").font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.8))
            Text(money(owed)).font(Theme.number(44)).monospacedDigit().foregroundStyle(.white)
                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.18)).overlay(alignment: .leading) {
                    Capsule().fill(Color(hex: "#F2B48F")).frame(width: paid > 0 ? max(8, g.size.width * (grown ? fraction : 0)) : 0)
                }
            }
            .frame(height: 8)
            HStack {
                Text("\(money(paid)) paid back")
                Spacer()
                Text("\(splits.count) \(splits.count == 1 ? "split" : "splits")")
            }
            .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.8))
        }
        .padding(20)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settle-summary")
    }

    private var peopleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "People")
            VStack(spacing: 0) {
                ForEach(balances) { balance in
                    if balance.id != balances.first?.id { Divider().padding(.leading, 68) }
                    personRow(balance)
                }
            }
            .cardSurface(22)
        }
    }

    private func personRow(_ balance: SettleBalance) -> some View {
        let big = typeSize.isAccessibilitySize
        let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return HStack(spacing: 12) {
            PersonAvatar(name: balance.person.name, colorIndex: balance.person.colorIndex, size: 42)
            line {
            VStack(alignment: .leading, spacing: 2) {
                Text(balance.person.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(big ? 2 : 1)
                Text(balance.owed > 0 ? "Owes you \(money(balance.owed))" : "Settled · \(money(balance.paid)) paid")
                    .font(.subheadline).foregroundStyle(balance.owed > 0 ? Theme.coral : Theme.secondary).monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if balance.owed > 0 {
                HStack(spacing: 8) {
                Button { ask(balance) } label: {
                    Text(request(balance).asked ? "Remind" : "Ask").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                        .padding(.horizontal, 14).frame(height: 36).background(Theme.softGreen, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Ask \(balance.person.name) for \(money(balance.owed))")
                .accessibilityIdentifier("settle-remind-\(balance.person.name)")
                Menu {
                    Button("Paid with Apple Cash", systemImage: "apple.logo") { markAllPaid(balance, via: "Apple Cash") }
                    Button("Paid in cash", systemImage: "banknote") { markAllPaid(balance, via: "Cash") }
                    Button("Mark all paid", systemImage: "checkmark.circle") { markAllPaid(balance, via: "marked by you") }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Theme.secondary).frame(width: 36, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Mark \(balance.person.name) paid")
                }
            } else {
                Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Theme.accent).accessibilityHidden(true)
            }
            }
        }
        .padding(.leading, 14).padding(.trailing, balance.owed > 0 ? 6 : 14).padding(.vertical, 11)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settle-person-\(balance.person.name)")
    }

    private var splitsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Bills you split")
            ForEach(Array(splits.enumerated()), id: \.element.id) { index, split in
                Button { again = false; opened = split } label: { splitCard(split) }
                    .buttonStyle(PressableStyle())
                    .offset(y: grown ? 0 : 24).opacity(grown ? 1 : 0)
                    .animation(.spring(response: 0.55, dampingFraction: 0.8).delay(0.05 * Double(min(index, 6))), value: grown)
                    .accessibilityIdentifier("settle-split-\(index)")
            }
        }
    }

    private func splitCard(_ split: SentSplit) -> some View {
        let friends = split.people.filter { !$0.isMe && split.shares[$0.id] != nil }
        let changed = SplitService.changedPayment(for: split, in: store.transactions)
        return HStack(spacing: 12) {
            Text(split.emojis.flatMap { $0.isEmpty ? nil : String($0.prefix(1)) } ?? "🧾").font(.system(size: 22))
                .frame(width: 46, height: 46).background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(split.title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text("\(split.createdAt.formatted(.dateTime.month(.abbreviated).day())) · \(split.isSettled ? "everyone paid" : "\(split.paidCount) of \(split.shares.count) paid")")
                    .font(.subheadline).foregroundStyle(split.isSettled ? Theme.accent : Theme.secondary)
                if let changed {
                    Label("Now \(money(changed.cents))", systemImage: "exclamationmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.coral)
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 6) {
                Text(money(split.totalCents)).font(Theme.number(17)).monospacedDigit().foregroundStyle(Theme.ink)
                HStack(spacing: -7) {
                    ForEach(friends.prefix(4)) { PersonAvatar(name: $0.name, colorIndex: $0.colorIndex, size: 22) }
                }
            }
        }
        .padding(14)
        .cardSurface(20)
        .accessibilityElement(children: .combine)
    }
}

/// Someone's initial on their own colour.
struct PersonAvatar: View {
    let name: String
    let colorIndex: Int
    let size: CGFloat

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .bold, design: .rounded)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(SplitPerson.fill(SplitPerson.colors(for: colorIndex)), in: Circle())
            .overlay(Circle().strokeBorder(Theme.card, lineWidth: size < 30 ? 1.5 : 0))
            .accessibilityHidden(true)
    }
}

/// Where one friend's share stands.
struct StatusChip: View {
    let share: SplitShare
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let (label, icon, color): (String, String, Color) = switch share.status {
        case "paid": (share.paidVia.flatMap { $0 == "marked by you" ? nil : "Paid · \($0)" } ?? "Paid", "checkmark.circle.fill", Theme.accent)
        case _ where share.paidCents > 0: ("\(money(share.paidCents)) of $\(share.total) paid", "circle.lefthalf.filled", Theme.coral)
        case "requested", "opened": ("Asked", "paperplane.fill", Theme.secondary)
        default: ("Not asked yet", "clock", Theme.coral)
        }
        Label(label, systemImage: icon).font(.caption.weight(.semibold)).foregroundStyle(color)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
    }
}
