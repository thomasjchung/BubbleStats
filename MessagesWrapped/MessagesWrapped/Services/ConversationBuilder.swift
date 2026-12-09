import Foundation

/// Turns raw `chat` rows into user-facing conversations.
///
/// - 1:1 chats with the same person are merged, even across SMS/iMessage/RCS
///   and across that person's different phone numbers/emails (via Contacts).
/// - Group chats stay separate, except exact duplicates (same members, same name)
///   which iOS sometimes creates when a group falls back between services.
enum ConversationBuilder {
    static func build(from chats: [RawChat], names: NameBook) -> [Conversation] {
        var directByKey: [String: [RawChat]] = [:]
        var groupsByKey: [String: [RawChat]] = [:]

        for chat in chats where !chat.handles.isEmpty {
            if chat.isGroup {
                let members = chat.handles.map { personKey(for: $0.identifier, names: names) }.sorted()
                let key = members.joined(separator: "|") + "#" + (chat.displayName ?? "")
                groupsByKey[key, default: []].append(chat)
            } else {
                let key = personKey(for: chat.handles[0].identifier, names: names)
                directByKey[key, default: []].append(chat)
            }
        }

        var result: [Conversation] = []

        for (key, group) in directByKey {
            let handles = uniqueHandles(group)
            let identifiers = handles.map(\.identifier)
            let name = names.entry(for: identifiers[0])?.name ?? IdentifierFormatter.display(identifiers[0])
            let person = Person(id: 1, name: name, shortName: IdentifierFormatter.firstName(name),
                                handleIDs: Set(handles.map(\.id)), identifiers: identifiers)
            result.append(Conversation(
                id: "dm:" + key,
                chatIDs: group.map(\.chatID),
                isGroup: false,
                groupName: nil,
                members: [person],
                messageCount: group.reduce(0) { $0 + $1.messageCount },
                lastMessageDate: group.compactMap(\.lastMessageDate).max(),
                unlockKeys: handles.map(\.id).sorted()
            ))
        }

        for (key, group) in groupsByKey {
            let handles = uniqueHandles(group)
            let members = makePeople(from: handles, names: names)
            let latestName = group.max { ($0.lastMessageDate ?? .distantPast) < ($1.lastMessageDate ?? .distantPast) }?.displayName
            result.append(Conversation(
                id: "group:" + key,
                chatIDs: group.map(\.chatID),
                isGroup: true,
                groupName: latestName,
                members: members,
                messageCount: group.reduce(0) { $0 + $1.messageCount },
                lastMessageDate: group.compactMap(\.lastMessageDate).max(),
                unlockKeys: group.map { -$0.chatID }.sorted(by: >)
            ))
        }

        return result.sorted { $0.messageCount > $1.messageCount }
    }

    /// Group handles that belong to the same human into people, with
    /// disambiguated short names ("Alex K." / "Alex M." if needed).
    static func makePeople(from handles: [(id: Int64, identifier: String)], names: NameBook, startingID: Int = 1) -> [Person] {
        var byKey: [String: (name: String, handles: [(id: Int64, identifier: String)])] = [:]
        var order: [String] = []
        for handle in handles {
            let key = personKey(for: handle.identifier, names: names)
            if byKey[key] == nil {
                byKey[key] = (names.name(for: handle.identifier), [])
                order.append(key)
            }
            byKey[key]!.handles.append(handle)
        }

        var people = order.enumerated().map { index, key -> Person in
            let entry = byKey[key]!
            return Person(id: startingID + index, name: entry.name,
                          shortName: IdentifierFormatter.firstName(entry.name),
                          handleIDs: Set(entry.handles.map(\.id)),
                          identifiers: entry.handles.map(\.identifier))
        }
        disambiguateShortNames(&people)
        return people
    }

    static func disambiguateShortNames(_ people: inout [Person]) {
        let counts = Dictionary(grouping: people.indices, by: { people[$0].shortName })
        for (_, indices) in counts where indices.count > 1 {
            for i in indices {
                let parts = people[i].name.split(separator: " ")
                if parts.count > 1, let initial = parts.last?.first {
                    people[i].shortName = "\(parts[0]) \(initial)."
                } else {
                    people[i].shortName = people[i].name
                }
            }
        }
    }

    private static func personKey(for identifier: String, names: NameBook) -> String {
        if let entry = names.entry(for: identifier) { return "c:" + entry.contactID }
        return "h:" + IdentifierFormatter.normalizedKey(identifier)
    }

    private static func uniqueHandles(_ chats: [RawChat]) -> [(id: Int64, identifier: String)] {
        var seen = Set<Int64>()
        var result: [(id: Int64, identifier: String)] = []
        for chat in chats {
            for handle in chat.handles where seen.insert(handle.id).inserted {
                result.append(handle)
            }
        }
        return result
    }
}
