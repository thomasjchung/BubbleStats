import Foundation

/// One full-screen card in the Wrapped story.
struct Story: Identifiable {
    let id = UUID()
    let kind: StoryKind
    /// Index into `WrappedPalette.all`; assigned by `StoryBuilder`.
    var paletteIndex: Int = 0
    /// Which decorative shape set to draw behind the content.
    var decor: Int = 0
}

enum StoryKind {
    case intro(IntroStory)
    case bigNumber(BigNumberStory)
    case versus(VersusStory)
    case ranking(RankingStory)
    case quote(QuoteStory)
    case persona(PersonaStory)
    case awards(AwardsStory)
    case clock(ClockStory)
    case chat(ChatStory)
    case summary(SummaryStory)
}

struct Bubble: Hashable {
    let text: String
    let sender: String?      // shown for group chats
    let isMe: Bool
    var isHighlighted: Bool = false
    var date: Date? = nil
}

struct IntroStory {
    let kicker: String
    let title: String
    let subtitle: String
    let memberNames: [String]
    let isGroup: Bool
}

struct BigNumberStory {
    let kicker: String
    let lead: String          // "You two sent"
    let value: Int?           // animates when present
    let valueText: String     // what's displayed when `value` is nil
    let unit: String          // "messages"
    let caption: String?
    let footnote: String?
}

struct VersusStory {
    struct Side: Hashable {
        let name: String
        let valueText: String
        let detail: String?
        let share: Double     // 0...1, bar length
        let isMe: Bool
    }
    let kicker: String
    let headline: String
    let left: Side
    let right: Side
    let verdict: String?
}

struct RankingStory {
    struct Row: Hashable {
        let title: String
        let detail: String
        var badge: String? = nil  // emoji shown large instead of text title
        var isMe: Bool = false
    }
    let kicker: String
    let headline: String
    let rows: [Row]
    let footnote: String?
}

struct QuoteStory {
    let kicker: String
    let headline: String
    let quote: String
    let attribution: String
    let dateText: String?
    let badge: String?
    let context: [Bubble]
    /// Wider window of the conversation for the "expand" sheet.
    var expanded: [Bubble] = []
}

struct PersonaStory {
    let kicker: String
    let subject: String
    let title: String
    let emoji: String
    let blurb: String
    let traits: [String]
}

struct AwardsStory {
    struct Award: Hashable {
        let emoji: String
        let title: String
        let winner: String
        let detail: String
        let isMe: Bool
    }
    let kicker: String
    let headline: String
    let awards: [Award]
}

struct ClockStory {
    let kicker: String
    let headline: String
    let hours: [Int]          // 24 buckets
    let peakHour: Int
    let caption: String?
}

struct ChatStory {
    let kicker: String
    let headline: String
    let subtitle: String?
    let bubbles: [Bubble]
    var expanded: [Bubble] = []
}

struct SummaryStory {
    struct Stat: Hashable {
        let label: String
        let value: String
    }
    let title: String
    let period: String
    let isGroup: Bool
    let topList: [String]     // top talkers (group) or top words (1:1)
    let topListTitle: String
    let stats: [Stat]
    let personaTitle: String?
    let personaEmoji: String?
    let topEmoji: String?
}
