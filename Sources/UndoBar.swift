import SwiftUI

/// The last thing deleted, kept for a few seconds so it can come back. Only the newest one: deleting something else
/// lets the one before go for good.
@MainActor
final class UndoCenter: ObservableObject {
    static let shared = UndoCenter()

    enum Kind { case payment, split, bill }

    struct Offer: Identifiable {
        let id = UUID()
        let kind: Kind
        /// "Payment deleted"
        let title: String
        /// "Target · $64.20"
        let detail: String
        let restore: () -> Void
        /// Clears what was kept only for Undo.
        var letGo: () -> Void = {}
    }

    @Published private(set) var offer: Offer?
    /// The pages that can show the bar, the one on top last. Only that one shows it.
    @Published fileprivate(set) var pages: [UUID] = []
    private var countdown: Task<Void, Never>?
    private let seconds: Double?

    /// `seconds` for tests; otherwise 8, or 30 with VoiceOver, which takes longer to reach the button.
    init(seconds: Double? = nil) { self.seconds = seconds }

    func deletePayment(_ tx: Payment, from store: WalletStore) {
        guard let tx = store.delete(tx.id) else { return }
        show(Offer(kind: .payment, title: tx.isRefund ? "Refund deleted" : "Payment deleted",
                   detail: tx.cents == 0 ? tx.merchant : "\(tx.merchant) · \(tx.unsignedAmount)",
                   restore: { store.restore(tx) }, letGo: { ReceiptVault.discard(tx.id) }))
    }

    func deleteSplit(_ split: SentSplit, from service: SplitService) {
        guard let split = service.splits.first(where: { $0.id == split.id }) else { return }
        service.delete(split.id)
        show(Offer(kind: .split, title: "Split deleted", detail: split.title, restore: { service.adopt(split) }))
    }

    func stopBill(_ bill: Recurring, in store: WalletStore) {
        guard let index = store.recurring.firstIndex(where: { $0.id == bill.id }) else { return }
        let bill = store.recurring[index]
        store.stopRecurring(bill.id)
        show(Offer(kind: .bill, title: "Bill stopped", detail: bill.merchant, restore: { store.restoreRecurring(bill, at: index) }))
    }

    func undo() {
        guard let offer else { return }
        countdown?.cancel()
        self.offer = nil
        offer.restore()
    }

    /// Time's up, or something newer was deleted.
    func close() {
        countdown?.cancel()
        offer?.letGo()
        offer = nil
    }

    /// The bill was split anew: bringing the old split back would ask friends for it twice.
    func splitWasReplaced() { if offer?.kind == .split { close() } }

    private func show(_ new: Offer) {
        close()
        offer = new
        let wait = seconds ?? (UIAccessibility.isVoiceOverRunning ? 30 : 8)
        countdown = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, self?.offer?.id == new.id else { return }
            self?.close()
        }
        AccessibilityNotification.Announcement("\(new.title). Undo is at the bottom of the screen.").post()
    }
}

/// "Payment deleted · Undo".
private struct UndoBar: View {
    let offer: UndoCenter.Offer
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the button goes under the words, so neither is cut off.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 1) {
                Text(offer.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(offer.detail).font(.footnote).foregroundStyle(Theme.secondary).lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { withAnimation(.snappy) { UndoCenter.shared.undo() } } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 44)
                    .background(Theme.fill, in: Capsule())
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("undo")
        }
        .padding(.leading, 16).padding(.trailing, 10).padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .frame(maxWidth: 520)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }
}

private struct UndoHost: ViewModifier {
    /// On a tab the bar floats over the page. On a sheet it makes room, so it never covers the sheet's own button.
    let floats: Bool
    @ObservedObject private var center = UndoCenter.shared
    @State private var page = UUID()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        Group {
            if floats { content.overlay(alignment: .bottom) { bar } } else { content.safeAreaInset(edge: .bottom, spacing: 0) { bar } }
        }
        .onAppear { if !center.pages.contains(page) { center.pages.append(page) } }
        .onDisappear { center.pages.removeAll { $0 == page } }
    }

    private var bar: some View {
        ZStack {
            if let offer = center.offer, center.pages.last == page {
                UndoBar(offer: offer).id(offer.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.85), value: center.offer?.id)
    }
}

extension View {
    /// Shows Undo here after something is deleted. Every page you can land on after deleting needs it. On a sheet, put it
    /// inside the NavigationStack: outside, it covers the page's own bottom button.
    func undoBar(floats: Bool = false) -> some View { modifier(UndoHost(floats: floats)) }
}
