import SwiftUI

/// Choose the time range (and, for 1:1 chats, the relationship) before wrapping.
struct SetupView: View {
    let conversation: Conversation
    var onStart: (AnalysisPeriod, RelationshipType?) -> Void

    @State private var period: AnalysisPeriod = AnalysisPeriod.defaultOptions()[0]
    @State private var relationship: RelationshipType = .friend

    var body: some View {
        ZStack {
            WrappedColors.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header

                    section(conversation.isGroup ? "Which era?" : "Which era?") {
                        FlowLayout(spacing: 10) {
                            ForEach(AnalysisPeriod.defaultOptions()) { option in
                                chip(option.label, selected: period == option, color: WrappedColors.lime) {
                                    period = option
                                }
                            }
                        }
                    }

                    if !conversation.isGroup {
                        section("Who are they to you?") {
                            FlowLayout(spacing: 10) {
                                ForEach(RelationshipType.allCases) { type in
                                    chip("\(type.emoji) \(type.rawValue)", selected: relationship == type, color: WrappedColors.pink) {
                                        relationship = type
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 120)
            }

            VStack {
                Spacer()
                Button {
                    onStart(period, conversation.isGroup ? nil : relationship)
                } label: {
                    HStack {
                        Text("Wrap it")
                        Image(systemName: "arrow.right")
                    }
                }
                .buttonStyle(PillButtonStyle())
                .padding(.horizontal, 22)
                .padding(.bottom, 16)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            if conversation.isGroup {
                HStack(spacing: -10) {
                    ForEach(Array(conversation.members.prefix(5).enumerated()), id: \.offset) { _, m in
                        Avatar(name: m.name, size: 48)
                            .overlay(Circle().stroke(WrappedColors.background, lineWidth: 3))
                    }
                }
            } else {
                Avatar(name: conversation.displayName, size: 64)
            }
            Kicker(text: conversation.isGroup ? "Group chat · \(conversation.members.count + 1) people" : "1:1 chat",
                   color: WrappedColors.lime)
            Text(conversation.displayName)
                .font(.display(48))
                .foregroundStyle(WrappedColors.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
            if conversation.isGroup {
                Text(conversation.members.map(\.shortName).joined(separator: ", "))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WrappedColors.textSecondary)
                    .lineLimit(3)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.display(28))
                .foregroundStyle(WrappedColors.textPrimary)
            content()
        }
    }

    private func chip(_ label: String, selected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.snappy) { action() }
        }) {
            Text(label)
                .font(.system(size: 17, weight: .heavy))
                .foregroundStyle(selected ? Color(hex: "101010") : WrappedColors.textPrimary)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Capsule().fill(selected ? color : WrappedColors.surface))
                .overlay(Capsule().stroke(selected ? color : WrappedColors.cardBorder, lineWidth: 2))
        }
    }
}
