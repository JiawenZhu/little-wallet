import SwiftUI

/// Finds payments by words, month, category and way of paying.
struct PaymentFilter: Equatable {
    var words = ""
    var month: Date?
    var category: SpendCategory?
    var card: String?

    var isOn: Bool { month != nil || category != nil || card != nil }

    func callAsFunction(_ payments: [Payment], calendar: Calendar = .current) -> [Payment] {
        let wanted = Self.plain(words).split(separator: " ").map(String.init)
        return payments.filter { tx in
            if let month, !calendar.isDate(tx.date, equalTo: month, toGranularity: .month) { return false }
            if let category, tx.category != category { return false }
            if let card, tx.card != card { return false }
            guard !wanted.isEmpty else { return true }
            // Every word has to show up somewhere: the shop, an item, the note, the card, the category or the amount.
            let text = ([tx.isRefund ? "refund" : "", tx.merchant, tx.note ?? "", tx.card, tx.category.title, String(format: "$%.2f", tx.amount), dollars(tx.amount)] + tx.items.map(\.name))
                .joined(separator: " ")
            let plain = Self.plain(text)
            return wanted.allSatisfy { plain.contains($0) }
        }
    }

    /// "Trader Joe’s", "trader joe's" and "trader joes" are the same shop; so are "Café" and "cafe".
    static func plain(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { !"'’‘`".contains($0) }
    }
}

/// Every payment by day, with search and filters. Swipe one to edit, split or delete it.
struct ActivityView: View {
    @ObservedObject var store: WalletStore
    @EnvironmentObject private var router: AppRouter
    @ObservedObject private var splits = SplitService.shared
    @ObservedObject private var categories = CategoryLibrary.shared
    @State private var pickingMonth = false
    @State private var opened: Payment?
    @State private var editing: Payment?
    @State private var splitting: Payment?
    @State private var deleting: Payment?

    private var filter: PaymentFilter {
        PaymentFilter(words: router.activityWords, month: router.activityMonth, category: router.activityCategory, card: router.activityCard)
    }

    var body: some View {
        let payments = splits.netted(store.transactions)
        let found = filter(payments)
        let days = Dictionary(grouping: found) { Calendar.current.startOfDay(for: $0.date) }.sorted { $0.key > $1.key }
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        filters
                        if !found.isEmpty {
                            HStack {
                                Text(found.count == 1 ? "1 payment" : "\(found.count) payments")
                                Spacer()
                                Text(dollars(found.reduce(0) { $0 + $1.spent })).fontWeight(.semibold).monospacedDigit().foregroundStyle(Theme.ink)
                            }
                            .font(.subheadline).foregroundStyle(Theme.onPage).readableOnScene()
                            .accessibilityElement(children: .combine).accessibilityIdentifier("activity-total")
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 4, trailing: 14))
                }
                .listRowBackground(Color.clear).listRowSeparator(.hidden)
                if found.isEmpty { empty(hasPayments: !payments.isEmpty) }
                ForEach(days, id: \.key) { day, list in
                    Section {
                        ForEach(list.sorted { $0.date > $1.date }) { row($0) }
                    } header: {
                        HStack {
                            Text(dayName(day))
                            Spacer()
                            Text(dollars(list.reduce(0) { $0 + $1.spent })).monospacedDigit()
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.onPage).readableOnScene().textCase(nil)
                    }
                    .listRowBackground(Theme.glass)
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(14)
            .scrollContentBackground(.hidden)
            .pageBackground(.activity)
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $router.activityWords, placement: .navigationBarDrawer(displayMode: .always), prompt: "Shop, item, note or amount")
            .autocorrectionDisabled()
            .scrollDismissesKeyboard(.immediately)
        }
        .onChange(of: pickingMonth || opened != nil || editing != nil || splitting != nil) { _, up in router.covered = up }
        .sheet(isPresented: $pickingMonth) {
            MonthPicker(payments: payments, month: Binding(get: { router.activityMonth ?? .now }, set: { router.activityMonth = $0 }))
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $opened) { PaymentDetailSheet(store: store, transactionID: $0.id) }
        .sheet(item: $editing) { AddPaymentSheet(store: store, editing: $0) }
        .sheet(item: $splitting) { SplitSheet(store: store, transactionID: $0.id) }
        .confirmationDialog("Delete \(deleting?.merchant ?? "this payment")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { tx in
            Button("Delete payment", role: .destructive) { withAnimation { UndoCenter.shared.deletePayment(tx, from: store) } }
        } message: { tx in
            Text("\(tx.formattedAmount) on \(tx.date.formatted(.dateTime.month(.wide).day()))")
        }
    }

    private func row(_ tx: Payment) -> some View {
        Button { if tx.cents == 0 { editing = tx } else { opened = tx } } label: {
            PaymentRow(tx: tx, split: splits.mark(for: tx.splitIDs)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 1, leading: 14, bottom: 1, trailing: 14))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash") { deleting = tx }.tint(Color(hex: "#B23A2E"))
            Button("Edit", systemImage: "pencil") { editing = tx }.tint(Color(hex: "#5D675E"))
        }
        .swipeActions(edge: .leading) {
            if !tx.isRefund { Button("Split", systemImage: "person.2") { splitting = tx }.tint(Color(hex: "#2F5D46")) }
        }
        .contextMenu {
            Button(tx.cents == 0 ? "Add amount" : "Edit", systemImage: "pencil") { editing = tx }
            if !tx.isRefund { Button("Split the bill", systemImage: "person.2") { splitting = tx } }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = tx }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Menu {
                    Button("All time") { router.activityMonth = nil }
                    Button("This month") { router.activityMonth = .now }
                    Button("Pick a month…") { pickingMonth = true }
                } label: {
                    chip(router.activityMonth.map { $0.formatted(.dateTime.month(.wide).year()) } ?? "All time", on: router.activityMonth != nil)
                }
                .accessibilityIdentifier("filter-month")
                Menu {
                    Button("All categories") { router.activityCategory = nil }
                    ForEach(categories.visible) { info in Button(info.name) { router.activityCategory = info.category } }
                } label: { chip(router.activityCategory?.title ?? "Category", on: router.activityCategory != nil) }
                .accessibilityIdentifier("filter-category")
                if !store.cards.isEmpty {
                    Menu {
                        Button("Every way to pay") { router.activityCard = nil }
                        ForEach(store.cards, id: \.self) { name in Button(name) { router.activityCard = name } }
                    } label: { chip(router.activityCard ?? "Paid with", on: router.activityCard != nil) }
                    .accessibilityIdentifier("filter-card")
                }
                if filter.isOn {
                    Button("Clear") { withAnimation(.snappy) { clear() } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent).padding(.horizontal, 8).frame(height: 44)
                        .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func clear() {
        router.activityMonth = nil
        router.activityCategory = nil
        router.activityCard = nil
    }

    private func chip(_ title: String, on: Bool) -> some View {
        HStack(spacing: 5) {
            Text(title).lineLimit(1)
            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
        }
        .font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Theme.ink)
        .padding(.horizontal, 14).frame(height: 38)
        .background(on ? Theme.fill : Theme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(on ? .clear : Theme.line, lineWidth: 1))
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private func empty(hasPayments: Bool) -> some View {
        Section {
            if hasPayments {
                VStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.title2).foregroundStyle(Theme.secondary)
                    Text("Nothing matches").font(.headline).foregroundStyle(Theme.ink)
                    Button("Clear search and filters") { router.activityWords = ""; clear() }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                }
                .frame(maxWidth: .infinity).padding(28)
            } else {
                EmptyPayments(title: "Your payments show up here") { router.adding = true }.listRowInsets(EdgeInsets())
            }
        }
        .listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}
