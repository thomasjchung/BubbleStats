import Foundation
import SQLite3

/// A raw row from the `chat` table plus its participants.
struct RawChat {
    let chatID: Int64
    let chatIdentifier: String
    let displayName: String?
    let style: Int?
    let messageCount: Int
    let lastMessageDate: Date?
    let handles: [(id: Int64, identifier: String)]

    /// chat.style 43 = group, 45 = 1:1. Fall back to participant count / identifier.
    var isGroup: Bool {
        if let style {
            if style == 43 { return true }
            if style == 45 { return false }
        }
        return handles.count > 1 || chatIdentifier.hasPrefix("chat")
    }
}

final class ChatDatabaseService {
    private var db: OpaquePointer?
    private let dbPath: String
    private var columnCache: [String: Set<String>] = [:]

    enum DatabaseError: LocalizedError {
        case failedToOpen(String)
        case failedToCopy(String)
        case queryFailed(String)
        case notMessagesDatabase

        var errorDescription: String? {
            switch self {
            case .failedToOpen(let msg): return "Couldn't open the database: \(msg)"
            case .failedToCopy(let msg): return "Couldn't copy the database: \(msg)"
            case .queryFailed(let msg): return "Couldn't read the database: \(msg)"
            case .notMessagesDatabase:
                return "That file doesn't look like an iMessage chat.db. Make sure you copied ~/Library/Messages/chat.db from your Mac."
            }
        }
    }

    init(dbPath: String) {
        self.dbPath = dbPath
    }

    deinit {
        close()
    }

    func open() throws {
        guard db == nil else { return }
        if sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READWRITE, nil) != SQLITE_OK {
            let error = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(db)
            db = nil
            throw DatabaseError.failedToOpen(error)
        }
    }

    func close() {
        if db != nil {
            sqlite3_close(db)
            db = nil
        }
    }

    // MARK: - File management

    private static var sandboxURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("chat.db")
    }

    static func copyToSandbox(from sourceURL: URL) throws -> String {
        let fileManager = FileManager.default
        let destinationURL = sandboxURL
        let tempURL = destinationURL.deletingLastPathComponent()
            .appendingPathComponent("chat-import-\(UUID().uuidString).db")

        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            try fileManager.copyItem(at: sourceURL, to: tempURL)
            // Bring along WAL/SHM side files if they were shared too, so recent
            // messages that haven't been checkpointed aren't lost.
            for suffix in ["-wal", "-shm"] {
                let side = URL(fileURLWithPath: sourceURL.path + suffix)
                if fileManager.fileExists(atPath: side.path) {
                    try? fileManager.copyItem(at: side, to: URL(fileURLWithPath: tempURL.path + suffix))
                }
            }
        } catch {
            throw DatabaseError.failedToCopy(error.localizedDescription)
        }

        do {
            try convertFromWALMode(at: tempURL.path)
            try validate(path: tempURL.path)
        } catch {
            removeDatabaseFiles(at: tempURL)
            throw error
        }

        // Only replace the previous import once the new one is known to be good.
        removeDatabaseFiles(at: destinationURL)
        try fileManager.moveItem(at: tempURL, to: destinationURL)
        removeDatabaseFiles(at: tempURL)
        return destinationURL.path
    }

    private static func removeDatabaseFiles(at url: URL) {
        for suffix in ["", "-wal", "-shm", "-journal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    private static func convertFromWALMode(at path: String) throws {
        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            let error = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(db)
            throw DatabaseError.failedToOpen(error)
        }
        // Checkpoint any WAL content, then switch to a self-contained journal mode.
        sqlite3_exec(db, "PRAGMA wal_checkpoint(TRUNCATE);", nil, nil, nil)
        sqlite3_exec(db, "PRAGMA journal_mode=DELETE;", nil, nil, nil)
        sqlite3_close(db)
    }

    /// Throws `.notMessagesDatabase` if required tables are missing.
    static func validate(path: String) throws {
        let service = ChatDatabaseService(dbPath: path)
        try service.open()
        defer { service.close() }
        let required = ["message", "handle", "chat", "chat_message_join", "chat_handle_join"]
        for table in required where service.columns(of: table).isEmpty {
            throw DatabaseError.notMessagesDatabase
        }
    }

    static func existingDatabasePath() -> String? {
        let url = sandboxURL
        return FileManager.default.fileExists(atPath: url.path) ? url.path : nil
    }

    // MARK: - Schema helpers

    func columns(of table: String) -> Set<String> {
        if let cached = columnCache[table] { return cached }
        guard let db else { return [] }
        var stmt: OpaquePointer?
        var result: Set<String> = []
        if sqlite3_prepare_v2(db, "PRAGMA table_info(\(table));", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let name = sqlite3_column_text(stmt, 1) {
                    result.insert(String(cString: name))
                }
            }
        }
        sqlite3_finalize(stmt)
        columnCache[table] = result
        return result
    }

    /// `m.col` if the column exists, otherwise a literal fallback so queries
    /// keep working across macOS versions.
    private func column(_ name: String, in table: String, alias: String, fallback: String) -> String {
        columns(of: table).contains(name) ? "\(alias).\(name)" : fallback
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        guard let db else { throw DatabaseError.failedToOpen("Database not opened") }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let error = String(cString: sqlite3_errmsg(db))
            sqlite3_finalize(stmt)
            throw DatabaseError.queryFailed(error)
        }
        return stmt
    }

    private static func string(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard let ptr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: ptr)
    }

    // MARK: - Queries

    func fetchHandles() throws -> [Int64: String] {
        let stmt = try prepare("SELECT ROWID, id FROM handle")
        defer { sqlite3_finalize(stmt) }
        var result: [Int64: String] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            result[sqlite3_column_int64(stmt, 0)] = Self.string(stmt, 1) ?? ""
        }
        return result
    }

    func fetchChats() throws -> [RawChat] {
        let style = column("style", in: "chat", alias: "c", fallback: "NULL")
        let displayName = column("display_name", in: "chat", alias: "c", fallback: "NULL")
        let assocType = column("associated_message_type", in: "message", alias: "m", fallback: "0")
        let itemType = column("item_type", in: "message", alias: "m", fallback: "0")

        let sql = """
            SELECT c.ROWID, c.chat_identifier, \(displayName), \(style),
                   SUM(CASE WHEN \(assocType) = 0 AND \(itemType) = 0 THEN 1 ELSE 0 END) AS cnt,
                   MAX(m.date)
            FROM chat c
            JOIN chat_message_join cmj ON cmj.chat_id = c.ROWID
            JOIN message m ON m.ROWID = cmj.message_id
            GROUP BY c.ROWID
            HAVING cnt > 0
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        struct Partial { let id: Int64; let ident: String; let name: String?; let style: Int?; let count: Int; let last: Date? }
        var partials: [Partial] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let styleValue: Int? = sqlite3_column_type(stmt, 3) == SQLITE_NULL ? nil : Int(sqlite3_column_int(stmt, 3))
            let lastRaw = sqlite3_column_int64(stmt, 5)
            partials.append(Partial(
                id: sqlite3_column_int64(stmt, 0),
                ident: Self.string(stmt, 1) ?? "",
                name: Self.string(stmt, 2),
                style: styleValue,
                count: Int(sqlite3_column_int64(stmt, 4)),
                last: lastRaw > 0 ? AppleDateConverter.convert(lastRaw) : nil
            ))
        }

        // Participants
        let joinStmt = try prepare("""
            SELECT chj.chat_id, h.ROWID, h.id
            FROM chat_handle_join chj
            JOIN handle h ON h.ROWID = chj.handle_id
        """)
        defer { sqlite3_finalize(joinStmt) }
        var handlesByChat: [Int64: [(id: Int64, identifier: String)]] = [:]
        while sqlite3_step(joinStmt) == SQLITE_ROW {
            let chatID = sqlite3_column_int64(joinStmt, 0)
            handlesByChat[chatID, default: []].append((sqlite3_column_int64(joinStmt, 1), Self.string(joinStmt, 2) ?? ""))
        }

        return partials.map { p in
            RawChat(chatID: p.id, chatIdentifier: p.ident, displayName: p.name, style: p.style,
                    messageCount: p.count, lastMessageDate: p.last,
                    handles: handlesByChat[p.id] ?? [])
        }
    }

    func fetchConversationData(chatIDs: [Int64]) throws -> ConversationData {
        guard !chatIDs.isEmpty else {
            return ConversationData(messages: [], reactions: [], renames: [], handleIdentifiers: [:])
        }

        let guid = column("guid", in: "message", alias: "m", fallback: "''")
        let body = column("attributedBody", in: "message", alias: "m", fallback: "NULL")
        let assocGUID = column("associated_message_guid", in: "message", alias: "m", fallback: "NULL")
        let assocType = column("associated_message_type", in: "message", alias: "m", fallback: "0")
        let itemType = column("item_type", in: "message", alias: "m", fallback: "0")
        let groupTitle = column("group_title", in: "message", alias: "m", fallback: "NULL")
        let attachments = column("cache_has_attachments", in: "message", alias: "m", fallback: "0")
        let hasTypeColumn = columns(of: "message").contains("associated_message_type")

        let placeholders = chatIDs.map { _ in "?" }.joined(separator: ",")
        let sql = """
            SELECT DISTINCT m.ROWID, \(guid), m.text, \(body), m.date, m.is_from_me, m.handle_id,
                   \(assocGUID), \(assocType), \(itemType), \(groupTitle), \(attachments)
            FROM message m
            JOIN chat_message_join cmj ON cmj.message_id = m.ROWID
            WHERE cmj.chat_id IN (\(placeholders))
            ORDER BY m.date ASC, m.ROWID ASC
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        for (i, id) in chatIDs.enumerated() {
            sqlite3_bind_int64(stmt, Int32(i + 1), id)
        }

        var messages: [ChatMessage] = []
        var reactions: [Reaction] = []
        var renames: [GroupRename] = []

        while sqlite3_step(stmt) == SQLITE_ROW {
            let rawDate = sqlite3_column_int64(stmt, 4)
            guard rawDate > 0 else { continue }
            let date = AppleDateConverter.convert(rawDate)
            let isFromMe = sqlite3_column_int(stmt, 5) == 1
            let handleID = isFromMe ? 0 : sqlite3_column_int64(stmt, 6)
            let associatedGUID = Self.string(stmt, 7) ?? ""
            let associatedType = Int(sqlite3_column_int(stmt, 8))
            let item = Int(sqlite3_column_int(stmt, 9))

            // Group events (renames, member changes, ...)
            if item != 0 {
                if item == 2, let title = Self.string(stmt, 10),
                   !title.trimmingCharacters(in: .whitespaces).isEmpty {
                    renames.append(GroupRename(name: title, date: date, isFromMe: isFromMe, handleID: handleID))
                }
                continue
            }

            // Tapbacks
            let isTapback = hasTypeColumn ? associatedType != 0 : !associatedGUID.isEmpty
            if isTapback {
                if let kind = Reaction.Kind(rawValue: associatedType), !associatedGUID.isEmpty {
                    reactions.append(Reaction(kind: kind, targetGUID: Self.stripReactionPrefix(associatedGUID),
                                              date: date, isFromMe: isFromMe, handleID: handleID))
                }
                continue
            }

            var text = Self.string(stmt, 2)
            if text == nil || text?.isEmpty == true,
               let blob = sqlite3_column_blob(stmt, 3) {
                let size = Int(sqlite3_column_bytes(stmt, 3))
                text = AttributedBodyDecoder.decode(Data(bytes: blob, count: size))
            }
            // U+FFFC marks an inline attachment.
            text = text?.replacingOccurrences(of: "\u{FFFC}", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if text?.isEmpty == true { text = nil }

            let hasAttachment = sqlite3_column_int(stmt, 11) == 1
            guard text != nil || hasAttachment else { continue }

            messages.append(ChatMessage(
                id: sqlite3_column_int64(stmt, 0),
                guid: Self.string(stmt, 1) ?? "",
                text: text,
                date: date,
                isFromMe: isFromMe,
                handleID: handleID,
                hasAttachment: hasAttachment
            ))
        }

        return ConversationData(messages: messages, reactions: reactions, renames: renames,
                                handleIdentifiers: (try? fetchHandles()) ?? [:])
    }

    /// "p:0/GUID" or "bp:GUID" -> "GUID"
    static func stripReactionPrefix(_ guid: String) -> String {
        if let slash = guid.lastIndex(of: "/") {
            return String(guid[guid.index(after: slash)...])
        }
        if guid.hasPrefix("bp:") { return String(guid.dropFirst(3)) }
        return guid
    }
}
