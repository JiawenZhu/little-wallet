import AppIntents
import SwiftUI

/// Apple's own Apple Cash request, opened with the friend and the amount filled in.
///
/// Apple lets only Shortcuts start one, with its Request Payment action. So the person adds a two-step shortcut once:
/// "Get Money Request" (below) hands over the amount and the friend, and Request Payment opens Apple's request.
/// The friend needs only Apple Cash, not Little Wallet, and the person still confirms and sends it themselves.
enum CashShortcut {
    /// The shortcut must have exactly this name; the app starts it by name.
    static let name = "Little Wallet Request"
    /// The ready-made shortcut, shared from Shortcuts as an iCloud link. Nil shows only the steps to make it by hand.
    static let link: URL? = nil
    /// Set once the person says the shortcut is ready. iOS can't tell an app which shortcuts exist.
    static let readyKey = "cash-shortcut-ready"

    /// Only for coming back. Another copy of the app answers to "littlewallet" too, and could take the link.
    static let scheme = "littlewallet-cash"

    /// Runs the shortcut, and comes back to Little Wallet afterwards, saying which request it was for.
    static func run(_ id: UUID) -> URL {
        let back = { (result: String) in "\(scheme)://back?result=\(result)&id=\(id.uuidString)" }
        // Everything but letters and digits is encoded, so the "&" inside a link isn't read as the end of it.
        let values = [("name", name), ("x-success", back("done")), ("x-cancel", back("cancelled")), ("x-error", back("failed"))]
        let query = values.map { "\($0.0)=" + ($0.1.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "") }
        return URL(string: "shortcuts://x-callback-url/run-shortcut?" + query.joined(separator: "&"))!
    }
}

/// The one request waiting for the shortcut. Kept on the device, handed over once, and gone after a few minutes, so
/// running the shortcut by itself later can't ask someone for old money.
struct PendingCash: Codable, Equatable {
    var id = UUID()
    var name: String
    /// "+13125550199" or an email.
    var contact: String
    var cents: Int
    var savedAt: Date

    static let key = "little-wallet-pending-cash-v1"
    static let lifetime: TimeInterval = 5 * 60

    init?(name: String, contact: String?, cents: Int, savedAt: Date = .now) {
        guard let contact, !contact.isEmpty, cents > 0 else { return nil }
        self.name = name
        // US numbers are saved as ten digits; with the country code there's no doubt what they are.
        self.contact = contact.count == 10 && contact.allSatisfy(\.isNumber) ? "+1" + contact : contact
        self.cents = cents
        self.savedAt = savedAt
    }

    func save(in defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
        // The shortcut may read it from another process a moment later.
        defaults.synchronize()
    }

    static func take(from defaults: UserDefaults = .standard, now: Date = .now) -> PendingCash? {
        defaults.synchronize()
        guard let data = defaults.data(forKey: key) else { return nil }
        clear(in: defaults)
        guard let pending = try? JSONDecoder().decode(PendingCash.self, from: data),
              (0..<lifetime).contains(now.timeIntervalSince(pending.savedAt)) else { return nil }
        return pending
    }

    /// Forgets the waiting request if it's this one.
    static func clear(_ id: UUID, in defaults: UserDefaults = .standard) {
        let waiting = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(PendingCash.self, from: $0) }
        if waiting?.id == id { clear(in: defaults) }
    }

    static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
        defaults.synchronize()
    }
}

/// Names here can't say "Apple": App Store Connect may refuse the build (ITMS-90626).
/// What Request Payment needs, as blanks to pick in Shortcuts.
struct CashRequestEntity: TransientAppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Money Request"

    @Property(title: "Amount")
    var amount: Double
    @Property(title: "Phone or Email")
    var contact: String
    @Property(title: "Name")
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init() {
        amount = 0
        contact = ""
        name = ""
    }

    init(_ pending: PendingCash) {
        self.init()
        amount = Double(pending.cents) / 100
        contact = pending.contact
        name = pending.name
    }
}

/// The first step of the shortcut: the request just started in Little Wallet.
struct GetCashRequestIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Money Request"
    static var description = IntentDescription("Gets the amount and the friend you just picked in Little Wallet. Follow it with Request Payment.", resultValueName: "Money Request")
    static var openAppWhenRun = false

    enum Problem: Error, CustomLocalizedStringResourceConvertible {
        case nothingWaiting
        var localizedStringResource: LocalizedStringResource { "Start in Little Wallet: open Friends, tap Ask, then Request with Apple Cash." }
    }

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<CashRequestEntity> {
        guard let pending = PendingCash.take() else { throw Problem.nothingWaiting }
        return .result(value: CashRequestEntity(pending))
    }
}

/// How the last run of the shortcut ended, for the page that started it.
@MainActor
final class CashRelay: ObservableObject {
    static let shared = CashRelay()
    enum Outcome: String { case done, cancelled, failed }
    struct Event: Equatable {
        let id: UUID
        let outcome: Outcome
        /// Two runs can end the same way; each still counts.
        private let once = UUID()
    }
    @Published private(set) var last: Event?

    /// littlewallet-cash://back?result=done&id=…. True when the link was for this. It only changes what a page says: a split is
    /// marked as asked when the person says so.
    func handle(_ url: URL) -> Bool {
        guard url.scheme == CashShortcut.scheme else { return false }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }
        guard let id = value("id").flatMap(UUID.init(uuidString:)), let outcome = value("result").flatMap(Outcome.init) else { return true }
        // A late answer for one friend must not drop the request now waiting for another.
        PendingCash.clear(id)
        last = Event(id: id, outcome: outcome)
        return true
    }
}

extension View {
    /// Words that work as a button, with all of their 44 points ready for a finger.
    func quietButton() -> some View {
        font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent).frame(minHeight: 44).contentShape(Rectangle())
    }
}

/// Making the shortcut, once.
struct CashSetupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(CashShortcut.readyKey) private var ready = false

    private let steps: [(title: String, taps: [String], note: String)] = [
        ("Make a new shortcut", ["Shortcuts", "+"], "Use the + in the top corner of the Shortcuts tab."),
        ("Add Little Wallet's step", ["Get Money Request"], "Type it in the search bar, then tap it."),
        ("Add Apple's step", ["Request Payment"], "Search for it. If it shows an app, choose Apple's, not another payment app."),
        ("Fill in the amount", ["Amount", "Money Request", "Amount"], "Tap the amount, pick Money Request as the variable, tap it again and choose Amount."),
        ("Fill in the friend", ["Contact", "Money Request", "Phone or Email"], "The same way, for who you're asking."),
        ("Name it", [CashShortcut.name], "Tap the name at the top and choose Rename. It has to match exactly; Copy the name below helps."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Image(systemName: "bolt.circle.fill").font(.system(size: 44)).foregroundStyle(.white).accessibilityHidden(true)
                        Text("Set up once, then one tap").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(.white)
                        Text("Apple Cash opens with your friend and the exact amount filled in. Your friend doesn't need Little Wallet.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.9))
                    }
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(20)
                    .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
                    if let link = CashShortcut.link {
                        Button("Add the shortcut") { openURL(link) }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("cash-add-shortcut")
                    } else {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in card(index + 1, step) }
                        Button { UIPasteboard.general.string = CashShortcut.name } label: {
                            Label("Copy the name", systemImage: "doc.on.doc").quietButton()
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(16).readableWidth()
            }
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button("Open Shortcuts") { openURL(URL(string: "shortcuts://")!) }.buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("cash-open-shortcuts")
                    Button { ready = true; dismiss() } label: { Text("It's ready").quietButton().frame(maxWidth: .infinity) }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("cash-ready")
                }
                .readableWidth().padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6).background(.ultraThinMaterial)
            }
            .navigationTitle("One-tap Apple Cash")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .tint(Theme.accent)
    }

    private func card(_ number: Int, _ step: (title: String, taps: [String], note: String)) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(number). \(step.title)").font(.headline).foregroundStyle(Theme.ink)
            FlowChips(words: step.taps)
            Text(step.note).font(.subheadline).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16).cardSurface(20)
        .accessibilityElement(children: .combine)
    }
}
