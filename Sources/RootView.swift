import SwiftUI

/// The app's four places, and the one button that's always there: add a payment.
enum AppTab: String, CaseIterable {
    case home, activity, friends, penny

    var title: String { self == .penny ? "Penny" : rawValue.capitalized }
    func symbol(on: Bool) -> String {
        switch self {
        case .home: return on ? "house.fill" : "house"
        case .activity: return "list.bullet"
        case .friends: return on ? "person.2.fill" : "person.2"
        case .penny: return on ? "bubble.left.and.text.bubble.right.fill" : "bubble.left.and.text.bubble.right"
        }
    }
}

/// Where the app is and what's open on top, so any screen can send you to any other.
@MainActor
final class AppRouter: ObservableObject {
    enum Sheet: Identifiable, Equatable {
        case type, scan, setup, settings, categories, repeating
        case report(Date)
        var id: String { "\(self)" }
    }

    @Published var tab: AppTab = .home
    @Published var sheet: Sheet?
    @Published var speaking = false
    @Published var adding = false
    /// A page of the tab's own is on top of it.
    @Published var covered = false
    /// On screen, with nothing over it: living scenes only move then.
    func shows(_ tab: AppTab) -> Bool { self.tab == tab && sheet == nil && !speaking && !covered }

    /// The month Activity shows; nil for every payment.
    @Published var activityMonth: Date?
    /// The category Activity shows; nil for all.
    @Published var activityCategory: SpendCategory?
    /// Activity's search, and the card it shows; nil for all.
    @Published var activityWords = ""
    @Published var activityCard: String?

    func seePayments(in month: Date?) {
        activityMonth = month
        activityCategory = nil
        activityWords = ""
        activityCard = nil
        tab = .activity
    }
}

struct RootView: View {
    @ObservedObject var store: WalletStore
    @StateObject private var router = AppRouter()
    @State private var opened: Payment?
    // Kept here so they survive a change of theme, which redraws the tabs.
    @State private var homeMonth = Calendar.current.dateInterval(of: .month, for: .now)!.start
    @State private var question = ""
    @State private var keyboardUp = false
    /// Read so a new style redraws every tab.
    @AppStorage(AppStyle.key) private var style = AppStyle.classic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $router.tab) {
                HomeView(store: store, month: $homeMonth).id(style).tag(AppTab.home).toolbar(.hidden, for: .tabBar)
                ActivityView(store: store).id(style).tag(AppTab.activity).toolbar(.hidden, for: .tabBar)
                FriendsView(store: store).id(style).tag(AppTab.friends).toolbar(.hidden, for: .tabBar)
                AskView(store: store, typed: $question).id(style).tag(AppTab.penny).toolbar(.hidden, for: .tabBar)
            }
            .undoBar(floats: true)
            // The keyboard gets the whole width; the tabs come back when it leaves.
            if !keyboardUp { tabBar }
        }
        .background(Theme.background.ignoresSafeArea())
        .overlay { if router.adding { AddMenu(router: router) } }
        .environmentObject(router)
        .sheet(item: $router.sheet) { sheet in
            switch sheet {
            case .type: AddPaymentSheet(store: store)
            case .scan: ReceiptScanSheet(store: store)
            case .setup: TapSetupSheet(store: store)
            case .settings: SettingsSheet(store: store)
            case .categories: CategoriesSheet(store: store)
            case .repeating: RepeatingSheet(store: store)
            case .report(let month): ReportSheet(store: store, month: month)
            }
        }
        .fullScreenCover(isPresented: $router.speaking) { VoiceAddSheet(store: store) }
        .sheet(item: $opened) { tx in PaymentDetailSheet(store: store, transactionID: tx.id) }
        .onChange(of: opened != nil) { _, up in router.covered = up }
        .sensoryFeedback(.selection, trigger: router.tab)
        .sensoryFeedback(.impact(weight: .light), trigger: router.adding)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
        .onChange(of: store.openRequest, initial: true) { _, id in
            // A tapped "saved" notification opens its payment.
            guard let id else { return }
            store.reloadSaved()
            store.openRequest = nil
            guard let tx = store.transaction(id) else { return }
            if !showOnTop(tx) { opened = tx }
        }
        .onAppear { if UndoCenter.shared.offer == nil { ReceiptVault.discardAll() } }
        .onAppear(perform: openFromLaunch)
    }

    /// Shows a payment over whatever sheet is already up, so nothing half-typed is lost. False when nothing is up.
    private func showOnTop(_ tx: Payment) -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let root = scenes.compactMap(\.keyWindow).first?.rootViewController, var top = root.presentedViewController else { return false }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        let show = { (from: UIViewController) in
            let page = UIHostingController(rootView: PaymentDetailSheet(store: store, transactionID: tx.id).tint(Theme.accent))
            page.overrideUserInterfaceStyle = from.traitCollection.userInterfaceStyle
            from.present(page, animated: true)
        }
        // A question or menu can't hold a page: close it, then show the payment on what's under it.
        if top is UIAlertController, let under = top.presentingViewController { top.dismiss(animated: false) { show(under) } } else { show(top) }
        return true
    }

    private var tabBar: some View {
        HStack(alignment: .center, spacing: 0) {
            tabButton(.home)
            tabButton(.activity)
            Button { withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.78)) { router.adding = true } } label: {
                Image(systemName: "plus").font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 56, height: 46)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(PressableStyle())
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Add a payment").accessibilityIdentifier("add-payment")
            tabButton(.friends)
            tabButton(.penny)
        }
        .frame(maxWidth: 560)
        .padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 2)
        .frame(maxWidth: .infinity)
        .background(Theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 0.5) }
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let on = router.tab == tab
        return Button { router.tab = tab } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbol(on: on)).font(.system(size: 19, weight: .semibold)).frame(height: 24)
                Text(tab.title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            }
            .foregroundStyle(on ? Theme.accent : Theme.secondary)
            .frame(maxWidth: .infinity).frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("tab-\(tab.rawValue)")
    }

    private func openFromLaunch() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let has = { (name: String) in arguments.contains("-open-\(name)") }
        for tab in AppTab.allCases where has(tab.rawValue) { router.tab = tab }
        if has("friendsplit") { router.tab = .friends }
        if has("ask") { router.tab = .penny }
        if has("menu") { router.adding = true }
        if has("voice") { router.speaking = true }
        if has("add") { router.sheet = .type }
        if has("scan") { router.sheet = .scan }
        if has("setup") { router.sheet = .setup }
        if has("settings") { router.sheet = .settings }
        if has("repeating") { router.sheet = .repeating }
        if has("report") { router.sheet = .report(.now) }
        if has("categories") { router.sheet = .categories }
        if has("payment") || has("split") { opened = store.transactions.first }
        if arguments.contains("-demo-delete") {
            // Deletes the newest payment (or refund), or with `-open-repeating` stops a bill. `-demo-undo` then presses Undo.
            // On a split page, SentSplitView deletes the split instead; `-open-payment` deletes from the payment's own page.
            Task {
                try? await Task.sleep(for: .seconds(2))
                if has("repeating") {
                    if let bill = store.recurring.first { withAnimation { UndoCenter.shared.stopBill(bill, in: store) } }
                } else if !has("split"), !has("friendsplit"), !has("payment"), let tx = store.transactions.first {
                    withAnimation { UndoCenter.shared.deletePayment(tx, from: store) }
                }
                guard arguments.contains("-demo-undo") else { return }
                try? await Task.sleep(for: .seconds(3))
                withAnimation(.snappy) { UndoCenter.shared.undo() }
            }
        }
        if arguments.contains("-demo-tap") {
            // Runs the same action the Shortcuts automation runs after an Apple Pay tap.
            Task {
                try? await Task.sleep(for: .seconds(2))
                var tap = LogPaymentIntent()
                tap.merchant = "Chipotle"
                tap.amount = "$9.44"
                tap.card = "Apple Card"
                _ = try? await tap.perform()
                // And what tapping its notification does.
                if arguments.contains("-demo-open-tap") { store.openRequest = store.transactions.first?.id }
            }
        }
        #endif
    }
}

/// Three ways to add a payment, rising from the + button.
private struct AddMenu: View {
    @ObservedObject var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.4).ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityHidden(true)
                .transition(.opacity)
            VStack(spacing: 10) {
                HStack {
                    Text("Add a payment").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { close() } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.secondary)
                            .frame(width: 32, height: 32).background(Theme.background, in: Circle())
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Close")
                }
                .padding(.leading, 4)
                choice("Type it", "Amount, shop, and bills that repeat", "keyboard", id: "type-add") { router.sheet = .type }
                choice("Say it", "“Twelve dollars at Chipotle”", "mic.fill", id: "voice-add") { router.speaking = true }
                choice("Scan a receipt", "Reads every line and the total", "doc.text.viewfinder", id: "scan-receipt") { router.sheet = .scan }
            }
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .frame(maxWidth: 520)
            .padding(.horizontal, 12).padding(.bottom, 8)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
    }

    private func close() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.9)) { router.adding = false }
    }

    private func choice(_ title: String, _ detail: String, _ symbol: String, id: String, open: @escaping () -> Void) -> some View {
        Button { close(); open() } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.accent)
                    .frame(width: 48, height: 48).background(Theme.softGreen, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(Theme.ink)
                    Text(detail).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Theme.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}
