import Foundation

/// Turns `ConversationStats` into an ordered Wrapped story. 1:1 chats get
/// head-to-head "versus" cards; group chats get leaderboards and superlatives.
enum StoryBuilder {
    static func build(from s: ConversationStats) -> [Story] {
        var kinds = s.isGroup ? groupStories(s) : directStories(s)
        kinds.append(.summary(summary(s)))
        return kinds.enumerated().map { i, kind in
            Story(kind: kind, paletteIndex: i, decor: i)
        }
    }

    // MARK: - 1:1

    private static func directStories(_ s: ConversationStats) -> [StoryKind] {
        let them = s.others.first ?? Person(id: 1, name: s.title, shortName: s.title, handleIDs: [], identifiers: [])
        let themName = them.shortName
        let me = s.me
        let other = s.stats(them.id)
        let relationship = s.relationship ?? .friend
        var out: [StoryKind] = []

        out.append(.intro(IntroStory(
            kicker: "Messages Wrapped",
            title: them.name,
            subtitle: periodSubtitle(s, prefix: "You & \(themName)"),
            memberNames: [],
            isGroup: false)))

        if let first = s.firstMessage, let text = first.text {
            out.append(.quote(QuoteStory(
                kicker: s.period == .allTime ? "Where it all began" : "First text of \(s.period.label)",
                headline: s.period == .allTime ? "It all started with…" : "\(s.period.label) kicked off with…",
                quote: text,
                attribution: first.isFromMe ? "You" : themName,
                dateText: Fmt.date(first.date),
                badge: nil,
                context: s.firstMessageContext.filter { $0.id != first.id }.prefix(2).map { bubble($0, s, group: false) },
                expanded: expanded(around: first, s, before: 0, after: 20))))
        }

        out.append(.bigNumber(BigNumberStory(
            kicker: "The grand total",
            lead: "You and \(themName) sent",
            value: s.totalMessages,
            valueText: Fmt.number(s.totalMessages),
            unit: "texts",
            caption: perDayCaption(s),
            footnote: s.activeDays > 0 ? "You talked on \(Fmt.plural(s.activeDays, "different day")) \(s.period.phrase)." : nil)))

        out.append(.versus(versus(
            kicker: "Who's carrying this chat?",
            headline: "Texts sent",
            me: Double(me.messages), them: Double(other.messages), themName: themName,
            format: { Fmt.number(Int($0)) },
            verdict: { winner, ratio in
                ratio < 1.1 ? "Perfectly balanced. As all things should be."
                    : "\(winner) sent \(Fmt.percent(ratio - 1)) more. Noted."
            })))

        if me.sessionsStarted + other.sessionsStarted >= 4 {
            out.append(.versus(versus(
                kicker: "Who texts first?",
                headline: "Conversations started",
                me: Double(me.sessionsStarted), them: Double(other.sessionsStarted), themName: themName,
                format: { Fmt.number(Int($0)) },
                verdict: { winner, ratio in
                    ratio < 1.15 ? "Equal effort. Healthy behavior, honestly."
                        : winner == "You" ? "You're always the one reaching out. 🫠"
                        : "\(winner) can't go long without texting you."
                })))
        }

        // Replies to a text that opened a new conversation — mid-chat ping-pong
        // makes everyone look instant, so prefer this when there's enough data.
        let useFresh = me.medianFreshReply != nil && other.medianFreshReply != nil
        if let myReply = useFresh ? me.medianFreshReply : me.medianReply,
           let theirReply = useFresh ? other.medianFreshReply : other.medianReply {
            let faster = myReply <= theirReply ? "You" : themName
            let ratio = max(myReply, theirReply) / max(min(myReply, theirReply), 1)
            func detail(_ p: PersonStats) -> String? {
                guard useFresh, let live = p.medianReply else { return nil }
                return "Mid-convo: \(Fmt.duration(live))"
            }
            out.append(.versus(VersusStory(
                kicker: "Left on read?",
                headline: useFresh ? "Median time to answer a new text" : "Median time to reply",
                left: .init(name: "You", valueText: Fmt.duration(myReply), detail: detail(me),
                            share: theirReply / (myReply + theirReply), isMe: true),
                right: .init(name: themName, valueText: Fmt.duration(theirReply), detail: detail(other),
                             share: myReply / (myReply + theirReply), isMe: false),
                verdict: ratio < 1.3 ? "Matching energy. Love to see it."
                    : "\(faster) \(faster == "You" ? "reply" : "replies") \(ratio >= 10 ? "way" : String(format: "%.0fx", ratio)) faster.")))
        }

        if me.doubleTexts + other.doubleTexts >= 5 {
            out.append(.versus(versus(
                kicker: "Double-text champion",
                headline: "Texted again before getting a reply",
                me: Double(me.doubleTexts), them: Double(other.doubleTexts), themName: themName,
                format: { Fmt.plural(Int($0), "time") },
                verdict: { winner, _ in "\(winner) double-texted the most. No shame. (Some shame.)" })))
        }

        if relationship == .significantOther, let ily = s.firstILoveYou, let text = ily.text {
            out.append(.quote(QuoteStory(
                kicker: "The big one",
                headline: "The first \u{201C}I love you\u{201D}",
                quote: text,
                attribution: ily.isFromMe ? "You said it first" : "\(themName) said it first",
                dateText: Fmt.date(ily.date),
                badge: "💘",
                context: s.firstILoveYouContext.filter { $0.id != ily.id }.map { bubble($0, s, group: false) },
                expanded: expanded(around: ily, s, before: 12, after: 12))))
        }

        if me.laughs + other.laughs >= 10 {
            out.append(.versus(versus(
                kicker: "The laugh track",
                headline: "Texts with a haha, lol, 😂 or 💀",
                me: Double(me.laughs), them: Double(other.laughs), themName: themName,
                format: { Fmt.number(Int($0)) },
                verdict: { winner, ratio in
                    ratio < 1.15 ? "You crack each other up equally."
                        : winner == "You" ? "\(themName) is funnier. Sorry, the data doesn't lie."
                        : "You're the funny one, apparently."
                })))
        }

        if me.reactionsGiven + other.reactionsGiven >= 10 {
            out.append(.versus(VersusStory(
                kicker: "Tapback tally",
                headline: "Hearts, likes & HA HAs given",
                left: side("You", Double(me.reactionsGiven), total: Double(me.reactionsGiven + other.reactionsGiven),
                           detail: me.lovesGiven > 0 ? "❤️ ×\(Fmt.number(me.lovesGiven))" : nil, isMe: true),
                right: side(themName, Double(other.reactionsGiven), total: Double(me.reactionsGiven + other.reactionsGiven),
                            detail: other.lovesGiven > 0 ? "❤️ ×\(Fmt.number(other.lovesGiven))" : nil, isMe: false),
                verdict: me.reactionsGiven >= other.reactionsGiven ? "You're their biggest fan." : "\(themName) is your biggest fan.")))
        }

        out += sharedTimeStories(s, groupName: nil)

        if !s.topEmojis.isEmpty {
            out.append(.ranking(RankingStory(
                kicker: "Your top emojis",
                headline: "Said it with emoji",
                rows: s.topEmojis.map { item in
                    let mine = me.emojiCounts[item.emoji] ?? 0
                    let theirs = other.emojiCounts[item.emoji] ?? 0
                    return .init(title: item.emoji, detail: "You \(Fmt.number(mine)) · \(themName) \(Fmt.number(theirs))", badge: item.emoji)
                },
                footnote: nil)))
        }

        if s.topWords.count >= 3 {
            var foot: [String] = []
            if let w = s.signatureWords[Person.meID] { foot.append("You can't stop saying \u{201C}\(w.word)\u{201D}") }
            if let w = s.signatureWords[them.id] { foot.append("\(themName)'s word: \u{201C}\(w.word)\u{201D}") }
            out.append(.ranking(RankingStory(
                kicker: "Your top words",
                headline: "The vocabulary of you two",
                rows: s.topWords.prefix(5).map { .init(title: $0.word, detail: Fmt.number($0.count)) },
                footnote: foot.isEmpty ? nil : foot.joined(separator: ". ") + ".")))
        }

        if let longest = s.longestMessage, let text = longest.text {
            let words = MessageAnalyzer.words(in: text).count
            out.append(.quote(QuoteStory(
                kicker: "The longest text",
                headline: longest.isFromMe ? "You wrote a whole essay" : "\(themName) wrote a whole essay",
                quote: text.count > 280 ? String(text.prefix(280)) + "…" : text,
                attribution: longest.isFromMe ? "You" : themName,
                dateText: Fmt.date(longest.date),
                badge: "\(Fmt.number(words)) words",
                context: [],
                expanded: expanded(around: longest, s, before: 8, after: 8))))
        }

        if !s.busiestDaySample.isEmpty, let day = s.busiestDay {
            out.append(.chat(ChatStory(
                kicker: "Your busiest day",
                headline: "\(Fmt.number(day.count)) texts in one day",
                subtitle: Fmt.date(day.date, style: .full),
                bubbles: s.busiestDaySample.map { bubble($0, s, group: false) },
                expanded: wholeDay(day.date, s))))
        }

        let mine = Persona.pick(for: me, in: s, name: "You")
        out.append(personaStory(mine, subject: "You", kicker: "Your texting personality"))
        if other.messages > 0 {
            let theirs = Persona.pick(for: other, in: s, name: themName, excluding: mine.title)
            out.append(personaStory(theirs, subject: themName, kicker: "\(themName)'s texting personality"))
        }
        return out
    }

    // MARK: - Group

    private static func groupStories(_ s: ConversationStats) -> [StoryKind] {
        var out: [StoryKind] = []
        let board = s.leaderboard
        let talkers = board.filter { $0.stats.messages > 0 }

        out.append(.intro(IntroStory(
            kicker: "Group Chat Wrapped",
            title: s.title,
            subtitle: periodSubtitle(s, prefix: "\(s.people.count) people"),
            memberNames: s.others.map(\.shortName),
            isGroup: true)))

        out.append(.bigNumber(BigNumberStory(
            kicker: "The grand total",
            lead: "The group chat sent",
            value: s.totalMessages,
            valueText: Fmt.number(s.totalMessages),
            unit: "texts",
            caption: perDayCaption(s),
            footnote: "Between \(s.people.count) people. Your thumbs must be exhausted.")))

        if !talkers.isEmpty {
            let myRank = (board.firstIndex { $0.person.isMe } ?? 0) + 1
            let myShare = s.totalMessages > 0 ? Double(s.me.messages) / Double(s.totalMessages) : 0
            out.append(.ranking(RankingStory(
                kicker: "Top talkers",
                headline: "Who never stops typing",
                rows: talkers.prefix(5).map { entry in
                    .init(title: entry.person.shortName,
                          detail: "\(Fmt.number(entry.stats.messages)) · \(Fmt.percent(Double(entry.stats.messages) / Double(max(s.totalMessages, 1))))",
                          isMe: entry.person.isMe)
                },
                footnote: "You're #\(myRank) of \(s.people.count) with \(Fmt.percent(myShare)) of the chat.")))
        }

        if let top = s.mostReacted, top.count >= 2, let text = top.message.text {
            out.append(.quote(QuoteStory(
                kicker: "Text of the year",
                headline: "The text that won the chat",
                quote: text,
                attribution: name(of: top.message, s),
                dateText: Fmt.date(top.message.date),
                badge: reactionBadge(top),
                context: [],
                expanded: expanded(around: top.message, s, before: 10, after: 10))))
        }

        if let funny = s.funniest, funny.laughs >= 2, funny.message.id != s.mostReacted?.message.id,
           let text = funny.message.text {
            out.append(.quote(QuoteStory(
                kicker: "Funniest text",
                headline: "The one that broke the chat",
                quote: text,
                attribution: name(of: funny.message, s),
                dateText: Fmt.date(funny.message.date),
                badge: "😂 ×\(funny.laughs)",
                context: [],
                expanded: expanded(around: funny.message, s, before: 10, after: 10))))
        }

        let awards = groupAwards(s)
        if !awards.isEmpty {
            let first = Array(awards.prefix(4))
            out.append(.awards(AwardsStory(kicker: "The superlatives", headline: "And the award goes to…", awards: first)))
            if awards.count > 4 {
                out.append(.awards(AwardsStory(kicker: "More superlatives", headline: "Honorable mentions", awards: Array(awards.dropFirst(4).prefix(4)))))
            }
        }

        var usedWords = Set<String>()
        let sayings = s.people.compactMap { p -> RankingStory.Row? in
            guard let w = s.signatureWords[p.id], usedWords.insert(w.word).inserted else { return nil }
            return .init(title: "\u{201C}\(w.word)\u{201D}", detail: "\(p.shortName) · \(Fmt.plural(w.count, "time"))", isMe: p.isMe)
        }
        if sayings.count >= 2 {
            out.append(.ranking(RankingStory(
                kicker: "Catchphrases",
                headline: "Most likely to say…",
                rows: Array(sayings.prefix(5)),
                footnote: nil)))
        }

        if !s.topEmojis.isEmpty {
            out.append(.ranking(RankingStory(
                kicker: "The chat's top emojis",
                headline: "Said it with emoji",
                rows: s.topEmojis.map { item in
                    let fan = s.people.max { (s.stats($0.id).emojiCounts[item.emoji] ?? 0) < (s.stats($1.id).emojiCounts[item.emoji] ?? 0) }
                    return .init(title: item.emoji, detail: "\(Fmt.number(item.count)) · mostly \(fan?.shortName ?? "everyone")", badge: item.emoji)
                },
                footnote: nil)))
        }

        if let spammer = talkers.max(by: { $0.stats.longestRun < $1.stats.longestRun }), spammer.stats.longestRun >= 6 {
            out.append(.bigNumber(BigNumberStory(
                kicker: "Rapid fire",
                lead: "\(spammer.person.isMe ? "You" : spammer.person.shortName) once sent",
                value: spammer.stats.longestRun,
                valueText: Fmt.number(spammer.stats.longestRun),
                unit: "texts in a row",
                caption: "No replies. Just vibes.",
                footnote: spammer.stats.longestRunDate.map { Fmt.date($0) })))
        }

        out += sharedTimeStories(s, groupName: s.title)

        if !s.renames.isEmpty {
            let latestFirst = s.renames.reversed()
            out.append(.ranking(RankingStory(
                kicker: "Identity crisis",
                headline: "The chat formerly known as…",
                rows: latestFirst.prefix(5).map { r in
                    .init(title: r.name, detail: "\(renamer(r, s)) · \(Fmt.date(r.date, style: .medium))",
                          isMe: r.isFromMe)
                },
                footnote: "\(Fmt.plural(s.renames.count, "name change")) \(s.period.phrase).")))
        }

        if !s.busiestDaySample.isEmpty, let day = s.busiestDay {
            out.append(.chat(ChatStory(
                kicker: "The busiest day",
                headline: "\(Fmt.number(day.count)) texts in one day",
                subtitle: Fmt.date(day.date, style: .full),
                bubbles: s.busiestDaySample.map { bubble($0, s, group: true) },
                expanded: wholeDay(day.date, s))))
        }

        out.append(personaStory(for: Person.me(), in: s, kicker: "Your role in the group"))
        return out
    }

    private static func groupAwards(_ s: ConversationStats) -> [AwardsStory.Award] {
        let eligible = s.people.filter { s.stats($0.id).messages >= 15 }
        var awards: [AwardsStory.Award] = []

        func award(_ emoji: String, _ title: String, _ people: [Person], minimum: Double = 0.0001,
                   score: (PersonStats) -> Double, detail: (PersonStats) -> String) {
            guard let best = people.max(by: { score(s.stats($0.id)) < score(s.stats($1.id)) }) else { return }
            let st = s.stats(best.id)
            guard score(st) >= minimum else { return }
            awards.append(.init(emoji: emoji, title: title, winner: best.isMe ? "You" : best.shortName,
                                detail: detail(st), isMe: best.isMe))
        }

        award("🔥", "The Instigator", s.people, minimum: 3, score: { Double($0.sessionsStarted) },
              detail: { "Revived the chat \(Fmt.plural($0.sessionsStarted, "time"))" })
        award("🎭", "Class Clown", s.people, minimum: 2, score: { Double($0.laughsReceived) },
              detail: { "Got \(Fmt.number($0.laughsReceived)) Haha tapbacks" })
        award("📣", "Hype Machine", s.people, minimum: 5, score: { Double($0.reactionsGiven) },
              detail: { "Left \(Fmt.number($0.reactionsGiven)) tapbacks" })
        award("🦉", "Night Owl", eligible, minimum: 0.03,
              score: { Double($0.lateNight) / Double(max($0.messages, 1)) },
              detail: { "\(Fmt.percent(Double($0.lateNight) / Double(max($0.messages, 1)))) of texts after midnight" })
        award("🏎️", "Speed Demon", eligible.filter { s.stats($0.id).medianReply != nil },
              score: { 1 / max($0.medianReply ?? .infinity, 1) },
              detail: { "Median reply: \(Fmt.duration($0.medianReply ?? 0))" })
        award("🧢", "Slang Lord", eligible, minimum: 0.1,
              score: { Double($0.slang) / Double(max($0.textMessages, 1)) },
              detail: { "\(Fmt.number($0.slang)) bros, frs & ngls" })
        award("📲", "Double Texter", s.people, minimum: 5, score: { Double($0.doubleTexts) },
              detail: { "Double-texted \(Fmt.plural($0.doubleTexts, "time"))" })
        award("📸", "The Photographer", s.people, minimum: 3, score: { Double($0.attachments) },
              detail: { "Shared \(Fmt.plural($0.attachments, "photo or file", "photos & files"))" })
        award("📜", "The Novelist", eligible, minimum: 1,
              score: { $0.averageWords }, detail: { String(format: "%.1f words per text", $0.averageWords) })
        award("❓", "The Interviewer", eligible, minimum: 5, score: { Double($0.questions) },
              detail: { "Asked \(Fmt.plural($0.questions, "question"))" })

        if s.people.count >= 3, let lurker = s.leaderboard.last(where: { !$0.person.isMe }),
           lurker.stats.messages < (s.leaderboard.first?.stats.messages ?? 0) / 4 {
            awards.append(.init(emoji: "👻", title: "The Lurker", winner: lurker.person.shortName,
                                detail: lurker.stats.messages == 0 ? "Zero texts. Read every single one."
                                    : "Only \(Fmt.plural(lurker.stats.messages, "text")). We see you 👀",
                                isMe: false))
        }
        return awards
    }

    // MARK: - Shared (time-based)

    private static func sharedTimeStories(_ s: ConversationStats, groupName: String?) -> [StoryKind] {
        var out: [StoryKind] = []
        let who = groupName == nil ? "You two" : "The chat"

        if s.totalMessages >= 20, let peak = s.hours.indices.max(by: { s.hours[$0] < s.hours[$1] }) {
            let lateNight = s.hours[0..<4].reduce(0, +)
            let mood: String
            switch peak {
            case 0..<4: mood = "\(who) come alive after midnight. 🌙"
            case 4..<9: mood = "Early risers. Respect."
            case 9..<17: mood = "Texting on the clock. We won't tell."
            case 17..<21: mood = "Prime time after work."
            default: mood = "Peak hours: late night."
            }
            out.append(.clock(ClockStory(
                kicker: "Peak hour",
                headline: mood,
                hours: s.hours,
                peakHour: peak,
                caption: lateNight > 0 ? "\(Fmt.plural(lateNight, "text")) sent between midnight and 4AM." : nil)))
        }

        if let streak = s.longestStreak, streak.days >= 3 {
            out.append(.bigNumber(BigNumberStory(
                kicker: "Longest streak",
                lead: "\(who) texted",
                value: streak.days,
                valueText: Fmt.number(streak.days),
                unit: "days in a row",
                caption: "\(Fmt.date(streak.start, style: .medium)) – \(Fmt.date(streak.end, style: .medium))",
                footnote: streak.days >= 30 ? "Snapchat streaks could never." : nil)))
        }

        if let month = s.topMonth, s.period == .allTime || s.totalMessages >= 200 {
            out.append(.bigNumber(BigNumberStory(
                kicker: "Your era",
                lead: "Peak chat energy hit in",
                value: nil,
                valueText: Fmt.format(month.date, "MMM yyyy"),
                unit: "\(Fmt.number(month.count)) texts that month",
                caption: nil,
                footnote: nil)))
        }

        if let silence = s.longestSilence, silence.days >= 7 {
            let breaker = name(of: silence.breaker, s)
            let preview = silence.breaker.text.map { $0.count > 80 ? String($0.prefix(80)) + "…" : $0 }
            out.append(.bigNumber(BigNumberStory(
                kicker: "The great silence",
                lead: "\(who) went",
                value: silence.days,
                valueText: Fmt.number(silence.days),
                unit: "days without a text",
                caption: preview.map { "\(breaker) broke it with: \u{201C}\($0)\u{201D}" } ?? "\(breaker) broke the silence.",
                footnote: "\(Fmt.date(silence.from, style: .medium)) – \(Fmt.date(silence.to, style: .medium))")))
        }
        return out
    }

    // MARK: - Summary

    private static func summary(_ s: ConversationStats) -> SummaryStory {
        let persona = Persona.pick(for: s.me, in: s, name: "You")
        var stats: [SummaryStory.Stat] = [.init(label: "Texts", value: Fmt.number(s.totalMessages))]
        if let streak = s.longestStreak { stats.append(.init(label: "Best streak", value: Fmt.plural(streak.days, "day"))) }
        if let peak = s.hours.indices.max(by: { s.hours[$0] < s.hours[$1] }), s.totalMessages > 0 {
            stats.append(.init(label: "Peak hour", value: Fmt.hour(peak)))
        }
        if s.isGroup {
            let rank = (s.leaderboard.firstIndex { $0.person.isMe } ?? 0) + 1
            stats.append(.init(label: "Your rank", value: "#\(rank) of \(s.people.count)"))
        } else if let reply = s.me.medianFreshReply ?? s.me.medianReply {
            stats.append(.init(label: "Your reply time", value: Fmt.duration(reply)))
        }

        let list: [String] = s.isGroup
            ? s.leaderboard.filter { $0.stats.messages > 0 }.prefix(5).map { $0.person.isMe ? "You" : $0.person.shortName }
            : s.topWords.prefix(5).map(\.word)

        return SummaryStory(
            title: s.title,
            period: s.period.label,
            isGroup: s.isGroup,
            topList: list,
            topListTitle: s.isGroup ? "Top Talkers" : "Top Words",
            stats: Array(stats.prefix(4)),
            personaTitle: persona.title,
            personaEmoji: persona.emoji,
            topEmoji: s.topEmojis.first?.emoji)
    }

    // MARK: - Helpers

    private static func personaStory(for person: Person, in s: ConversationStats, kicker: String) -> StoryKind {
        let display = person.isMe ? "You" : person.shortName
        return personaStory(Persona.pick(for: s.stats(person.id), in: s, name: display), subject: display, kicker: kicker)
    }

    private static func personaStory(_ p: Persona, subject: String, kicker: String) -> StoryKind {
        .persona(PersonaStory(kicker: kicker, subject: subject, title: p.title,
                              emoji: p.emoji, blurb: p.blurb, traits: p.traits))
    }

    private static func expanded(around message: ChatMessage, _ s: ConversationStats, before: Int, after: Int) -> [Bubble] {
        s.context(around: message, before: before, after: after).map { m in
            var b = bubble(m, s, group: s.isGroup)
            b.isHighlighted = m.id == message.id
            b.date = m.date
            return b
        }
    }

    private static func wholeDay(_ day: Date, _ s: ConversationStats) -> [Bubble] {
        s.messages.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
            .prefix(250)
            .map { m in
                var b = bubble(m, s, group: s.isGroup)
                b.date = m.date
                return b
            }
    }

    private static func versus(kicker: String, headline: String, me: Double, them: Double, themName: String,
                               format: (Double) -> String,
                               verdict: (_ winner: String, _ ratio: Double) -> String) -> VersusStory {
        let total = me + them
        let winner = me >= them ? "You" : themName
        let ratio = max(me, them) / max(min(me, them), 1)
        return VersusStory(
            kicker: kicker, headline: headline,
            left: side("You", me, total: total, valueText: format(me), isMe: true),
            right: side(themName, them, total: total, valueText: format(them), isMe: false),
            verdict: total > 0 ? verdict(winner, ratio) : nil)
    }

    private static func side(_ name: String, _ value: Double, total: Double, valueText: String? = nil,
                             detail: String? = nil, isMe: Bool) -> VersusStory.Side {
        .init(name: name, valueText: valueText ?? Fmt.number(Int(value)), detail: detail,
              share: total > 0 ? value / total : 0.5, isMe: isMe)
    }

    private static func periodSubtitle(_ s: ConversationStats, prefix: String) -> String {
        switch s.period {
        case .year(let y): return "\(prefix) · your \(y) in texts"
        case .allTime:
            if let first = s.firstDate { return "\(prefix) · since \(Fmt.format(first, "MMM yyyy"))" }
            return prefix
        }
    }

    private static func perDayCaption(_ s: ConversationStats) -> String? {
        guard let first = s.firstDate, let last = s.lastDate else { return nil }
        let days = max(1, Calendar.current.dateComponents([.day], from: first, to: last).day ?? 1)
        let perDay = Double(s.totalMessages) / Double(days)
        if perDay >= 1 { return "That's about \(Fmt.number(Int(perDay.rounded()))) a day." }
        return "That's about \(Fmt.number(Int((perDay * 7).rounded()))) a week."
    }

    private static func name(of message: ChatMessage, _ s: ConversationStats) -> String {
        if message.isFromMe { return "You" }
        if !s.isGroup { return s.others.first?.shortName ?? "Them" }
        return s.people.first { $0.handleIDs.contains(message.handleID) }?.shortName ?? "Someone"
    }

    private static func renamer(_ r: GroupRename, _ s: ConversationStats) -> String {
        if r.isFromMe { return "You" }
        return s.people.first { $0.handleIDs.contains(r.handleID) }?.shortName ?? "Someone"
    }

    private static func bubble(_ m: ChatMessage, _ s: ConversationStats, group: Bool) -> Bubble {
        Bubble(text: m.text ?? (m.hasAttachment ? "📎 Attachment" : "…"), sender: group && !m.isFromMe ? name(of: m, s) : nil, isMe: m.isFromMe)
    }

    private static func reactionBadge(_ r: ConversationStats.Reacted) -> String {
        var parts: [String] = []
        if r.loves > 0 { parts.append("❤️ \(r.loves)") }
        if r.laughs > 0 { parts.append("😂 \(r.laughs)") }
        let other = r.count - r.loves - r.laughs
        if other > 0 { parts.append("+\(other)") }
        return parts.joined(separator: "  ")
    }
}
