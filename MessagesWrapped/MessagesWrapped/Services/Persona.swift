import Foundation

/// A Wrapped-style "texting personality", picked from a person's stats.
struct Persona {
    let title: String
    let emoji: String
    let blurb: String
    let traits: [String]

    /// Picks the persona this person stands out at most. `excluding` lets a
    /// 1:1 chat avoid giving both people the same title.
    static func pick(for stats: PersonStats, in convo: ConversationStats, name: String,
                     excluding: String? = nil) -> Persona {
        let traits = Persona.makeTraits(for: stats, convo: convo)
        guard stats.messages >= 20 else {
            return Persona(title: "The Mystery", emoji: "🕵️",
                           blurb: "\(name) barely said a word. Iconic, honestly.", traits: traits)
        }

        let ranked = scores(for: stats, in: convo)
            .filter { $0.1 >= 1 }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
        let kind = ranked.first { $0.persona(name: name, traits: []).title != excluding } ?? .steady
        return kind.persona(name: name, traits: traits)
    }

    /// Each score is ~1 when the trait is clearly above normal; the highest wins.
    private static func scores(for stats: PersonStats, in convo: ConversationStats) -> [(Kind, Double)] {
        let n = Double(max(stats.messages, 1))
        let texts = Double(max(stats.textMessages, 1))
        let peopleCount = Double(max(convo.people.count, 2))
        let fairShare = 1 / peopleCount
        let msgShare = convo.totalMessages > 0 ? Double(stats.messages) / Double(convo.totalMessages) : fairShare
        let sessionShare = convo.totalSessions > 0 ? Double(stats.sessionsStarted) / Double(convo.totalSessions) : 0
        let avgRun = stats.runs > 0 ? n / Double(stats.runs) : 1
        // Weekends are 2/7 of the week, so 40%+ of texts on weekends stands out.
        let weekendShare = Double(stats.weekend) / n

        var out: [(Kind, Double)] = [
            (.nightOwl, Double(stats.lateNight) / n / 0.10),
            (.earlyBird, Double(stats.earlyMorning) / n / 0.08),
            (.novelist, stats.averageWords / 14),
            (.rapidFire, avgRun / 2.8),
            (.emoji, Double(stats.emojiTotal) / n / 0.6),
            (.laughTrack, Double(stats.laughs) / n / 0.2),
            (.instigator, sessionShare / (1.6 * fairShare)),
            (.inquisitor, Double(stats.questions) / n / 0.25),
            (.hype, Double(stats.reactionsGiven) / n / 0.45),
            (.photographer, Double(stats.attachments) / n / 0.15),
            (.comedian, Double(stats.laughsReceived) / n / 0.07),
            (.softie, Double(stats.loveTexts + stats.lovesGiven) / n / 0.06),
            (.linkDropper, Double(stats.links) / n / 0.06),
            (.weekendWarrior, weekendShare / 0.42),
            (.capsLock, Double(stats.allCaps + stats.exclaims / 3) / texts / 0.12),
            (.minimalist, Double(stats.shortTexts) / texts / 0.55 * (stats.averageWords < 4 ? 1 : 0.6)),
            (.slangster, Double(stats.slang) / texts / 0.25),
            (.yapper, msgShare / (1.45 * fairShare)),
            (.doubleTexter, Double(stats.doubleTexts) / max(Double(stats.runs), 1) / 0.12),
        ]
        // Reply speed uses replies to *fresh* texts (not mid-conversation
        // ping-pong, where everyone looks instant).
        if let fresh = stats.medianFreshReply {
            out.append((.speedDemon, 180 / max(fresh, 1) * 0.9))
            out.append((.slowBurn, fresh / (3 * 3600)))
        }
        return out
    }

    private static func makeTraits(for s: PersonStats, convo: ConversationStats) -> [String] {
        var t: [String] = []
        if let median = s.medianFreshReply ?? s.medianReply { t.append("Replies in ~\(Fmt.duration(median))") }
        if s.messages > 0 {
            let night = Double(s.lateNight) / Double(s.messages)
            if night >= 0.05 { t.append("\(Fmt.percent(night)) after midnight") }
        }
        if let emoji = s.topEmojis.first { t.append("Signature: \(emoji.emoji)") }
        if s.longestRun >= 5 { t.append("\(s.longestRun) texts in a row") }
        if s.averageWords > 0 { t.append(String(format: "%.1f words / text", s.averageWords)) }
        return Array(t.prefix(3))
    }

    private enum Kind {
        case nightOwl, earlyBird, novelist, rapidFire, emoji, laughTrack, instigator, inquisitor
        case hype, photographer, comedian, speedDemon, slowBurn, steady
        case softie, linkDropper, weekendWarrior, capsLock, minimalist, slangster, yapper, doubleTexter

        func persona(name: String, traits: [String]) -> Persona {
            let (title, emoji, blurb): (String, String, String)
            switch self {
            case .nightOwl: (title, emoji, blurb) = ("The Night Owl", "🦉", "Peak brain activity: 1:47 AM. Sleep is a suggestion.")
            case .earlyBird: (title, emoji, blurb) = ("The Early Bird", "🌅", "Texting before the coffee kicks in. Unhinged behavior, respectfully.")
            case .novelist: (title, emoji, blurb) = ("The Novelist", "📜", "Why send one word when a paragraph will do?")
            case .rapidFire: (title, emoji, blurb) = ("The Rapid Fire", "⚡️", "One thought. Seven texts. Buzz buzz buzz buzz.")
            case .emoji: (title, emoji, blurb) = ("The Emoji Artist", "🎨", "Fluent in a language with no words. 💅✨")
            case .laughTrack: (title, emoji, blurb) = ("The Laugh Track", "😂", "Every text gets a 'HAHAHA'. The best audience anyone could ask for.")
            case .instigator: (title, emoji, blurb) = ("The Instigator", "🔥", "Always the first one to break the silence.")
            case .inquisitor: (title, emoji, blurb) = ("The Interviewer", "🎤", "So many questions. Curious? Nosy? Both.")
            case .hype: (title, emoji, blurb) = ("The Hype Machine", "📣", "Hearts, likes, HA HAs. Tapback royalty.")
            case .photographer: (title, emoji, blurb) = ("The Photographer", "📸", "A picture is worth a thousand texts.")
            case .comedian: (title, emoji, blurb) = ("The Comedian", "🎭", "Collects 'Haha' tapbacks like trophies.")
            case .speedDemon: (title, emoji, blurb) = ("The Speed Demon", "🏎️", "Replies before you've put your phone down.")
            case .slowBurn: (title, emoji, blurb) = ("The Slow Burn", "🐢", "Replies arrive eventually. Like a postcard.")
            case .steady: (title, emoji, blurb) = ("The Steady One", "🪨", "Consistent, reliable, never weird about it.")
            case .softie: (title, emoji, blurb) = ("The Softie", "🥹", "Hearts on everything. Says 'love you' like punctuation.")
            case .linkDropper: (title, emoji, blurb) = ("The Link Dropper", "🔗", "\"Have you seen this??\" (You had not.)")
            case .weekendWarrior: (title, emoji, blurb) = ("The Weekend Warrior", "🎉", "Quiet all week, then Saturday hits.")
            case .capsLock: (title, emoji, blurb) = ("The Caps Lock", "📢", "NO INDOOR VOICE!!! Every text is breaking news.")
            case .minimalist: (title, emoji, blurb) = ("The Minimalist", "🧊", "\"k.\" Dry? Efficient. Every word is earned.")
            case .slangster: (title, emoji, blurb) = ("The Slang Lord", "🧢", "ngl lowkey fluent in internet. no cap fr.")
            case .yapper: (title, emoji, blurb) = ("The Yapper", "🗣️", "Carrying the conversation on their back. Yap yap yap.")
            case .doubleTexter: (title, emoji, blurb) = ("The Double Texter", "📲", "No reply? No problem. Sends another one anyway.")
            }
            return Persona(title: title, emoji: emoji, blurb: blurb, traits: traits)
        }
    }
}

// MARK: - Formatting

enum Fmt {
    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    static func number(_ n: Int) -> String {
        numberFormatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    static func percent(_ fraction: Double) -> String {
        let value = fraction * 100
        if value > 0 && value < 1 { return "<1%" }
        return "\(Int(value.rounded()))%"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        switch seconds {
        case ..<60: return "\(max(1, Int(seconds)))s"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86400:
            let h = Int(seconds / 3600), m = Int(seconds.truncatingRemainder(dividingBy: 3600) / 60)
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        default:
            let d = Int(seconds / 86400)
            return d == 1 ? "1 day" : "\(d) days"
        }
    }

    static func date(_ date: Date, style: DateFormatter.Style = .long) -> String {
        let f = DateFormatter()
        f.dateStyle = style
        return f.string(from: date)
    }

    static func format(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(format)
        return f.string(from: date)
    }

    static func hour(_ hour: Int) -> String {
        var c = DateComponents()
        c.hour = hour
        let date = Calendar.current.date(from: c) ?? Date()
        return format(date, "ha")
    }

    static func plural(_ n: Int, _ singular: String, _ plural: String? = nil) -> String {
        "\(number(n)) \(n == 1 ? singular : (plural ?? singular + "s"))"
    }
}
