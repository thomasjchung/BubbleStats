import SwiftUI

struct ContactRowView: View {
    let conversation: Conversation

    var body: some View {
        HStack(spacing: 14) {
            avatar

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(conversation.displayName)
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(WrappedColors.textPrimary)
                        .lineLimit(1)
                    if conversation.isGroup {
                        Text("GROUP")
                            .font(.kicker(8))
                            .foregroundStyle(Color(hex: "101010"))
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Capsule().fill(WrappedColors.lilac))
                    }
                }
                Text(subtitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WrappedColors.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(Fmt.number(conversation.messageCount))
                .font(.bigNumber(20))
                .foregroundStyle(WrappedColors.textTertiary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        if conversation.isGroup {
            let names = conversation.groupName?.isEmpty == false ? conversation.memberSummary + " · " : ""
            return "\(names)\(conversation.members.count + 1) people"
        }
        var parts: [String] = []
        if let date = conversation.lastMessageDate {
            parts.append("Last texted \(Fmt.format(date, "MMM yyyy"))")
        }
        if let identifier = conversation.members.first?.identifiers.first,
           IdentifierFormatter.display(identifier) != conversation.displayName {
            parts.append(IdentifierFormatter.display(identifier))
        }
        return parts.isEmpty ? "texts" : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var avatar: some View {
        if conversation.isGroup {
            ZStack {
                ForEach(Array(conversation.members.prefix(2).enumerated()), id: \.offset) { i, member in
                    Avatar(name: member.name, size: 34)
                        .overlay(Circle().stroke(WrappedColors.background, lineWidth: 2.5))
                        .offset(x: i == 0 ? -7 : 7, y: i == 0 ? -7 : 7)
                }
            }
            .frame(width: 50, height: 50)
        } else {
            Avatar(name: conversation.displayName, size: 50)
        }
    }
}
