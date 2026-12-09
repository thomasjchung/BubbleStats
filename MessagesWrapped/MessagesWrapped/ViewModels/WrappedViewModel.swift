import SwiftUI

@MainActor
@Observable
final class WrappedViewModel {
    enum Phase: Equatable {
        case idle, processing, ready, failed(String)
    }

    var phase: Phase = .idle
    var stories: [Story] = []
    var currentIndex = 0

    private var task: Task<Void, Never>?

    func analyze(dbPath: String, conversation: Conversation, names: NameBook,
                 period: AnalysisPeriod, relationship: RelationshipType?) {
        task?.cancel()
        stories = []
        currentIndex = 0
        phase = .processing

        task = Task {
            let started = Date()
            do {
                let stats = try await Task.detached(priority: .userInitiated) {
                    let service = ChatDatabaseService(dbPath: dbPath)
                    try service.open()
                    defer { service.close() }
                    let data = try service.fetchConversationData(chatIDs: conversation.chatIDs)
                    return MessageAnalyzer(data: data, conversation: conversation, names: names)
                        .analyze(period: period, relationship: relationship)
                }.value

                // Let the loading animation breathe for a moment.
                let elapsed = Date().timeIntervalSince(started)
                if elapsed < 1.6 { try? await Task.sleep(for: .seconds(1.6 - elapsed)) }
                guard !Task.isCancelled else { return }

                guard stats.totalMessages >= 5 else {
                    let when = period == .allTime ? "" : " in \(period.label)"
                    phase = .failed("Not enough texts\(when) to wrap — only \(stats.totalMessages) found. Try a different time range.")
                    return
                }
                stories = StoryBuilder.build(from: stats)
                phase = .ready
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }

    func reset() {
        task?.cancel()
        stories = []
        currentIndex = 0
        phase = .idle
    }
}
