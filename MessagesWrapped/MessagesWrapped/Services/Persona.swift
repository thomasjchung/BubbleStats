import Foundation

/// A Wrapped-style "texting personality", picked from a person's stats.
struct Persona {
    let title: String
    let emoji: String
    let blurb: String
    let traits: [String]

    static func pick(for stats: PersonStats, in convo: ConversationStats, name: String) -> Persona {
        let traits = Persona.makeTraits(for: stats, convo: convo)
        guard stats.messages >= 20 else {
            return Persona(title: "The Mystery", emoji: "🕵️",
                           blurb: "\(name) barely said a word. Iconic, honestly.", traits: traits)
        }

        let n = Double(max(stats.messages, 1))
        let peopleCount = Double(max(convo.people.count, 2))
        let sessionShare = convo.totalSessions > 0 ? Double(stats.sessionsStarted) / Double(convo.totalSessions) : 0
        let avgRun = stats.runs > 0 ? n / Double(stats.runs) : 1

        var scores: [(Kind, Double)] = []
        scores.append((.nightOwl, Double(stats.lateNight) / n / 0.10))
        scores.append((.earlyBird, Double(stats.earlyMorning) / n / 0.08))
        scores.append((.novelist, stats.averageWords / 13))
        scores.append((.rapidFire, avgRun / 2.6))
        scores.append((.emoji, Double(stats.emojiTotal) / n / 0.55))
        scores.append((.laughTrack, Double(stats.laughs) / n / 0.18))
        scores.append((.instigator, sessionShare / (1.7 / peopleCount)))
        scores.append((.inquisitor, Double(stats.questions) / n / 0.22))
        scores.append((.hype, Double(stats.reactionsGiven) / n / 0.45))
        scores.append((.photographer, Double(stats.attachments) / n / 0.14))
        scores.append((.comedian, Double(stats.laughsReceived) / n / 0.06))
        if let median = stats.medianReply {
            scores.append((.speedDemon, 75 / max(median, 1)))
            scores.append((.slowBurn, median / (2.5 * 3600)))
        }

        let best = scores.max { $0.1 < $1.1 }!
        let kind = best.1 >= 1 ? best.0 : .steady
        return kind.persona(name: name, traits: traits)
    }

    private static func makeTraits(for s: PersonStats, convo: ConversationStats) -> [String] {
        var t: [String] = []
        if let median = s.medianReply { t.append("Replies in \(Fmt.duration(median))") }
        if s.messages > 0 {
            let night = Double(s.lateNight) / Double(s.messages)
            if night >= 0.03 { t.append("\(Fmt.percent(night)) after midnight") }
        }
        if let emoji = s.topEmojis.first { t.append("Signature: \(emoji.emoji)") }
        if s.longestRun >= 5 { t.append("\(s.longestRun) texts in a row") }
        if s.averageWords > 0 { t.append(String(format: "%.1f words / text", s.averageWords)) }
        return Array(t.prefix(3))
    }

    private enum Kind {
        case nightOwl, earlyBird, novelist, rapidFire, emoji, laughTrack, instigator, inquisitor
        case hype, photographer, comedian, speedDemon, slowBurn, steady

        func persona(name: String, traits: [String]) -> Persona {
            switch self {
            case .nightOwl:
                return Persona(title: "The Night Owl", emoji: "🦉",
                               blurb: "Peak brain activity: 1:47 AM. Sleep is a suggestion.", traits: traits)
            case .earlyBird:
                return Persona(title: "The Early Bird", emoji: "🌅",
                               blurb: "Texting before the coffee kicks in. Unhinged behavior, respectfully.", traits: traits)
            case .novelist:
                return Persona(title: "The Novelist", emoji: "📜",
                               blurb: "Why send one word when a paragraph will do?", traits: traits)
            case .rapidFire:
                return Persona(title: "The Rapid Fire", emoji: "⚡️",
                               blurb: "One thought. Seven texts. Buzz buzz buzz buzz.", traits: traits)
            case .emoji:
                return Persona(title: "The Emoji Artist", emoji: "🎨",
                               blurb: "Fluent in a language with no words. 💅✨", traits: traits)
            case .laughTrack:
                return Persona(title: "The Laugh Track", emoji: "😂",
                               blurb: "Every text gets a 'HAHAHA'. The best audience anyone could ask for.", traits: traits)
            case .instigator:
                return Persona(title: "The Instigator", emoji: "🔥",
                               blurb: "Always the first one to break the silence.", traits: traits)
            case .inquisitor:
                return Persona(title: "The Interviewer", emoji: "🎤",
                               blurb: "So many questions. Curious? Nosy? Both.", traits: traits)
            case .hype:
                return Persona(title: "The Hype Machine", emoji: "📣",
                               blurb: "Hearts, likes, HA HAs. Tapback royalty.", traits: traits)
            case .photographer:
                return Persona(title: "The Photographer", emoji: "📸",
                               blurb: "A picture is worth a thousand texts.", traits: traits)
            case .comedian:
                return Persona(title: "The Comedian", emoji: "🎭",
                               blurb: "Collects 'Haha' tapbacks like trophies.", traits: traits)
            case .speedDemon:
                return Persona(title: "The Speed Demon", emoji: "🏎️",
                               blurb: "Replies before you've put your phone down.", traits: traits)
            case .slowBurn:
                return Persona(title: "The Slow Burn", emoji: "🐢",
                               blurb: "Replies arrive eventually. Like a postcard.", traits: traits)
            case .steady:
                return Persona(title: "The Steady One", emoji: "🪨",
                               blurb: "Consistent, reliable, never weird about it.", traits: traits)
            }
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
