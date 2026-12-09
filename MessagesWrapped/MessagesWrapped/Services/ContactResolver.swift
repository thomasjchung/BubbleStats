import Contacts

/// Lookup table from a normalized phone/email key to a contact's name.
struct NameBook {
    struct Entry {
        let name: String
        let contactID: String
    }
    var entries: [String: Entry] = [:]

    func entry(for identifier: String) -> Entry? {
        entries[IdentifierFormatter.normalizedKey(identifier)]
    }

    func name(for identifier: String) -> String {
        entry(for: identifier)?.name ?? IdentifierFormatter.display(identifier)
    }
}

final class ContactResolver {
    private let store = CNContactStore()

    func loadNameBook() async -> NameBook {
        guard await requestAccess() else { return NameBook() }
        let store = self.store
        return await Task.detached(priority: .userInitiated) {
            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey as CNKeyDescriptor,
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactNicknameKey as CNKeyDescriptor,
                CNContactOrganizationNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactEmailAddressesKey as CNKeyDescriptor
            ]
            var book = NameBook()
            let request = CNContactFetchRequest(keysToFetch: keys)
            try? store.enumerateContacts(with: request) { contact, _ in
                var name = [contact.givenName, contact.familyName]
                    .filter { !$0.isEmpty }.joined(separator: " ")
                if name.isEmpty { name = contact.nickname }
                if name.isEmpty { name = contact.organizationName }
                guard !name.isEmpty else { return }
                let entry = NameBook.Entry(name: name, contactID: contact.identifier)

                for phone in contact.phoneNumbers {
                    let key = IdentifierFormatter.normalizedKey(phone.value.stringValue)
                    if !key.isEmpty { book.entries[key] = entry }
                }
                for email in contact.emailAddresses {
                    book.entries[IdentifierFormatter.normalizedKey(email.value as String)] = entry
                }
            }
            return book
        }.value
    }

    private func requestAccess() async -> Bool {
        do {
            return try await store.requestAccess(for: .contacts)
        } catch {
            return false
        }
    }
}
