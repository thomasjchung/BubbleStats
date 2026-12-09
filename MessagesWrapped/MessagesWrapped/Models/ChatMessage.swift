import Foundation

/// A single real message (no tapbacks, no group events).
struct ChatMessage: Identifiable, Hashable {
    let id: Int64
    let guid: String
    let text: String?
    let date: Date
    let isFromMe: Bool
    /// handle ROWID of the sender (0 when sent by me, or unknown)
    let handleID: Int64
    let hasAttachment: Bool
}

/// A tapback ("Loved", "Laughed at", ...) pointed at another message.
struct Reaction: Hashable {
    enum Kind: Int {
        case love = 2000, like, dislike, laugh, emphasize, question, emoji
    }
    let kind: Kind
    let targetGUID: String
    let date: Date
    let isFromMe: Bool
    let handleID: Int64
}

/// A group chat rename event.
struct GroupRename: Hashable {
    let name: String
    let date: Date
    let isFromMe: Bool
    let handleID: Int64
}

struct ConversationData {
    var messages: [ChatMessage]
    var reactions: [Reaction]
    var renames: [GroupRename]
    /// Every handle ROWID -> raw identifier (phone/email) in the database.
    var handleIdentifiers: [Int64: String]
}
