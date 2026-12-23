import Contacts
import SwiftUI

/// Search friends to split with: people you've split with before, your Contacts, or a name you type.
/// Tapping a row adds them straight into the split; the sheet stays open so you can add a few in a row.
struct FriendPicker: View {
    /// People already in the split, shown with a check.
    let added: Set<String>
    let onAdd: (SplitPerson) -> Void
    @ObservedObject private var service = SplitService.shared
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var contacts: [ContactMatch] = []
    @State private var access = CNContactStore.authorizationStatus(for: .contacts)
    @State private var justAdded: Set<String> = []

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var recent: [SplitPerson] {
        guard !trimmed.isEmpty else { return service.friends }
        return service.friends.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed) || ($0.contact ?? "").localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Whatever was typed, as someone new. A phone number or email is kept as the way to reach them.
    private var typed: (name: String, contact: String?)? {
        guard !trimmed.isEmpty else { return nil }
        if let contact = Contact.clean(trimmed) { return (Contact.label(contact), contact) }
        if service.friends.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) { return nil }
        return (trimmed, nil)
    }

    var body: some View {
        NavigationStack {
            List {
                if !recent.isEmpty {
                    Section("Split with before") {
                        ForEach(recent) { friend in
                            row(name: friend.name, detail: friend.contact.map(Contact.label) ?? "No phone or email yet", colors: friend.colors, key: friend.id) {
                                onAdd(friend); mark(friend.id)
                            }
                            .swipeActions {
                                Button("Forget", systemImage: "person.badge.minus", role: .destructive) {
                                    withAnimation { service.forget(friend) }
                                }
                            }
                        }
                    }
                }
                contactsSection
                if let typed { typedSection(typed) }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, phone or email")
            .navigationTitle("Add friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task(id: trimmed) { await search() }
            .sensoryFeedback(.impact(weight: .light), trigger: justAdded.count)
        }
    }

    /// Someone who isn't in the lists above, after any contacts that match.
    private func typedSection(_ typed: (name: String, contact: String?)) -> some View {
        Section {
            row(name: typed.name, detail: "Add as someone new", symbol: "person.fill.badge.plus", key: "typed-\(typed.name)") {
                add(name: typed.name, contact: typed.contact)
            }
        }
    }

    /// Contacts not already in "Split with before".
    private var newContacts: [ContactMatch] {
        contacts.filter { match in !service.friends.contains { $0.name.caseInsensitiveCompare(match.name) == .orderedSame } }
    }

    @ViewBuilder private var contactsSection: some View {
        switch access {
        case .notDetermined:
            Section {
                Button {
                    Task {
                        _ = try? await CNContactStore().requestAccess(for: .contacts)
                        access = CNContactStore.authorizationStatus(for: .contacts)
                        await search()
                    }
                } label: {
                    Label("Find friends in Contacts", systemImage: "person.crop.circle.badge.magnifyingglass")
                        .font(.body.weight(.semibold))
                }
                .accessibilityIdentifier("split-contacts-access")
            } footer: {
                Text("With a phone number saved, your request opens in Messages already addressed to them. Contacts stay on your phone.")
            }
        case .denied, .restricted:
            Section {
                Text("Turn on Contacts for Little Wallet in Settings to search them here.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
            }
        default:
            if !newContacts.isEmpty {
                Section(trimmed.isEmpty ? "Contacts" : "In your contacts") {
                    ForEach(newContacts) { match in
                        row(name: match.name, detail: match.phone ?? match.email ?? "", photo: match.thumbnail, key: match.id) {
                            add(name: match.name, contact: match.phone.flatMap(Contact.clean) ?? match.email)
                        }
                    }
                }
            }
        }
    }

    private func row(name: String, detail: String, colors: [Color] = [Theme.accent], photo: Data? = nil, symbol: String? = nil,
                     key: String, action: @escaping () -> Void) -> some View {
        let isIn = justAdded.contains(key) || added.contains(key) || service.friends.contains { $0.name == name && added.contains($0.id) }
        return Button(action: { if !isIn { action() } }) {
            HStack(spacing: 12) {
                ZStack {
                    if let photo, let image = UIImage(data: photo) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else if let symbol {
                        Image(systemName: symbol).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    } else {
                        Text(String(name.prefix(1)).uppercased()).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    }
                }
                .frame(width: 40, height: 40)
                .background(SplitPerson.fill(colors), in: Circle())
                .clipShape(Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                    if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1) }
                }
                Spacer()
                Image(systemName: isIn ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title2).foregroundStyle(isIn ? Theme.accent : Theme.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: isIn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isIn ? "\(name), added" : "Add \(name)")
        .accessibilityIdentifier("split-pick-\(name)")
    }

    private func add(name: String, contact: String?) {
        guard let person = service.rememberFriend(named: name, contact: contact) else { return }
        onAdd(person)
        mark(person.id)
        query = ""
    }

    private func mark(_ key: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { _ = justAdded.insert(key) }
    }

    private func search() async {
        // Full or limited (iOS 18) access.
        guard access != .notDetermined && access != .denied && access != .restricted else { contacts = []; return }
        let text = trimmed
        let found = await Task.detached(priority: .userInitiated) { ContactMatch.search(text) }.value
        if text == trimmed { withAnimation(.snappy) { contacts = found } }
    }
}

/// A contact that can be added to a split.
struct ContactMatch: Identifiable, Sendable {
    let id: String
    let name: String
    let phone: String?
    let email: String?
    let thumbnail: Data?

    static func search(_ text: String) -> [ContactMatch] {
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [CNContactFormatter.descriptorForRequiredKeys(for: .fullName), CNContactPhoneNumbersKey as CNKeyDescriptor,
                                       CNContactEmailAddressesKey as CNKeyDescriptor, CNContactThumbnailImageDataKey as CNKeyDescriptor]
        var list: [CNContact] = []
        if text.isEmpty {
            let request = CNContactFetchRequest(keysToFetch: keys)
            request.sortOrder = .givenName
            try? store.enumerateContacts(with: request) { contact, stop in
                list.append(contact)
                if list.count >= 40 { stop.pointee = true }
            }
        } else {
            list = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: text), keysToFetch: keys)) ?? []
            let digits = text.filter(\.isNumber)
            if digits.count >= 3 {
                let byPhone = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matching: CNPhoneNumber(stringValue: text)), keysToFetch: keys)) ?? []
                list += byPhone.filter { found in !list.contains { $0.identifier == found.identifier } }
            }
        }
        return list.prefix(40).compactMap { contact in
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
            guard !name.isEmpty else { return nil }
            return ContactMatch(id: contact.identifier, name: name,
                                phone: contact.phoneNumbers.first?.value.stringValue,
                                email: contact.emailAddresses.first.map { String($0.value) },
                                thumbnail: contact.thumbnailImageData)
        }
    }
}
