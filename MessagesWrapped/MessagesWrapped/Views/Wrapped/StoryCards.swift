import SwiftUI

/// Renders any story card. Also used (with `isExportRender`) to make share images.
struct StoryCardView: View {
    let story: Story
    var onShareSummary: () -> Void = {}
    var onWrapAnother: () -> Void = {}

    var palette: WrappedPalette { WrappedPalette.at(story.paletteIndex) }

    var body: some View {
        StoryCanvas(palette: palette, decor: story.decor) {
            switch story.kind {
            case .intro(let d): IntroCard(data: d, palette: palette)
            case .bigNumber(let d): BigNumberCard(data: d, palette: palette)
            case .versus(let d): VersusCard(data: d, palette: palette)
            case .ranking(let d): RankingCard(data: d, palette: palette)
            case .quote(let d): QuoteCard(data: d, palette: palette)
            case .persona(let d): PersonaCard(data: d, palette: palette)
            case .awards(let d): AwardsCard(data: d, palette: palette)
            case .clock(let d): ClockCard(data: d, palette: palette)
            case .chat(let d): ChatCard(data: d, palette: palette)
            case .summary(let d): SummaryCard(data: d, palette: palette, onShare: onShareSummary, onWrapAnother: onWrapAnother)
            }
        }
    }
}

private struct StoryTopInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 92
}

extension EnvironmentValues {
    /// Space reserved above card content for the progress bar + header.
    var storyTopInset: CGFloat {
        get { self[StoryTopInsetKey.self] }
        set { self[StoryTopInsetKey.self] = newValue }
    }
}

struct StoryCanvas<Content: View>: View {
    let palette: WrappedPalette
    let decor: Int
    @ViewBuilder let content: Content
    @Environment(\.isExportRender) private var exporting
    @Environment(\.storyTopInset) private var topInset

    var body: some View {
        ZStack {
            palette.background
            StoryDecor(variant: decor, palette: palette)
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 26)
            .padding(.top, exporting ? 56 : topInset)
            .padding(.bottom, exporting ? 64 : 44)

            if exporting {
                VStack {
                    Spacer()
                    HStack {
                        Text("BUBBLESTATS")
                            .font(.kicker(11)).tracking(2)
                        Spacer()
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 24)
                }
            }
        }
        .clipped()
    }
}

// MARK: - Intro

private struct IntroCard: View {
    let data: IntroStory
    let palette: WrappedPalette
    @Environment(\.isExportRender) private var exporting

    var body: some View {
        Spacer()
        Kicker(text: data.kicker, color: palette.ink).reveal(0.1)
        DisplayText(text: data.title, size: 76, color: palette.ink, lines: 3)
            .padding(.top, 10)
            .reveal(0.25, offset: 60)
        Text(data.subtitle)
            .font(.bodyBold(18))
            .foregroundStyle(palette.soft)
            .padding(.top, 14)
            .reveal(0.45)

        if data.isGroup && !data.memberNames.isEmpty {
            HStack(spacing: -12) {
                ForEach(Array(data.memberNames.prefix(6).enumerated()), id: \.offset) { _, name in
                    Avatar(name: name, size: 44)
                        .overlay(Circle().stroke(palette.background, lineWidth: 3))
                }
                if data.memberNames.count > 6 {
                    Circle().fill(palette.ink).frame(width: 44, height: 44)
                        .overlay(Text("+\(data.memberNames.count - 6)").font(.system(size: 14, weight: .black))
                            .foregroundStyle(palette.background))
                }
            }
            .padding(.top, 22)
            .reveal(0.6)
        }
        Spacer()
        Spacer()
        HStack(spacing: 8) {
            Text("Tap to start")
            Image(systemName: "arrow.right")
        }
        .font(.kicker(12))
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Capsule().fill(palette.background))
        .overlay(Capsule().stroke(palette.ink, lineWidth: 2))
        .opacity(exporting ? 0 : 1)
        .reveal(0.9)
    }
}

// MARK: - Big number

private struct BigNumberCard: View {
    let data: BigNumberStory
    let palette: WrappedPalette

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        Spacer()
        DisplayText(text: data.lead, size: 34, color: palette.ink).reveal(0.15)
        Group {
            if let value = data.value {
                CountUpText(value: value)
            } else {
                Text(data.valueText)
            }
        }
        .font(.bigNumber(data.value == nil ? 96 : 150))
        .tracking(-2)
        .lineLimit(1)
        .minimumScaleFactor(0.3)
        .foregroundStyle(palette.ink)
        .reveal(0.25, offset: 0, scale: 0.6)
        DisplayText(text: data.unit, size: 34, color: palette.ink).reveal(0.4)

        if let caption = data.caption {
            Text(caption)
                .font(.bodyBold(18))
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 18).fill(palette.background.opacity(0.85)))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.ink, lineWidth: 2))
                .padding(.top, 24)
                .reveal(0.65)
        }
        Spacer()
        if let footnote = data.footnote {
            Text(footnote)
                .font(.bodyBold(14))
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(palette.background.opacity(0.8)))
                .reveal(0.85)
        }
    }
}

// MARK: - Versus

private struct VersusCard: View {
    let data: VersusStory
    let palette: WrappedPalette
    @Environment(\.isExportRender) private var exporting
    @State private var grow = false

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        DisplayText(text: data.headline, size: 42, color: palette.ink)
            .padding(.top, 8)
            .reveal(0.15)
        Spacer()
        sideRow(data.left, delay: 0.3)
        sideRow(data.right, delay: 0.45).padding(.top, 26)
        Spacer()
        if let verdict = data.verdict {
            Text(verdict)
                .font(.display(24))
                .foregroundStyle(palette.background)
                .padding(.horizontal, 18).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 6).fill(palette.ink))
                .rotationEffect(.degrees(-2.5))
                .reveal(0.9, offset: 0, scale: 1.4)
        }
        Spacer()
    }

    private func sideRow(_ side: VersusStory.Side, delay: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .lastTextBaseline) {
                Text(side.name.uppercased())
                    .font(.display(28))
                    .lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                Text(side.valueText)
                    .font(.bigNumber(54))
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            .foregroundStyle(palette.ink)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.faint)
                    Capsule().fill(side.isMe ? palette.accent : palette.ink)
                        .frame(width: max(28, geo.size.width * CGFloat(min(max(side.share, 0), 1)) * ((grow || exporting) ? 1 : 0.02)))
                }
            }
            .frame(height: 28)
            if let detail = side.detail {
                Text(detail).font(.bodyBold(14)).foregroundStyle(palette.soft)
            }
        }
        .reveal(delay)
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.75).delay(delay + 0.2)) { grow = true }
        }
    }
}

// MARK: - Ranking

private struct RankingCard: View {
    let data: RankingStory
    let palette: WrappedPalette

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        DisplayText(text: data.headline, size: 42, color: palette.ink)
            .padding(.top, 8)
            .reveal(0.15)
        Spacer(minLength: 20)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(data.rows.enumerated()), id: \.offset) { i, row in
                HStack(alignment: .center, spacing: 14) {
                    Text("\(i + 1)")
                        .font(.bigNumber(46))
                        .frame(width: 40, alignment: .leading)
                    if let badge = row.badge {
                        Text(badge).font(.system(size: 40))
                    } else {
                        Text(row.title)
                            .font(.display(i == 0 ? 34 : 28))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .layoutPriority(1)
                    }
                    Spacer(minLength: 8)
                    Text(row.detail)
                        .font(.bodyBold(14))
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                        .frame(maxWidth: 150, alignment: .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(row.isMe ? palette.onAccent : palette.ink)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(row.isMe ? palette.accent : (i == 0 ? palette.faint : .clear))
                )
                .reveal(0.3 + Double(i) * 0.12, offset: 0)
                .offset(x: 0)
            }
        }
        Spacer(minLength: 20)
        if let footnote = data.footnote {
            Text(footnote)
                .font(.bodyBold(16))
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16).fill(palette.background))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.ink, lineWidth: 2))
                .reveal(0.3 + Double(data.rows.count) * 0.12 + 0.1)
        }
    }
}

// MARK: - Quote

private struct QuoteCard: View {
    let data: QuoteStory
    let palette: WrappedPalette
    @State private var showContext = false

    var body: some View {
        HStack(alignment: .top) {
            Kicker(text: data.kicker, color: palette.ink)
            Spacer(minLength: 8)
            if data.expanded.count > 1 {
                ExpandButton(palette: palette) { showContext = true }
            }
        }
        .reveal(0.05)
        .sheet(isPresented: $showContext) {
            ContextSheet(title: data.kicker, bubbles: data.expanded, palette: palette)
        }
        DisplayText(text: data.headline, size: 40, color: palette.ink)
            .padding(.top, 8)
            .reveal(0.15)
        Spacer(minLength: 16)

        if !data.context.isEmpty {
            VStack(spacing: 6) {
                ForEach(Array(data.context.prefix(2).enumerated()), id: \.offset) { _, b in
                    StoryBubble(bubble: b, palette: palette).opacity(0.55)
                }
            }
            .padding(.bottom, 12)
            .reveal(0.3)
        }

        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 14) {
                Text(data.quote)
                    .font(.system(size: data.quote.count > 140 ? 19 : 25, weight: .heavy))
                    .foregroundStyle(palette.background)
                    .lineLimit(10)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text("— \(data.attribution)")
                    Spacer()
                    if let date = data.dateText { Text(date) }
                }
                .font(.kicker(11))
                .foregroundStyle(palette.background.opacity(0.75))
            }
            .padding(22)
            .padding(.top, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(palette.ink))

            Text("\u{201C}")
                .font(.system(size: 110, weight: .black))
                .foregroundStyle(palette.accent)
                .offset(x: -6, y: -58)
        }
        .padding(.top, 30)
        .reveal(0.4, offset: 60)

        if let badge = data.badge {
            Text(badge)
                .font(.display(22))
                .foregroundStyle(palette.onAccent)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Capsule().fill(palette.accent))
                .rotationEffect(.degrees(4))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(y: -18)
                .reveal(0.75, offset: 0, scale: 1.6)
        }
        Spacer(minLength: 16)
    }
}

// MARK: - Persona

private struct PersonaCard: View {
    let data: PersonaStory
    let palette: WrappedPalette

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        Spacer()
        ZStack {
            Starburst(points: 16, innerRatio: 0.78).fill(palette.accent)
                .frame(width: 210, height: 210)
            Text(data.emoji).font(.system(size: 96))
        }
        .frame(maxWidth: .infinity)
        .reveal(0.2, offset: 0, scale: 0.3)
        Text(data.subject == "You" ? "You're" : "\(data.subject) is")
            .font(.display(30))
            .foregroundStyle(palette.soft)
            .padding(.top, 22)
            .reveal(0.45)
        DisplayText(text: data.title, size: 60, color: palette.ink, lines: 2)
            .reveal(0.55, offset: 50)
        Text(data.blurb)
            .font(.bodyBold(18))
            .foregroundStyle(palette.ink)
            .padding(.top, 10)
            .fixedSize(horizontal: false, vertical: true)
            .reveal(0.7)
        if !data.traits.isEmpty {
            FlowLayout(spacing: 8) {
                ForEach(data.traits, id: \.self) { trait in
                    Text(trait)
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(palette.background))
                        .overlay(Capsule().stroke(palette.ink, lineWidth: 2))
                }
            }
            .padding(.top, 16)
            .reveal(0.85)
        }
        Spacer()
    }
}

// MARK: - Awards

private struct AwardsCard: View {
    let data: AwardsStory
    let palette: WrappedPalette

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        DisplayText(text: data.headline, size: 42, color: palette.ink)
            .padding(.top, 8)
            .reveal(0.15)
        Spacer(minLength: 18)
        VStack(spacing: 12) {
            ForEach(Array(data.awards.enumerated()), id: \.offset) { i, award in
                HStack(spacing: 14) {
                    Text(award.emoji)
                        .font(.system(size: 30))
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(award.isMe ? palette.accent : palette.ink))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(award.title.uppercased())
                            .font(.kicker(10))
                            .foregroundStyle(palette.soft)
                        Text(award.winner)
                            .font(.display(28))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(award.detail)
                            .font(.bodyBold(13))
                            .foregroundStyle(palette.soft)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .reveal(0.3 + Double(i) * 0.15, offset: 30)
            }
        }
        Spacer(minLength: 18)
    }
}

// MARK: - Clock

private struct ClockCard: View {
    let data: ClockStory
    let palette: WrappedPalette
    @Environment(\.isExportRender) private var exporting
    @State private var grow = false

    var body: some View {
        Kicker(text: data.kicker, color: palette.ink).reveal(0.05)
        Spacer()
        Text(Fmt.hour(data.peakHour))
            .font(.bigNumber(140))
            .tracking(-2)
            .foregroundStyle(palette.ink)
            .lineLimit(1).minimumScaleFactor(0.4)
            .reveal(0.15, offset: 0, scale: 0.6)
        DisplayText(text: data.headline, size: 34, color: palette.ink)
            .reveal(0.35)

        let maxCount = max(data.hours.max() ?? 1, 1)
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { h in
                    let value = data.hours.indices.contains(h) ? data.hours[h] : 0
                    RoundedRectangle(cornerRadius: 3)
                        .fill(h == data.peakHour ? palette.accent : palette.ink.opacity(0.85))
                        .frame(height: max(4, 130 * CGFloat(value) / CGFloat(maxCount) * ((grow || exporting) ? 1 : 0.05)))
                        .animation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.4 + Double(h) * 0.02), value: grow)
                }
            }
            .frame(height: 130, alignment: .bottom)
            HStack {
                ForEach(["12AM", "6AM", "12PM", "6PM", ""], id: \.self) { label in
                    Text(label).font(.kicker(9)).foregroundStyle(palette.soft)
                    if !label.isEmpty { Spacer() }
                }
            }
        }
        .padding(.top, 26)
        .onAppear { grow = true }

        if let caption = data.caption {
            Text(caption)
                .font(.bodyBold(15))
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Capsule().fill(palette.background))
                .overlay(Capsule().stroke(palette.ink, lineWidth: 2))
                .padding(.top, 18)
                .reveal(0.9)
        }
        Spacer()
    }
}

// MARK: - Chat

private struct ChatCard: View {
    let data: ChatStory
    let palette: WrappedPalette
    @State private var showContext = false

    var body: some View {
        HStack(alignment: .top) {
            Kicker(text: data.kicker, color: palette.ink)
            Spacer(minLength: 8)
            if data.expanded.count > data.bubbles.count {
                ExpandButton(palette: palette, label: "See the whole day") { showContext = true }
            }
        }
        .reveal(0.05)
        .sheet(isPresented: $showContext) {
            ContextSheet(title: data.subtitle ?? data.kicker, bubbles: data.expanded, palette: palette)
        }
        DisplayText(text: data.headline, size: 42, color: palette.ink)
            .padding(.top, 8)
            .reveal(0.15)
        if let subtitle = data.subtitle {
            Text(subtitle)
                .font(.bodyBold(15))
                .foregroundStyle(palette.soft)
                .padding(.top, 4)
                .reveal(0.2)
        }
        Spacer(minLength: 16)
        VStack(spacing: 8) {
            ForEach(Array(data.bubbles.enumerated()), id: \.offset) { i, bubble in
                StoryBubble(bubble: bubble, palette: palette)
                    .reveal(0.35 + Double(i) * 0.18, offset: 24, scale: 0.9)
            }
        }
        Spacer(minLength: 16)
    }
}

// MARK: - Expand / context

private struct ExpandButton: View {
    let palette: WrappedPalette
    var label = "Expand"
    let action: () -> Void
    @Environment(\.isExportRender) private var exporting

    var body: some View {
        if !exporting {
            Button(action: action) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                    Text(label)
                }
                .font(.kicker(11))
                .foregroundStyle(palette.background)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(palette.ink))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows the surrounding messages")
        }
    }
}

/// Scrollable slice of the real conversation around a highlighted text.
struct ContextSheet: View {
    let title: String
    let bubbles: [Bubble]
    let palette: WrappedPalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(bubbles.enumerated()), id: \.offset) { i, b in
                            if let stamp = stamp(at: i) {
                                Text(stamp)
                                    .font(.kicker(10))
                                    .foregroundStyle(palette.soft)
                                    .padding(.top, i == 0 ? 0 : 10)
                            }
                            StoryBubble(bubble: b, palette: palette, fullText: true)
                                .overlay(alignment: b.isMe ? .trailing : .leading) {
                                    if b.isHighlighted {
                                        Capsule().fill(palette.accent).frame(width: 4).padding(.vertical, 2)
                                            .offset(x: b.isMe ? 10 : -10)
                                    }
                                }
                                .scaleEffect(b.isHighlighted ? 1.03 : 1)
                                .id(i)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
                .onAppear {
                    if let target = bubbles.firstIndex(where: \.isHighlighted) {
                        proxy.scrollTo(target, anchor: .center)
                    }
                }
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.bold).tint(palette.ink)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var isDark: Bool {
        var white: CGFloat = 0
        UIColor(palette.background).getWhite(&white, alpha: nil)
        return white < 0.5
    }

    /// A timestamp above the first bubble and whenever an hour+ passes.
    private func stamp(at i: Int) -> String? {
        guard let date = bubbles[i].date else { return nil }
        if i > 0, let prev = bubbles[i - 1].date, date.timeIntervalSince(prev) < 3600 { return nil }
        let sameDay = i > 0 && bubbles[i - 1].date.map { Calendar.current.isDate($0, inSameDayAs: date) } == true
        return Fmt.format(date, sameDay ? "h:mm a" : "EEE MMM d, h:mm a").uppercased()
    }
}

// MARK: - Summary

private struct SummaryCard: View {
    let data: SummaryStory
    let palette: WrappedPalette
    let onShare: () -> Void
    let onWrapAnother: () -> Void
    @Environment(\.isExportRender) private var exporting

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: "Messages Wrapped \(data.period)", color: palette.ink).reveal(0.05)
            DisplayText(text: data.title, size: 52, color: palette.ink, lines: 2)
                .padding(.top, 6)
                .reveal(0.15)

            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(data.topListTitle.uppercased()).font(.kicker(10)).foregroundStyle(palette.soft)
                    ForEach(Array(data.topList.enumerated()), id: \.offset) { i, item in
                        HStack(spacing: 8) {
                            Text("\(i + 1)").font(.bigNumber(22)).frame(width: 16, alignment: .leading)
                            Text(item).font(.display(20)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .foregroundStyle(palette.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(data.stats, id: \.self) { stat in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(stat.label.uppercased()).font(.kicker(9)).foregroundStyle(palette.soft)
                            Text(stat.value).font(.display(22)).foregroundStyle(palette.ink)
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 24)
            .reveal(0.35)

            if let persona = data.personaTitle {
                HStack(spacing: 14) {
                    Text(data.personaEmoji ?? "✨").font(.system(size: 40))
                    VStack(alignment: .leading, spacing: 0) {
                        Text("YOUR TEXTING PERSONALITY").font(.kicker(9)).foregroundStyle(palette.onAccent.opacity(0.75))
                        Text(persona).font(.display(26)).foregroundStyle(palette.onAccent)
                    }
                    Spacer()
                    if let emoji = data.topEmoji {
                        Text(emoji).font(.system(size: 30))
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(palette.accent))
                .padding(.top, 24)
                .reveal(0.55, offset: 30)
            }

            Spacer()

            if !exporting {
                VStack(spacing: 10) {
                    Button(action: onShare) {
                        Label("Share this card", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(PillButtonStyle(fill: palette.ink, ink: palette.background))
                    Button(action: onWrapAnother) {
                        Text("Wrap another chat")
                    }
                    .buttonStyle(OutlinePillButtonStyle(ink: palette.ink))
                }
                .reveal(0.8)
            }
        }
    }
}

// MARK: - Flow layout

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(in: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(in: bounds.width, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func layout(in width: CGFloat, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            maxWidth = max(maxWidth, x - spacing)
        }
        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}
