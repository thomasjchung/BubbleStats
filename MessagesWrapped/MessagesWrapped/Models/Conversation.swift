import Foundation

/// A person in a conversation. `id == Person.meID` is the device owner.
struct Person: Identifiable, Hashable {
    static let meID = 0

    let id: Int
    var name: String
    var shortName: String
    var handleIDs: Set<Int64>
    var identifiers: [String]

    var isMe: Bool { id == Person.meID }

    static func me() -> Person {
        Person(id: meID, name: "You", shortName: "You", handleIDs: [], identifiers: [])
    }
}

/// One thing the user can "wrap": either a 1:1 thread (possibly merged across
/// SMS / iMessage / multiple handles of the same contact) or a group chat.
struct Conversation: Identifiable, Hashable {
    let id: String
    var chatIDs: [Int64]
    let isGroup: Bool
    var groupName: String?
    var members: [Person]          // everyone except me
    var messageCount: Int
    var lastMessageDate: Date?
    /// Keys used for purchase unlocks. For 1:1 threads these are handle ROWIDs
    /// (matching what older versions of the app stored); groups use -chatID.
    var unlockKeys: [Int64]

    var primaryUnlockKey: Int64 { unlockKeys.first ?? 0 }

    var displayName: String {
        if isGroup {
            if let groupName, !groupName.trimmingCharacters(in: .whitespaces).isEmpty {
                return groupName
            }
            return Conversation.joinNames(members.map(\.shortName))
        }
        return members.first?.name ?? "Unknown"
    }

    var memberSummary: String {
        Conversation.joinNames(members.map(\.shortName), limit: 3)
    }

    static func joinNames(_ names: [String], limit: Int = 3) -> String {
        switch names.count {
        case 0: return "Empty chat"
        case 1: return names[0]
        case 2: return "\(names[0]) & \(names[1])"
        default:
            if names.count <= limit {
                return names.dropLast().joined(separator: ", ") + " & " + names.last!
            }
            let shown = names.prefix(limit - 1).joined(separator: ", ")
            return "\(shown) + \(names.count - (limit - 1)) others"
        }
    }
}

enum IdentifierFormatter {
    /// Key used to match the same phone/email across handles and Contacts.
    static func normalizedKey(_ identifier: String) -> String {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("@") { return trimmed.lowercased() }
        let digits = trimmed.filter(\.isNumber)
        if digits.isEmpty { return trimmed.lowercased() }
        return digits.count >= 10 ? String(digits.suffix(10)) : digits
    }

    /// Human-friendly fallback when we have no contact name.
    static func display(_ identifier: String) -> String {
        let digits = identifier.filter(\.isNumber)
        let isPhone = !identifier.contains("@") && digits.count >= 7
        if isPhone {
            let us = digits.count == 11 && digits.hasPrefix("1") ? String(digits.dropFirst()) : digits
            if us.count == 10 {
                let a = us.prefix(3), b = us.dropFirst(3).prefix(3), c = us.suffix(4)
                return "(\(a)) \(b)-\(c)"
            }
        }
        return identifier
    }

    static func firstName(_ fullName: String) -> String {
        if fullName.hasPrefix("(") || fullName.first?.isNumber == true || fullName.hasPrefix("+") || fullName.contains("@") {
            return fullName
        }
        return fullName.split(separator: " ").first.map(String.init) ?? fullName
    }
}
