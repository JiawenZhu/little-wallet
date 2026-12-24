import SwiftUI

/// The month at a glance: what you spent and how fast, on what, what's coming up, and the latest payments.
struct HomeView: View {
    @ObservedObject var store: WalletStore
    @EnvironmentObject private var router: AppRouter
    @ObservedObject private var splits = SplitService.shared
    @ObservedObject private var categories = CategoryLibrary.shared
    @Binding var month: Date
    @State private var pickingMonth = false
    @State private var allCategories = false
    @State private var openCategory: SpendCategory?
    @State private var opened: Payment?
    @State private var editing: Payment?
    @State private var grown = false
    @State private var tapAlertsOff = false
    /// The day Home last drew, to notice a new day or month after the app has been asleep.
    @State private var today = Calendar.current.startOfDay(for: .now)
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var calendar: Calendar { .current }

    var body: some View {
        // Friends' paybacks come off first, so every total is what you really spent.
        let payments = splits.netted(store.transactions)
        let shown = payments.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    MonthHero(pace: MonthPace(payments: payments, month: month), month: month,
                              pickMonth: { pickingMonth = true }, shift: shiftMonth, payments: shown)
                    notices(payments)
                }
                if !shown.isEmpty { breakdown(shown) }
                if isThisMonth, !upcoming.isEmpty { upcomingSection }
                recentSection(shown)
                askCard(payments)
            }
            .padding(.horizontal, 18).padding(.top, 6)
            // Room at the end to see the scenery.
            .padding(.bottom, Theme.style.isScenic ? 170 : 28)
            .readableWidth()
        }
        .scrollIndicators(.hidden)
        .pageBackground(.home)
        .sheet(isPresented: $pickingMonth) {
            MonthPicker(payments: payments, month: Binding(get: { month }, set: { show($0) }))
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $openCategory) { CategoryMonthSheet(store: store, category: $0, month: month) }
        .sheet(item: $opened) { PaymentDetailSheet(store: store, transactionID: $0.id) }
        .sheet(item: $editing) { AddPaymentSheet(store: store, editing: $0) }
        .onChange(of: pickingMonth || openCategory != nil || opened != nil || editing != nil) { _, up in router.covered = up }
        .task(id: phase) {
            guard phase == .active else { return }
            newDay()
            tapAlertsOff = !(await TapNotifier.isAllowed)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in newDay() }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.85).delay(0.1)) { grown = true }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-open-month") { pickingMonth = true }
            if ProcessInfo.processInfo.arguments.contains("-open-groceries") { openCategory = .groceries }
            #endif
        }
    }

    private var isThisMonth: Bool { calendar.isDate(month, equalTo: .now, toGranularity: .month) }

    /// Moves on to the new month, unless you were looking at an older one.
    private func newDay() {
        let now = calendar.startOfDay(for: .now)
        guard now != today else { return }
        if calendar.isDate(month, equalTo: today, toGranularity: .month) { month = calendar.dateInterval(of: .month, for: now)!.start }
        today = now
    }

    private func show(_ new: Date) {
        withAnimation(reduceMotion ? nil : .snappy) { month = new; allCategories = false }
    }

    private func shiftMonth(_ by: Int) {
        guard let next = calendar.date(byAdding: .month, value: by, to: month), next <= .now else { return }
        show(next)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Image("WalletMark").resizable().scaledToFit().frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous)).accessibilityHidden(true)
            Text("Little Wallet").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            Spacer()
            iconButton("square.and.arrow.up", "Reports") { router.sheet = .report(month) }
                .accessibilityIdentifier("open-reports")
            iconButton("gearshape", "Settings") { router.sheet = .settings }
                .accessibilityIdentifier("open-settings")
        }
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44).background(Theme.card, in: Circle())
                .overlay(Circle().strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.75))
        }
        .buttonStyle(PressableStyle()).accessibilityLabel(label)
    }

    // MARK: - Notices

    /// Only what needs you: taps that came without an amount, money friends owe, and the Apple Pay setup.
    @ViewBuilder
    private func notices(_ payments: [Payment]) -> some View {
        let blank = payments.filter { $0.cents == 0 }
        let owed = SettleBalance.from(splits.splits).filter { $0.owed > 0 }
        // The tap you just made, with what it cost.
        if let tap = payments.first(where: { $0.source == .tap && $0.cents != 0 && abs($0.date.timeIntervalSinceNow) < 600 }) {
            notice(tap.isRefund ? "\(tap.unsignedAmount) back from \(tap.merchant)" : "You spent \(tap.formattedAmount) at \(tap.merchant)", tap.card.isEmpty ? "Apple Pay · just now" : "\(tap.card) · just now",
                   "checkmark", warm: false) { opened = tap }
                .accessibilityIdentifier("latest-tap")
        }
        if let first = blank.first {
            notice(blank.count == 1 ? "Add the amount for \(first.merchant)" : "\(blank.count) payments need an amount",
                   "Apple Pay didn't share it", "pencil", warm: true) { editing = first }
        }
        if !owed.isEmpty {
            let total = money(owed.reduce(0) { $0 + $1.owed })
            notice(owed.count == 1 ? "\(owed[0].person.name) owes you \(total)" : "\(owed.count) friends owe you \(total)",
                   "See who and send a reminder", "person.2.fill", warm: false) { router.tab = .friends }
        }
        if store.lastTapAt != nil, tapAlertsOff {
            notice("See what you spent after every tap", "Turn on notifications", "bell.fill", warm: true) {
                Task {
                    if await TapNotifier.requestPermission() { tapAlertsOff = false }
                    else if let url = URL(string: UIApplication.openNotificationSettingsURLString) { await UIApplication.shared.open(url) }
                }
            }
            .accessibilityIdentifier("tap-alerts")
        }
        if store.lastTapAt == nil {
            notice("Track every Apple Pay tap", "A two-minute setup, once", "wave.3.right", warm: true) { router.sheet = .setup }
                .accessibilityIdentifier("setup-banner")
        }
    }

    private func notice(_ title: String, _ detail: String, _ symbol: String, warm: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(warm ? Theme.coral : Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(warm ? Theme.softCoral : Theme.softGreen, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    Text(detail).font(.footnote).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.secondary)
            }
            .padding(12)
            .cardSurface(Theme.Radius.medium)
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: - Where it went

    private func breakdown(_ shown: [Payment]) -> some View {
        let spent = shown.spentByCategory
        let total = max(shown.grossSpent, 0.01)
        // Every category with spending, even one that's hidden now, so the rows add up to the total. More refunds than
        // spending leave one below zero, which has no share.
        let rows = spent.filter { Int(($0.value * 100).rounded()) != 0 }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }
        let top = max(rows.first?.value ?? 1, 0.01)
        let visible = allCategories ? rows : Array(rows.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Where it went", action: "Edit") { router.sheet = .categories }
                .accessibilityIdentifier("edit-categories")
            VStack(spacing: 0) {
                ForEach(visible, id: \.key) { category, value in
                    Button { openCategory = category } label: { categoryRow(category, value: value, share: value / total, bar: value / top) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(category.title), \(dollars(value)), " + (value < 0 ? "refunded" : "\(Int((value / total * 100).rounded())) percent"))
                        .accessibilityHint("Shows its payments").accessibilityAddTraits(.isButton)
                }
                if rows.count > 5 {
                    Button { withAnimation(reduceMotion ? nil : .snappy) { allCategories.toggle() } } label: {
                        Text(allCategories ? "Show less" : "Show \(rows.count - 5) more").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
            .cardSurface()
        }
    }

    private func categoryRow(_ category: SpendCategory, value: Double, share: Double, bar: Double) -> some View {
        HStack(spacing: 12) {
            CategoryIcon(category: category, size: 40)
            VStack(alignment: .leading, spacing: 7) {
                let big = typeSize.isAccessibilitySize
                let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                line {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(category.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(big ? 2 : 1)
                        Text(value < 0 ? "refunded" : "\(Int((share * 100).rounded()))%").font(.caption).foregroundStyle(Theme.secondary).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(dollars(value)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                }
                GeometryReader { geo in
                    Capsule().fill(Theme.line.opacity(0.55)).overlay(alignment: .leading) {
                        Capsule().fill(category.barColor).frame(width: value < 0 ? 0 : max(6, geo.size.width * (grown ? bar : 0)))
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    // MARK: - Coming up

    /// Bills due in the next 30 days, soonest first.
    private var upcoming: [Recurring] {
        store.recurring.filter { !$0.paused && $0.next < .now.addingTimeInterval(30 * 86_400) }.sorted { $0.next < $1.next }
    }

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Coming up", action: "All bills") { router.sheet = .repeating }
            VStack(spacing: 0) {
                ForEach(upcoming.prefix(3)) { bill in
                    if bill.id != upcoming.first?.id { Divider().padding(.leading, 70) }
                    Button { router.sheet = .repeating } label: { BillRow(bill: bill) }.buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
            .cardSurface()
        }
    }

    // MARK: - Latest payments

    private func recentSection(_ shown: [Payment]) -> some View {
        let latest = Array(shown.sorted { $0.date > $1.date }.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: isThisMonth ? "Latest" : "Payments", action: shown.isEmpty ? nil : "See all") { router.seePayments(in: month) }
            if latest.isEmpty {
                EmptyPayments(title: "No payments \(isThisMonth ? "yet this month" : "in \(month.formatted(.dateTime.month(.wide)))")") { router.adding = true }
            } else {
                VStack(spacing: 0) {
                    ForEach(latest) { tx in
                        if tx.id != latest.first?.id { Divider().padding(.leading, 70) }
                        // A tap with no amount goes straight to filling it in.
                        Button { if tx.cents == 0 { editing = tx } else { opened = tx } } label: {
                            PaymentRow(tx: tx, split: splits.mark(for: tx.splitIDs), showsDay: true)
                                .padding(.horizontal, 14).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
                .cardSurface()
            }
        }
    }

    // MARK: - Penny

    private func askCard(_ payments: [Payment]) -> some View {
        let analyst = Analyst(payments: payments, balances: SettleBalance.from(splits.splits))
        let first = Suggester.questions(analyst, memory: AskMemory.shared.interest, recent: AskMemory.shared.recent, limit: 1).first
        return Button { router.tab = .penny } label: {
            HStack(spacing: 14) {
                PennyAvatar(size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ask Penny").font(.headline).foregroundStyle(Theme.ink)
                    Text(first?.text ?? "Questions about your spending").font(.subheadline).foregroundStyle(Theme.secondary)
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.secondary)
            }
            .padding(14)
            .cardSurface()
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("ask-open")
    }
}

/// Nothing here yet, and the way to change that.
struct EmptyPayments: View {
    let title: String
    let add: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image("CatOther").resizable().scaledToFit().frame(width: 68, height: 68).accessibilityHidden(true)
            Text(title).font(.headline).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            Text("Pay with Apple Pay, or add one yourself.").font(.subheadline).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
            Button(action: add) {
                Label("Add a payment", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 18).frame(height: 44).background(Theme.fill, in: Capsule())
            }
            .buttonStyle(PressableStyle()).padding(.top, 4)
        }
        .frame(maxWidth: .infinity).padding(24)
        .cardSurface()
    }
}

/// "Today", "Yesterday", or the date.
func dayName(_ day: Date, calendar: Calendar = .current) -> String {
    if calendar.isDateInToday(day) { return "Today" }
    if calendar.isDateInYesterday(day) { return "Yesterday" }
    if calendar.isDate(day, equalTo: .now, toGranularity: .year) { return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) }
    return day.formatted(.dateTime.month(.abbreviated).day().year())
}

/// One payment in the list.
struct PaymentRow: View {
    let tx: Payment
    var split: SplitMark?
    /// Says which day, in lists that aren't grouped by day.
    var showsDay = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the amount goes under the name, so both stay readable.
        let big = typeSize.isAccessibilitySize
        let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            CategoryIcon(category: tx.category, size: 44)
                .overlay(alignment: .bottomTrailing) {
                    // A receipt photo is kept with this payment.
                    if ReceiptVault.has(tx.id) {
                        ReceiptThumb(id: tx.id, width: 18).rotationEffect(.degrees(8)).offset(x: 6, y: 4)
                    }
                }
            line {
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.merchant).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(big ? 2 : 1)
                Text(detail).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(big ? 2 : 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: big ? .leading : .trailing, spacing: 4) {
                if tx.cents == 0 {
                    Text("Add amount").font(.subheadline.weight(.bold)).foregroundStyle(Theme.coral)
                } else if let back = tx.paidBack, back > 0 {
                    // Friends paid some back: your share, with the full price crossed out under it.
                    Text(dollars(tx.spent)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                    Text(tx.formattedAmount).font(.caption.weight(.semibold)).monospacedDigit()
                        .strikethrough().foregroundStyle(Theme.secondary)
                } else {
                    Text(tx.formattedAmount).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(tx.isRefund ? Theme.accent : Theme.ink)
                }
                if let split {
                    Label(split == .settled ? "Settled" : "Split", systemImage: split == .settled ? "checkmark" : "person.2.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.softGreen, in: Capsule())
                }
            }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if let back = tx.paidBack, back > 0 { return "\(dollars(back)) paid back · your share" }
        var parts = [showsDay ? Self.short(tx.date) : tx.category.title]
        if tx.isRefund { parts = showsDay ? ["Refund", Self.short(tx.date)] : ["Refund"] }
        if !tx.card.isEmpty { parts.append(tx.card) } else if tx.source != .manual { parts.append(tx.source.label) }
        if tx.items.count > 1 { parts.append("\(tx.items.count) items") }
        return parts.joined(separator: " · ")
    }

    private static func short(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

/// A payment card from the Codex set, with its name and what it spent.
struct CardFace: View {
    let name: String
    var detail: String = ""
    let style: Int

    private static let faces = ["CardLeaf", "CardPinstripe", "CardWave", "CardStitch"]
    private var light: Bool { style % Self.faces.count == 1 }

    var body: some View {
        let method = PayMethods.info(for: name)
        if method.isCard { card } else { tile(method) }
    }

    /// Cash, apps, the bank and pay-later get a flat tile with their mark instead of a plastic card.
    private func tile(_ method: PayMethod) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: method.hex).opacity(0.85), Color(hex: method.hex)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .aspectRatio(1.586, contentMode: .fit)
            .overlay(alignment: .topTrailing) {
                Image(systemName: method.symbol).font(.system(size: 54, weight: .bold)).foregroundStyle(.white.opacity(0.16))
                    .offset(x: 10, y: -6).clipped()
            }
            .overlay(alignment: .topLeading) {
                Image(systemName: method.symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .padding(12)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.subheadline.weight(.bold)).lineLimit(1)
                    if !detail.isEmpty { Text(detail).font(.caption.weight(.semibold)).monospacedDigit().opacity(0.85) }
                }
                .foregroundStyle(.white)
                .padding(12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
            .accessibilityElement(children: .combine)
    }

    private var card: some View {
        Image(Self.faces[style % Self.faces.count]).resizable().scaledToFit()
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.subheadline.weight(.bold)).lineLimit(1)
                    if !detail.isEmpty { Text(detail).font(.caption.weight(.semibold)).monospacedDigit().opacity(0.85) }
                }
                // The pinstripe card is cream in dark mode too.
                .foregroundStyle(light ? Color(hex: "#1D2821") : .white)
                .padding(12)
            }
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
            .accessibilityElement(children: .combine)
    }
}

/// "$1,284.60"
func dollars(_ amount: Double) -> String {
    amount.formatted(.currency(code: "USD").locale(.dollars))
}

/// "$1,285"
func wholeDollars(_ amount: Double) -> String {
    amount.formatted(.currency(code: "USD").precision(.fractionLength(0)).locale(.dollars))
}

/// "$1.2k" for the chart's small labels.
func shortDollars(_ amount: Double) -> String {
    amount < 0 ? "-" + shortDollars(-amount) : amount >= 1000 ? String(format: "$%.1fk", amount / 1000) : String(format: "$%.0f", amount)
}
