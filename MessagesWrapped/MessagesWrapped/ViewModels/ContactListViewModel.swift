import Foundation

enum ConversationFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case people = "People"
    case groups = "Groups"
    var id: String { rawValue }
}

@MainActor
@Observable
final class ContactListViewModel {
    var conversations: [Conversation] = []
    var names = NameBook()
    var searchText = ""
    var filter: ConversationFilter = .all
    var errorMessage: String?
    var isLoading = false

    var filteredConversations: [Conversation] {
        conversations.filter { convo in
            switch filter {
            case .all: break
            case .people: if convo.isGroup { return false }
            case .groups: if !convo.isGroup { return false }
            }
            guard !searchText.isEmpty else { return true }
            return convo.displayName.localizedCaseInsensitiveContains(searchText)
                || convo.members.contains {
                    $0.name.localizedCaseInsensitiveContains(searchText)
                        || $0.identifiers.contains { $0.localizedCaseInsensitiveContains(searchText) }
                }
        }
    }

    var groupCount: Int { conversations.filter(\.isGroup).count }
    var peopleCount: Int { conversations.count - groupCount }

    func loadConversations(from dbPath: String) async {
        isLoading = true
        errorMessage = nil
        conversations = []
        defer { isLoading = false }

        async let book = ContactResolver().loadNameBook()
        let chats: [RawChat]
        do {
            chats = try await Task.detached(priority: .userInitiated) {
                let service = ChatDatabaseService(dbPath: dbPath)
                try service.open()
                defer { service.close() }
                return try service.fetchChats()
            }.value
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        let names = await book
        self.names = names
        conversations = ConversationBuilder.build(from: chats, names: names)
        if conversations.isEmpty {
            errorMessage = "No conversations found in this chat.db."
        }
    }
}
