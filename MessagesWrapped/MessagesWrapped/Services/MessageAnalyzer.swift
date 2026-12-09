import Foundation

// MARK: - Results

struct PersonStats {
    var messages = 0
    var textMessages = 0
    var wordTotal = 0
    var questions = 0
    var laughs = 0
    var emojiTotal = 0
    var attachments = 0
    var lateNight = 0          // 12am–4am
    var earlyMorning = 0       // 5am–8am
    var sessionsStarted = 0
    var doubleTexts = 0
    var runs = 0
    var longestRun = 0
    var longestRunDate: Date?
    var replyTimes: [TimeInterval] = []
    var reactionsGiven = 0
    var reactionsReceived = 0
    var laughsReceived = 0
    var lovesGiven = 0
    var lovesReceived = 0
    var emojiCounts: [String: Int] = [:]
    var wordCounts: [String: Int] = [:]

    var averageWords: Double { textMessages > 0 ? Double(wordTotal) / Double(textMessages) : 0 }

    var medianReply: TimeInterval? {
        guard replyTimes.count >= 3 else { return nil }
        let sorted = replyTimes.sorted()
        return sorted[sorted.count / 2]
    }

    var topEmojis: [(emoji: String, count: Int)] {
        emojiCounts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(5).map { ($0.key, $0.value) }
    }
}

struct ConversationStats {
    struct DayCount { let date: Date; let count: Int }
    struct Streak { let days: Int; let start: Date; let end: Date }
    struct Silence { let days: Int; let from: Date; let to: Date; let breaker: ChatMessage }
    struct Reacted { let message: ChatMessage; let count: Int; let laughs: Int; let loves: Int }

    let isGroup: Bool
    let title: String
    let period: AnalysisPeriod
    let relationship: RelationshipType?
    /// Index 0 is always "me". Only people with at least one message or
    /// reaction in the period are included (plus current members).
    let people: [Person]
    let perPerson: [Int: PersonStats]

    let totalMessages: Int
    let firstDate: Date?
    let lastDate: Date?
    let activeDays: Int
    let totalSessions: Int

    let firstMessage: ChatMessage?
    let firstMessageContext: [ChatMessage]
    let firstILoveYou: ChatMessage?
    let firstILoveYouContext: [ChatMessage]
    let longestMessage: ChatMessage?

    let busiestDay: DayCount?
    let busiestDaySample: [ChatMessage]
    let topMonth: DayCount?
    let hours: [Int]
    let longestStreak: Streak?
    let longestSilence: Silence?
    let mostReacted: Reacted?
    let funniest: Reacted?

    let topEmojis: [(emoji: String, count: Int)]
    let topWords: [(word: String, count: Int)]
    let signatureWords: [Int: (word: String, count: Int)]
    let renames: [GroupRename]

    func person(_ id: Int) -> Person? { people.first { $0.id == id } }
    func stats(_ id: Int) -> PersonStats { perPerson[id] ?? PersonStats() }
    var me: PersonStats { stats(Person.meID) }
    var others: [Person] { people.filter { !$0.isMe } }

    /// People ordered by message count, most first.
    var leaderboard: [(person: Person, stats: PersonStats)] {
        people.map { ($0, stats($0.id)) }
            .sorted { $0.stats.messages != $1.stats.messages ? $0.stats.messages > $1.stats.messages : $0.person.id < $1.person.id }
    }
}

// MARK: - Analyzer

final class MessageAnalyzer {
    private let calendar: Calendar
    private let data: ConversationData
    private let conversation: Conversation
    private let names: NameBook

    static let sessionGap: TimeInterval = 4 * 3600
    static let replyWindow: TimeInterval = 12 * 3600
    static let doubleTextGap: TimeInterval = 15 * 60
    static let runGap: TimeInterval = 15 * 60

    init(data: ConversationData, conversation: Conversation, names: NameBook, calendar: Calendar = .current) {
        self.data = data
        self.conversation = conversation
        self.names = names
        self.calendar = calendar
    }

    // MARK: Text helpers

    private static let laughRegex = try! NSRegularExpression(
        pattern: #"(\b(a?h[ah]{3,}|lo+l+|lmf?ao+|rofl|hehe+|i'?m (dead|crying)|dying)\b|😂|🤣|💀|😭)"#,
        options: [.caseInsensitive])
    private static let loveRegex = try! NSRegularExpression(
        pattern: #"\b(i\s+love\s+(you|u)|love\s+(you|u|ya)|ily)\b"#, options: [.caseInsensitive])
    private static let textTapbackRegex = try! NSRegularExpression(
        pattern: #"^(Loved|Liked|Disliked|Laughed at|Emphasized|Questioned|Reacted .{1,8} to) [“"]"#)
    private static let urlRegex = try! NSRegularExpression(pattern: #"https?://\S+|www\.\S+"#, options: [.caseInsensitive])

    static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func isEmoji(_ char: Character) -> Bool {
        guard let first = char.unicodeScalars.first else { return false }
        if first.properties.isEmojiPresentation { return true }
        // Text-default emoji with a variation selector / ZWJ sequence (but not "1", "#", "*").
        return first.properties.isEmoji && char.unicodeScalars.count > 1 && first.value > 0x238C
    }

    static func emojis(in text: String) -> [String] {
        text.compactMap { isEmoji($0) ? String($0) : nil }
    }

    static func words(in text: String) -> [String] {
        let stripped = urlRegex.stringByReplacingMatches(
            in: text, range: NSRange(text.startIndex..., in: text), withTemplate: " ")
        return stripped.lowercased()
            .split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" })
            .map { $0.replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "’", with: "") }
            .filter { !$0.isEmpty }
    }

    static func isMeaningful(_ text: String?) -> Bool {
        guard let text else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 1 else { return false }
        return trimmed.contains { $0.isLetter || isEmoji($0) }
    }

    // MARK: People

    /// Builds the full list of people (me + members + anyone who has since left)
    /// and a map from handle ROWID -> person id.
    private func resolvePeople(messages: [ChatMessage], reactions: [Reaction]) -> (people: [Person], handleMap: [Int64: Int]) {
        var people: [Person] = [Person.me()] + conversation.members
        var map: [Int64: Int] = [:]
        for person in conversation.members {
            for handle in person.handleIDs { map[handle] = person.id }
        }

        let seenHandles = Set(messages.map(\.handleID) + reactions.map(\.handleID)).subtracting([0])
        let unknown = seenHandles.subtracting(map.keys).sorted()

        if !conversation.isGroup {
            // 1:1 — every incoming message is from the other person.
            let otherID = conversation.members.first?.id ?? 1
            for handle in unknown { map[handle] = otherID }
        } else if !unknown.isEmpty {
            let handles = unknown.map { (id: $0, identifier: data.handleIdentifiers[$0] ?? "Former member") }
            let nextID = (people.map(\.id).max() ?? 0) + 1
            let extra = ConversationBuilder.makePeople(from: handles, names: names, startingID: nextID)
            for person in extra {
                for handle in person.handleIDs { map[handle] = person.id }
            }
            people += extra
            var others = Array(people.dropFirst())
            ConversationBuilder.disambiguateShortNames(&others)
            people = [people[0]] + others
        }
        return (people, map)
    }

    // MARK: Analyze

    func analyze(period: AnalysisPeriod, relationship: RelationshipType?) -> ConversationStats {
        let messages = data.messages.filter { msg in
            guard period.contains(msg.date, calendar: calendar) else { return false }
            if let text = msg.text, Self.matches(Self.textTapbackRegex, text) { return false }
            return true
        }
        let reactions = data.reactions.filter { period.contains($0.date, calendar: calendar) }
        let renames = data.renames.filter { period.contains($0.date, calendar: calendar) }

        let (allPeople, handleMap) = resolvePeople(messages: messages, reactions: reactions)
        let unknownID = -1
        func sender(_ msg: ChatMessage) -> Int {
            msg.isFromMe ? Person.meID : (handleMap[msg.handleID] ?? (conversation.isGroup ? unknownID : 1))
        }
        func reactor(_ r: Reaction) -> Int {
            r.isFromMe ? Person.meID : (handleMap[r.handleID] ?? (conversation.isGroup ? unknownID : 1))
        }

        var per: [Int: PersonStats] = [:]
        var hours = [Int](repeating: 0, count: 24)
        var dayBuckets: [Date: [ChatMessage]] = [:]
        var monthCounts: [Date: Int] = [:]
        var globalEmoji: [String: Int] = [:]
        var globalWords: [String: Int] = [:]
        var sessions = 0
        var longestSilence: ConversationStats.Silence?

        var prev: ChatMessage?
        var prevSender = Int.min
        var currentRun = 0

        for msg in messages {
            let who = sender(msg)
            var s = per[who] ?? PersonStats()
            s.messages += 1
            if msg.hasAttachment { s.attachments += 1 }

            let hour = calendar.component(.hour, from: msg.date)
            hours[hour] += 1
            if hour < 4 { s.lateNight += 1 }
            if (5..<8).contains(hour) { s.earlyMorning += 1 }

            let day = calendar.startOfDay(for: msg.date)
            dayBuckets[day, default: []].append(msg)
            if let month = calendar.date(from: calendar.dateComponents([.year, .month], from: msg.date)) {
                monthCounts[month, default: 0] += 1
            }

            if let text = msg.text {
                s.textMessages += 1
                let words = Self.words(in: text)
                s.wordTotal += words.count
                if text.contains("?") { s.questions += 1 }
                if Self.matches(Self.laughRegex, text) { s.laughs += 1 }
                for emoji in Self.emojis(in: text) {
                    s.emojiTotal += 1
                    s.emojiCounts[emoji, default: 0] += 1
                    globalEmoji[emoji, default: 0] += 1
                }
                for word in words where word.count > 2 && !StopWords.all.contains(word) && !Self.isLaughWord(word) {
                    s.wordCounts[word, default: 0] += 1
                    globalWords[word, default: 0] += 1
                }
            }

            // Flow: sessions, replies, double texts, runs
            if let prev {
                let gap = msg.date.timeIntervalSince(prev.date)
                if gap > Self.sessionGap {
                    sessions += 1
                    s.sessionsStarted += 1
                    let days = Int(gap / 86400)
                    if days >= 2, days > (longestSilence?.days ?? 0) {
                        longestSilence = .init(days: days, from: prev.date, to: msg.date, breaker: msg)
                    }
                }
                if who != prevSender {
                    if gap >= 0, gap <= Self.replyWindow { s.replyTimes.append(gap) }
                    if currentRun > 0 { closeRun(&per, who: prevSender, length: currentRun, date: prev.date) }
                    currentRun = 1
                    s.runs += 1
                } else {
                    if gap >= Self.doubleTextGap && gap <= 2 * 86400 { s.doubleTexts += 1 }
                    if gap > Self.runGap {
                        per[who] = s
                        closeRun(&per, who: who, length: currentRun, date: prev.date)
                        s = per[who]!
                        currentRun = 1
                        s.runs += 1
                    } else {
                        currentRun += 1
                    }
                }
            } else {
                sessions = 1
                s.sessionsStarted += 1
                currentRun = 1
                s.runs += 1
            }

            per[who] = s
            prev = msg
            prevSender = who
        }
        if let prev, currentRun > 0 { closeRun(&per, who: prevSender, length: currentRun, date: prev.date) }

        // Reactions
        let byGUID = Dictionary(messages.map { ($0.guid, $0) }, uniquingKeysWith: { a, _ in a })
        var reactedCounts: [String: (total: Int, laughs: Int, loves: Int)] = [:]
        for r in reactions {
            let giver = reactor(r)
            per[giver, default: PersonStats()].reactionsGiven += 1
            if r.kind == .love { per[giver, default: PersonStats()].lovesGiven += 1 }
            guard let target = byGUID[r.targetGUID] else { continue }
            let receiver = sender(target)
            guard receiver != giver else { continue }
            per[receiver, default: PersonStats()].reactionsReceived += 1
            if r.kind == .laugh { per[receiver, default: PersonStats()].laughsReceived += 1 }
            if r.kind == .love { per[receiver, default: PersonStats()].lovesReceived += 1 }
            var c = reactedCounts[r.targetGUID] ?? (0, 0, 0)
            c.total += 1
            if r.kind == .laugh { c.laughs += 1 }
            if r.kind == .love { c.loves += 1 }
            reactedCounts[r.targetGUID] = c
        }
        let reactedWithText = reactedCounts.compactMap { guid, c -> ConversationStats.Reacted? in
            guard let msg = byGUID[guid], Self.isMeaningful(msg.text) else { return nil }
            return .init(message: msg, count: c.total, laughs: c.laughs, loves: c.loves)
        }
        let mostReacted = reactedWithText.max { ($0.count, $0.loves, $1.message.date) < ($1.count, $1.loves, $0.message.date) }
        let funniest = reactedWithText.filter { $0.laughs > 0 }
            .max { ($0.laughs, $1.message.date) < ($1.laughs, $0.message.date) }

        // People who actually appear
        let activeIDs = Set(per.keys)
        var people = allPeople.filter { $0.isMe || activeIDs.contains($0.id) || conversation.members.contains($0) }
        if activeIDs.contains(unknownID) {
            people.append(Person(id: unknownID, name: "Someone", shortName: "Someone", handleIDs: [], identifiers: []))
        }

        // Days, streaks, busiest
        let sortedDays = dayBuckets.keys.sorted()
        let busiest = dayBuckets.max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }
        let topMonth = monthCounts.max { ($0.value, $1.key) < ($1.value, $0.key) }

        let meaningful = messages.filter { Self.isMeaningful($0.text) }
        let firstMessage = meaningful.first
        let firstILY = (period == .allTime || relationship == .significantOther)
            ? meaningful.first { $0.text.map { $0.count < 400 && Self.matches(Self.loveRegex, $0) } ?? false }
            : nil
        let longest = meaningful.filter { ($0.text?.count ?? 0) > 40 }
            .max { ($0.text?.count ?? 0) < ($1.text?.count ?? 0) }

        return ConversationStats(
            isGroup: conversation.isGroup,
            title: conversation.displayName,
            period: period,
            relationship: relationship,
            people: people,
            perPerson: per,
            totalMessages: messages.count,
            firstDate: messages.first?.date,
            lastDate: messages.last?.date,
            activeDays: sortedDays.count,
            totalSessions: sessions,
            firstMessage: firstMessage,
            firstMessageContext: firstMessage.map { context(around: $0, in: meaningful, before: 0, after: 3) } ?? [],
            firstILoveYou: firstILY,
            firstILoveYouContext: firstILY.map { context(around: $0, in: meaningful, before: 2, after: 1) } ?? [],
            longestMessage: longest,
            busiestDay: busiest.map { .init(date: $0.key, count: $0.value.count) },
            busiestDaySample: busiest.map { sample(from: $0.value) } ?? [],
            topMonth: topMonth.map { .init(date: $0.key, count: $0.value) },
            hours: hours,
            longestStreak: streak(in: sortedDays),
            longestSilence: longestSilence,
            mostReacted: mostReacted,
            funniest: funniest,
            topEmojis: globalEmoji.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
                .prefix(5).map { ($0.key, $0.value) },
            topWords: globalWords.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
                .prefix(10).map { ($0.key, $0.value) },
            signatureWords: signatureWords(per: per, global: globalWords),
            renames: renames
        )
    }

    private func closeRun(_ per: inout [Int: PersonStats], who: Int, length: Int, date: Date) {
        guard length > (per[who]?.longestRun ?? 0) else { return }
        per[who, default: PersonStats()].longestRun = length
        per[who, default: PersonStats()].longestRunDate = date
    }

    private static func isLaughWord(_ word: String) -> Bool {
        let letters = Set(word)
        return letters.isSubset(of: ["h", "a"]) || letters.isSubset(of: ["l", "o"]) || word.hasPrefix("lmao")
            || letters.isSubset(of: ["h", "e"])
    }

    private func streak(in days: [Date]) -> ConversationStats.Streak? {
        guard var start = days.first else { return nil }
        var best = ConversationStats.Streak(days: 1, start: start, end: start)
        var length = 1
        for i in days.indices.dropFirst() {
            if let next = calendar.date(byAdding: .day, value: 1, to: days[i - 1]),
               calendar.isDate(next, inSameDayAs: days[i]) {
                length += 1
            } else {
                length = 1
                start = days[i]
            }
            if length > best.days { best = .init(days: length, start: start, end: days[i]) }
        }
        return best
    }

    private func context(around target: ChatMessage, in messages: [ChatMessage], before: Int, after: Int) -> [ChatMessage] {
        guard let i = messages.firstIndex(where: { $0.id == target.id }) else { return [] }
        let lo = max(0, i - before)
        let hi = min(messages.count - 1, i + after)
        return Array(messages[lo...hi])
    }

    private func sample(from day: [ChatMessage]) -> [ChatMessage] {
        let texts = day.filter { Self.isMeaningful($0.text) && ($0.text?.count ?? 0) <= 160 }
        guard texts.count > 6 else { return texts }
        let start = max(0, texts.count / 2 - 3)
        return Array(texts[start..<min(texts.count, start + 6)])
    }

    /// The word each person over-uses the most relative to everyone else.
    private func signatureWords(per: [Int: PersonStats], global: [String: Int]) -> [Int: (word: String, count: Int)] {
        let globalTotal = Double(global.values.reduce(0, +))
        var result: [Int: (word: String, count: Int)] = [:]
        for (id, s) in per where s.textMessages >= 20 {
            let mine = Double(s.wordCounts.values.reduce(0, +))
            let rest = globalTotal - mine
            guard mine > 0 else { continue }
            var best: (word: String, count: Int, score: Double)?
            for (word, count) in s.wordCounts where count >= 3 {
                let others = Double((global[word] ?? 0) - count)
                let lift = (Double(count) / mine) / ((others + 1) / max(rest, 1))
                let score = lift * log(Double(count) + 1)
                if score > (best?.score ?? 0) { best = (word, count, score) }
            }
            if let best { result[id] = (best.word, best.count) }
        }
        return result
    }
}

enum StopWords {
    static let all: Set<String> = [
        "the", "and", "for", "not", "with", "from", "that", "this", "was", "are", "have", "has", "had",
        "does", "did", "will", "would", "could", "should", "may", "might", "you", "she", "they", "your",
        "its", "our", "their", "him", "her", "them", "his", "mine", "yours", "ours", "who", "whom",
        "whose", "which", "what", "when", "where", "how", "why", "all", "each", "every", "both", "few",
        "more", "most", "other", "some", "such", "these", "those", "any", "own", "same", "nor", "too",
        "very", "can", "just", "than", "then", "also", "about", "out", "into", "through", "during",
        "before", "after", "been", "being", "were", "here", "there", "yeah", "yes", "yea", "yep", "nah",
        "nope", "okay", "like", "get", "got", "going", "know", "think", "want", "need", "see", "come",
        "make", "take", "give", "tell", "say", "said", "says", "told", "ask", "put", "try", "call",
        "keep", "let", "set", "seem", "help", "show", "turn", "move", "use", "used", "find", "run",
        "work", "feel", "felt", "look", "leave", "left", "hear", "heard", "lose", "lost", "pay", "meet",
        "met", "bring", "brought", "hold", "write", "read", "stand", "sit", "send", "sent", "start",
        "stop", "good", "right", "well", "back", "still", "much", "even", "new", "old", "big", "long",
        "great", "little", "real", "best", "better", "sure", "enough", "only", "already", "always",
        "never", "ever", "often", "maybe", "probably", "actually", "really", "pretty", "quite", "rather",
        "almost", "one", "two", "three", "four", "five", "first", "last", "omg", "smh", "gonna", "gotta",
        "wanna", "kinda", "sorta", "tho", "though", "cause", "because", "literally", "basically",
        "honestly", "ive", "ill", "dont", "didnt", "doesnt", "cant", "wont", "wouldnt", "shouldnt",
        "couldnt", "isnt", "wasnt", "arent", "werent", "havent", "hasnt", "hadnt", "thats", "theres",
        "heres", "whats", "lets", "youre", "theyre", "youll", "theyll", "youve", "theyve", "aint",
        "thing", "things", "stuff", "way", "day", "time", "lot", "something", "anything", "everything",
        "nothing", "someone", "anyone", "everyone", "people", "place", "part", "point", "kind", "type",
        "bit", "now", "today", "tonight", "tomorrow", "yesterday", "again", "away", "down", "else",
        "off", "over", "around", "between", "along", "since", "until", "while", "yet", "however",
        "although", "either", "neither", "whether", "done", "doing", "getting", "coming", "making",
        "taking", "looking", "thought", "thinking", "knowing", "known", "mean", "means", "meant",
        "its", "im", "id", "hes", "shes", "were", "wed", "theyd", "youd", "ok", "lol", "haha", "one",
        "too", "did", "went", "go", "goes", "gets", "made", "much", "many", "any", "lmk", "rn", "idk",
        "the", "image", "attachment", "yup", "hey", "hii", "hiii"
    ]
}
