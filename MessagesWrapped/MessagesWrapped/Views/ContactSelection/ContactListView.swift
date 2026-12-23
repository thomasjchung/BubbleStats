import SwiftUI

struct ContactListView: View {
    @Bindable var viewModel: ContactListViewModel
    var onSelected: (Conversation) -> Void
    var freeChatAvailable = false

    var body: some View {
        ZStack {
            WrappedColors.background.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                Text("Pick a chat\nto wrap")
                    .font(.display(46))
                    .foregroundStyle(WrappedColors.textPrimary)
                    .padding(.horizontal, 20)

                if freeChatAvailable {
                    Kicker(text: "Your first chat is free", color: WrappedColors.lime)
                        .padding(.horizontal, 20)
                }

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(WrappedColors.textTertiary)
                    TextField("Search names or groups", text: $viewModel.searchText)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WrappedColors.textPrimary)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .background(Capsule().fill(WrappedColors.surface))
                .padding(.horizontal, 20)

                filterBar.padding(.horizontal, 20)

                content
            }
            .padding(.top, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(ConversationFilter.allCases) { f in
                let selected = viewModel.filter == f
                Button {
                    withAnimation(.snappy) { viewModel.filter = f }
                } label: {
                    Text(label(for: f))
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(selected ? Color(hex: "101010") : WrappedColors.textPrimary)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(selected ? WrappedColors.lime : WrappedColors.surface))
                }
            }
        }
    }

    private func label(for f: ConversationFilter) -> String {
        switch f {
        case .all: return "All"
        case .people: return "People · \(viewModel.peopleCount)"
        case .groups: return "Groups · \(viewModel.groupCount)"
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            Spacer()
            HStack { Spacer(); ProgressView().tint(WrappedColors.lime).scaleEffect(1.3); Spacer() }
            Spacer()
        } else if let error = viewModel.errorMessage {
            Spacer()
            Text(error)
                .font(.bodyBold(16))
                .foregroundStyle(WrappedColors.pink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(30)
            Spacer()
        } else if viewModel.filteredConversations.isEmpty {
            Spacer()
            Text(viewModel.searchText.isEmpty ? "No chats here." : "Nothing matches \u{201C}\(viewModel.searchText)\u{201D}")
                .font(.bodyBold(16))
                .foregroundStyle(WrappedColors.textSecondary)
                .frame(maxWidth: .infinity)
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(viewModel.filteredConversations) { convo in
                        Button { onSelected(convo) } label: {
                            ContactRowView(conversation: convo)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }
}
