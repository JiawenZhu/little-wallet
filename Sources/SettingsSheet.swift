import SwiftUI

/// Everything you set once: Apple Pay tracking, bills, categories, how the app looks, and your name.
struct SettingsSheet: View {
    @ObservedObject var store: WalletStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @AppStorage(AppStyle.key) private var style = AppStyle.classic
    @AppStorage("split-my-name") private var myName = ""

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "1.0") (\(info?["CFBundleVersion"] as? String ?? "1"))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    StylePicker(style: $style).listRowInsets(EdgeInsets(top: 14, leading: 12, bottom: 14, trailing: 12))
                    if style == .market {
                        row("Appearance", "circle.lefthalf.filled", detail: "Always night")
                    } else {
                        Picker(selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                        } label: { row("Appearance", "circle.lefthalf.filled") }
                        .tint(Theme.accent).id(style)
                        .accessibilityIdentifier("appearance")
                    }
                } header: { Text("Theme") } footer: { Text(style.detail + ".") }
                .listRowBackground(Theme.card)
                Section("Payments") {
                    NavigationLink { TapSetupSheet(store: store, pushed: true) } label: {
                        row("Apple Pay taps", "wave.3.right",
                            detail: store.lastTapAt.map { "\($0.formatted(.relative(presentation: .named)))" } ?? "Not set up")
                    }
                    NavigationLink { RepeatingSheet(store: store, pushed: true) } label: {
                        row("Bills that repeat", "arrow.triangle.2.circlepath", detail: store.recurring.isEmpty ? "None yet" : "\(store.recurring.count)")
                    }
                    NavigationLink { CategoriesSheet(store: store, pushed: true) } label: { row("Categories", "square.grid.2x2") }
                }
                .listRowBackground(Theme.card)
                Section {
                    HStack {
                        row("Your name", "person")
                        TextField("Optional", text: $myName).multilineTextAlignment(.trailing).textContentType(.givenName).submitLabel(.done)
                            .accessibilityLabel("Your name")
                    }
                } header: { Text("Friends") } footer: { Text("Signed at the end of the messages you send friends about a split.") }
                .listRowBackground(Theme.card)
                Section {
                    LabeledContent("Version", value: version)
                } header: { Text("About") } footer: {
                    Text("Your payments, receipts and splits stay on this iPhone or iPad. Little Wallet has no account and no server.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .undoBar()
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Theme.accent)
        // An open sheet doesn't let go of dark for "automatic", so it's told what the iPhone uses.
        .preferredColorScheme(style.scheme(appearance) ?? (UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light))
    }

    private func row(_ title: String, _ symbol: String, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.accent)
                .frame(width: 30, height: 30).background(Theme.softGreen, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            Text(title).foregroundStyle(Theme.ink)
            if let detail {
                Spacer(minLength: 8)
                Text(detail).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
    }
}

/// One repeating bill: when it's next and how much.
struct BillRow: View {
    let bill: Recurring

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: bill.category, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(bill.merchant).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(bill.paused ? "Paused" : "\(when) · \(bill.every.short.lowercased())").font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(dollars(bill.amount)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(bill.paused ? Theme.secondary : Theme.ink)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var when: String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: Calendar.current.startOfDay(for: bill.next)).day ?? 0
        switch days {
        case ...0: return "Today"
        case 1: return "Tomorrow"
        case 2...7: return "In \(days) days"
        default: return bill.next.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

/// Every bill and subscription that adds itself: what they come to, and a way to pause or stop each one.
struct RepeatingSheet: View {
    @ObservedObject var store: WalletStore
    /// Opened inside Settings, which brings its own navigation bar.
    var pushed = false
    @Environment(\.dismiss) private var dismiss
    @State private var stopping: Recurring?
    @State private var adding = false

    private var active: [Recurring] { store.recurring.filter { !$0.paused }.sorted { $0.next < $1.next } }
    private var paused: [Recurring] { store.recurring.filter(\.paused).sorted { $0.merchant < $1.merchant } }
    private var yearly: Double { active.reduce(0) { $0 + $1.yearly } }

    var body: some View {
        if pushed { content } else {
            NavigationStack {
                content.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
            .tint(Theme.accent)
        }
    }

    private var content: some View {
        List {
            if store.recurring.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.title).foregroundStyle(Theme.accent)
                        .frame(width: 68, height: 68).background(Theme.softGreen, in: Circle())
                    Text("Rent, power, subscriptions").font(.headline).foregroundStyle(Theme.ink)
                    Text("Add a payment and turn on Repeat. It's added for you every time it's due.")
                        .font(.subheadline).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
                    Button("Add a bill") { adding = true }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent).frame(height: 44)
                }
                .frame(maxWidth: .infinity).padding(20)
                .listRowBackground(Theme.card)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("About \(dollars(yearly / 12)) a month").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
                    Text("\(dollars(yearly)) a year").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                .padding(.vertical, 6)
                .listRowBackground(Theme.card)
                if !active.isEmpty { section("Coming up", active) }
                if !paused.isEmpty { section("Paused", paused) }
            }
        }
        .scrollContentBackground(.hidden)
        .undoBar()
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Bills that repeat")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { AddPaymentSheet(store: store) }
        .confirmationDialog("Stop \(stopping?.merchant ?? "this bill")?", isPresented: Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } }),
                            titleVisibility: .visible, presenting: stopping) { bill in
            Button("Stop this bill", role: .destructive) { withAnimation { UndoCenter.shared.stopBill(bill, in: store) } }
        } message: { _ in
            Text("It won't be added again. Payments already added stay.")
        }
    }

    private func section(_ title: String, _ bills: [Recurring]) -> some View {
        Section {
            ForEach(bills) { bill in
                HStack(spacing: 0) {
                    BillRow(bill: bill)
                    Menu {
                        Button(bill.paused ? "Resume" : "Pause", systemImage: bill.paused ? "play" : "pause") { withAnimation { store.setPaused(!bill.paused, bill: bill.id) } }
                        Button("Stop", systemImage: "xmark.circle", role: .destructive) { stopping = bill }
                    } label: {
                        Image(systemName: "ellipsis").foregroundStyle(Theme.secondary).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Pause or stop \(bill.merchant)")
                }
                .listRowInsets(EdgeInsets())
            }
        } header: { Text(title) } footer: {
            if title == "Coming up" { Text("To change an amount or date, open one of its payments and tap Edit.") }
        }
        .listRowBackground(Theme.card)
    }
}
