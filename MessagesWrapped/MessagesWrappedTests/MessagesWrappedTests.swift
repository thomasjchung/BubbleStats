import Foundation
import SQLite3
import Testing
@testable import MessagesWrapped

// MARK: - Fixtures

private let base = ISO8601DateFormatter().date(from: "2026-03-02T18:00:00Z")!

private func appleNanos(_ date: Date) -> Int64 {
    Int64(date.timeIntervalSinceReferenceDate * 1_000_000_000)
}

/// Builds a tiny chat.db with the real iMessage table layout.
private func makeDatabase() throws -> String {
    let path = FileManager.default.temporaryDirectory
        .appendingPathComponent("test-\(UUID().uuidString).db").path
    var db: OpaquePointer?
    guard sqlite3_open(path, &db) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
    defer { sqlite3_close(db) }

    func exec(_ sql: String) {
        var err: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
            Issue.record("SQL failed: \(String(cString: err!)) — \(sql)")
        }
    }

    exec("""
    CREATE TABLE handle (ROWID INTEGER PRIMARY KEY, id TEXT, service TEXT);
    CREATE TABLE chat (ROWID INTEGER PRIMARY KEY, chat_identifier TEXT, display_name TEXT, style INTEGER);
    CREATE TABLE chat_handle_join (chat_id INTEGER, handle_id INTEGER);
    CREATE TABLE chat_message_join (chat_id INTEGER, message_id INTEGER, message_date INTEGER);
    CREATE TABLE message (ROWID INTEGER PRIMARY KEY, guid TEXT, text TEXT, attributedBody BLOB, date INTEGER,
        is_from_me INTEGER, handle_id INTEGER, associated_message_guid TEXT, associated_message_type INTEGER DEFAULT 0,
        item_type INTEGER DEFAULT 0, group_title TEXT, cache_has_attachments INTEGER DEFAULT 0);

    INSERT INTO handle VALUES (1, '+15551234567', 'iMessage'), (2, '+15551234567', 'SMS'),
                              (3, 'ben@example.com', 'iMessage'), (4, '+15559876543', 'iMessage');
    INSERT INTO chat VALUES (1, '+15551234567', NULL, 45), (2, '+15551234567', NULL, 45),
                            (3, 'chat123456', 'Brunch Club', 43);
    INSERT INTO chat_handle_join VALUES (1, 1), (2, 2), (3, 1), (3, 3), (3, 4);
    """)

    var rowID = 0
    func message(chat: Int, minutes: Double, text: String?, fromMe: Bool, handle: Int,
                 assocGUID: String? = nil, assocType: Int = 0, itemType: Int = 0, title: String? = nil) {
        rowID += 1
        let date = appleNanos(base.addingTimeInterval(minutes * 60))
        let t = text.map { "'\($0.replacingOccurrences(of: "'", with: "''"))'" } ?? "NULL"
        let a = assocGUID.map { "'\($0)'" } ?? "NULL"
        let g = title.map { "'\($0)'" } ?? "NULL"
        exec("""
        INSERT INTO message (ROWID, guid, text, date, is_from_me, handle_id, associated_message_guid,
            associated_message_type, item_type, group_title)
        VALUES (\(rowID), 'G\(rowID)', \(t), \(date), \(fromMe ? 1 : 0), \(fromMe ? 0 : handle), \(a), \(assocType), \(itemType), \(g));
        INSERT INTO chat_message_join VALUES (\(chat), \(rowID), \(date));
        """)
    }

    // 1:1 over iMessage and SMS
    message(chat: 1, minutes: 0, text: "hey are we still on for tonight", fromMe: true, handle: 0)
    message(chat: 1, minutes: 2, text: "yes!! haha", fromMe: false, handle: 1)
    message(chat: 2, minutes: 60 * 24, text: "sms fallback text", fromMe: false, handle: 2)
    message(chat: 2, minutes: 60 * 24 + 5, text: "got it", fromMe: true, handle: 0)

    // Group chat
    message(chat: 3, minutes: 0, text: "brunch sunday?", fromMe: true, handle: 0)          // G5
    message(chat: 3, minutes: 1, text: "I'm in", fromMe: false, handle: 1)                 // G6
    message(chat: 3, minutes: 2, text: "only if there are pancakes lol", fromMe: false, handle: 3) // G7
    message(chat: 3, minutes: 3, text: nil, fromMe: false, handle: 1, assocGUID: "p:0/G7", assocType: 2000)
    message(chat: 3, minutes: 4, text: nil, fromMe: true, handle: 0, assocGUID: "p:0/G7", assocType: 2003)
    message(chat: 3, minutes: 5, text: nil, fromMe: false, handle: 4, itemType: 2, title: "Pancake Gang")
    message(chat: 3, minutes: 6, text: "Laughed at “only if there are pancakes lol”", fromMe: false, handle: 4)
    message(chat: 3, minutes: 7, text: "see you there", fromMe: false, handle: 4)
    return path
}

private func directMessages(days: Int = 5) -> ConversationData {
    var msgs: [ChatMessage] = []
    var id: Int64 = 0
    func add(_ minutes: Double, _ text: String, me: Bool) {
        id += 1
        msgs.append(ChatMessage(id: id, guid: "g\(id)", text: text, date: base.addingTimeInterval(minutes * 60),
                                isFromMe: me, handleID: me ? 0 : 7, hasAttachment: false))
    }
    // Five consecutive days of texting
    for day in 0..<days {
        let d = Double(day) * 1440
        add(d, "good morning! how did the interview go?", me: true)
        add(d + 30, "also did you see the game", me: true)       // double text
        add(d + 31, "it went great hahaha 😂", me: false)          // reply after 60s
        add(d + 32, "lol yes 😂", me: false)
    }
    // 20-day silence, broken by them
    add(25 * 1440, "hey stranger, I love you", me: false)
    return ConversationData(messages: msgs, reactions: [], renames: [], handleIdentifiers: [7: "+15550001111"])
}

private func directConversation() -> Conversation {
    Conversation(id: "dm:test", chatIDs: [1], isGroup: false, groupName: nil,
                 members: [Person(id: 1, name: "Ana Lopez", shortName: "Ana", handleIDs: [7], identifiers: ["+15550001111"])],
                 messageCount: 21, lastMessageDate: nil, unlockKeys: [7])
}

// MARK: - Database + conversation building

struct DatabaseTests {
    @Test func detectsGroupsAndMergesDirectThreads() throws {
        let path = try makeDatabase()
        try ChatDatabaseService.validate(path: path)
        let service = ChatDatabaseService(dbPath: path)
        try service.open()
        defer { service.close() }

        let convos = ConversationBuilder.build(from: try service.fetchChats(), names: NameBook())
        #expect(convos.count == 2)

        let dm = try #require(convos.first { !$0.isGroup })
        #expect(Set(dm.chatIDs) == [1, 2], "iMessage + SMS threads with the same number should merge")
        #expect(dm.displayName == "(555) 123-4567")
        #expect(dm.messageCount == 4)

        let group = try #require(convos.first { $0.isGroup })
        #expect(group.displayName == "Brunch Club")
        #expect(group.members.count == 3)
        #expect(group.messageCount == 5, "tapbacks and rename events are not counted")
        #expect(group.unlockKeys == [-3])
    }

    @Test func separatesTapbacksRenamesAndMessages() throws {
        let path = try makeDatabase()
        let service = ChatDatabaseService(dbPath: path)
        try service.open()
        defer { service.close() }

        let data = try service.fetchConversationData(chatIDs: [3])
        #expect(data.reactions.count == 2)
        #expect(data.reactions.allSatisfy { $0.targetGUID == "G7" })
        #expect(data.renames.map(\.name) == ["Pancake Gang"])
        #expect(data.messages.count == 5)
    }

    @Test func groupStatsAttributeReactionsAndSenders() throws {
        let path = try makeDatabase()
        let service = ChatDatabaseService(dbPath: path)
        try service.open()
        defer { service.close() }
        let group = try #require(ConversationBuilder.build(from: try service.fetchChats(), names: NameBook()).first(where: \.isGroup))
        let data = try service.fetchConversationData(chatIDs: group.chatIDs)

        let stats = MessageAnalyzer(data: data, conversation: group, names: NameBook())
            .analyze(period: .allTime, relationship: nil)

        // The Android-style "Laughed at “…”" text is dropped as a reaction, not counted as a message.
        #expect(stats.totalMessages == 4)
        #expect(stats.mostReacted?.message.guid == "G7")
        #expect(stats.mostReacted?.count == 2)
        let ben = try #require(stats.people.first { $0.identifiers.contains("ben@example.com") })
        #expect(stats.stats(ben.id).laughsReceived == 1)
        #expect(stats.stats(ben.id).lovesReceived == 1)
        #expect(stats.me.reactionsGiven == 1)
        #expect(stats.renames.count == 1)

        let stories = StoryBuilder.build(from: stats)
        #expect(stories.contains { if case .intro(let i) = $0.kind { return i.isGroup } else { return false } })
        if case .summary(let s) = stories.last?.kind { #expect(s.isGroup) } else { Issue.record("summary should be last") }
    }

    @Test func rejectsNonMessagesDatabase() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("junk-\(UUID()).db").path
        var db: OpaquePointer?
        sqlite3_open(path, &db)
        sqlite3_exec(db, "CREATE TABLE foo (x INTEGER);", nil, nil, nil)
        sqlite3_close(db)
        #expect(throws: ChatDatabaseService.DatabaseError.self) { try ChatDatabaseService.validate(path: path) }
    }
}

// MARK: - Analyzer

struct AnalyzerTests {
    let stats = MessageAnalyzer(data: directMessages(), conversation: directConversation(), names: NameBook())
        .analyze(period: .allTime, relationship: .significantOther)

    @Test func countsAndSplits() {
        #expect(stats.totalMessages == 21)
        #expect(stats.me.messages == 10)
        #expect(stats.stats(1).messages == 11)
        #expect(stats.people.count == 2)
    }

    @Test func flowStats() {
        #expect(stats.me.doubleTexts == 5)
        #expect(stats.longestStreak?.days == 5)
        #expect(stats.longestSilence?.days == 20)
        #expect(stats.longestSilence?.breaker.isFromMe == false)
        #expect(stats.me.sessionsStarted == 5)
        #expect(stats.stats(1).sessionsStarted == 1)
        // Ana answers 31 min after my *first* unanswered text, not 60s after my double text.
        #expect(stats.stats(1).medianReply == 1860.0)
        #expect(stats.stats(1).medianFreshReply == 1860.0)
    }

    @Test func vocabularyKeepsSlangDropsFillers() {
        for filler in ["but", "and", "the", "because", "really", "just", "dont"] {
            #expect(!MessageAnalyzer.isInteresting(filler), "\(filler) should be filtered")
        }
        for slang in ["bro", "fr", "ngl", "lowkey", "wait", "rn"] {
            #expect(MessageAnalyzer.isInteresting(slang), "\(slang) should be kept")
        }
        #expect(!MessageAnalyzer.isInteresting("lmaooo"))
    }

    @Test func directPersonasDiffer() {
        let busier = MessageAnalyzer(data: directMessages(days: 12), conversation: directConversation(), names: NameBook())
            .analyze(period: .allTime, relationship: .friend)
        let personas = StoryBuilder.build(from: busier).compactMap { story -> String? in
            if case .persona(let p) = story.kind { return p.title } else { return nil }
        }
        #expect(personas.count == 2)
        #expect(Set(personas).count == 2)
    }

    @Test func quotesCarryExpandedContext() {
        let first = StoryBuilder.build(from: stats).compactMap { story -> QuoteStory? in
            if case .quote(let q) = story.kind { return q } else { return nil }
        }.first
        let expanded = try? #require(first?.expanded)
        #expect((expanded?.count ?? 0) > 3)
        #expect(expanded?.first?.isHighlighted == true)
    }

    @Test func textStats() {
        #expect(stats.stats(1).laughs == 10)
        #expect(stats.me.laughs == 0)
        #expect(stats.topEmojis.first?.emoji == "😂")
        #expect(stats.topEmojis.first?.count == 10)
        #expect(stats.firstILoveYou?.text == "hey stranger, I love you")
        #expect(!stats.topWords.contains { $0.word == "hahaha" || $0.word == "lol" })
    }

    @Test func directStoriesAreHeadToHead() {
        let stories = StoryBuilder.build(from: stats)
        let versusCount = stories.filter { if case .versus = $0.kind { return true } else { return false } }.count
        #expect(versusCount >= 3)
        #expect(stories.contains { if case .quote(let q) = $0.kind { return q.badge == "💘" } else { return false } })
        if case .summary = stories.last?.kind {} else { Issue.record("summary should be last") }
    }

    @Test func emptyPeriodDoesNotCrash() {
        let empty = MessageAnalyzer(data: directMessages(), conversation: directConversation(), names: NameBook())
            .analyze(period: .year(1999), relationship: nil)
        #expect(empty.totalMessages == 0)
        #expect(empty.longestStreak == nil)
        _ = StoryBuilder.build(from: empty)
    }

    @Test func emojiDetection() {
        #expect(MessageAnalyzer.emojis(in: "ok 1 # * 👍🏽 ❤️ 👨‍👩‍👧") == ["👍🏽", "❤️", "👨‍👩‍👧"])
    }
}

// MARK: - attributedBody decoding

struct DecoderTests {
    private func blob(_ text: String) -> Data {
        var bytes: [UInt8] = Array("\u{04}\u{0B}streamtyped".utf8) + [0x81, 0xE8, 0x03, 0x84, 0x01, 0x40, 0x84, 0x84, 0x84]
        bytes += Array("NSString".utf8) + [0x01, 0x94, 0x84, 0x01, 0x2B]
        let utf8 = Array(text.utf8)
        if utf8.count < 0x80 {
            bytes.append(UInt8(utf8.count))
        } else {
            bytes += [0x81, UInt8(utf8.count & 0xFF), UInt8(utf8.count >> 8)]
        }
        return Data(bytes + utf8 + [0x86, 0x84])
    }

    @Test func decodesShortAndLongBodies() {
        #expect(AttributedBodyDecoder.decode(blob("hello there 👋")) == "hello there 👋")
        let long = String(repeating: "this is a long message. ", count: 20)
        #expect(AttributedBodyDecoder.decode(blob(long)) == long)
    }
}
