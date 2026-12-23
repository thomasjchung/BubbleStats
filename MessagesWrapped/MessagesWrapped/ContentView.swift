import SwiftUI

enum AppRoute: Hashable {
    case conversationList
    case setup
    case processing
    case wrapped
}

@Observable
final class AppState {
    private static let onboardingKey = "com.MessagesWrapped.hasCompletedOnboarding"

    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Self.onboardingKey) }
    }
    init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingKey)
    }

    var databasePath: String?
    var selectedConversation: Conversation?
    var navigationPath = NavigationPath()

    func goBackToConversations() {
        selectedConversation = nil
        navigationPath = NavigationPath()
        navigationPath.append(AppRoute.conversationList)
    }
}

struct ContentView: View {
    @State private var appState = AppState()
    @State private var importVM = ImportViewModel()
    @State private var listVM = ContactListViewModel()
    @State private var wrappedVM = WrappedViewModel()
    @State private var storeManager = StoreManager()
    @State private var paywallConversation: Conversation?

    var body: some View {
        Group {
            if !appState.hasCompletedOnboarding {
                OnboardingView(isComplete: $appState.hasCompletedOnboarding)
            } else {
                NavigationStack(path: $appState.navigationPath) {
                    ImportView(viewModel: importVM, onImportComplete: openDatabase)
                        .navigationDestination(for: AppRoute.self, destination: destination)
                }
                .tint(WrappedColors.lime)
                .sheet(item: $paywallConversation) { convo in
                    PaywallView(
                        contactName: convo.displayName,
                        contactID: convo.primaryUnlockKey,
                        storeManager: storeManager,
                        onPurchaseComplete: {
                            paywallConversation = nil
                            storeManager.unlockContact(convo.primaryUnlockKey)
                            select(convo)
                        },
                        onDismiss: { paywallConversation = nil }
                    )
                    .interactiveDismissDisabled(storeManager.isPurchasing)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: wrappedVM.phase) { _, phase in
            if phase == .ready, appState.navigationPath.count > 0 {
                appState.navigationPath.removeLast()
                appState.navigationPath.append(AppRoute.wrapped)
            }
        }
    }

    @ViewBuilder
    private func destination(_ route: AppRoute) -> some View {
        switch route {
        case .conversationList:
            ContactListView(viewModel: listVM, onSelected: handleSelection,
                            freeChatAvailable: storeManager.hasFreeChat)

        case .setup:
            if let convo = appState.selectedConversation {
                SetupView(conversation: convo) { period, relationship in
                    startAnalysis(convo, period: period, relationship: relationship)
                }
            }

        case .processing:
            ProcessingView(
                title: appState.selectedConversation?.displayName ?? "",
                isGroup: appState.selectedConversation?.isGroup ?? false,
                errorMessage: {
                    if case .failed(let message) = wrappedVM.phase { return message }
                    return nil
                }(),
                onBack: {
                    wrappedVM.reset()
                    if appState.navigationPath.count > 0 { appState.navigationPath.removeLast() }
                }
            )

        case .wrapped:
            StoryContainerView(viewModel: wrappedVM) {
                wrappedVM.reset()
                appState.goBackToConversations()
            }
        }
    }

    private func openDatabase(_ path: String) {
        appState.databasePath = path
        appState.navigationPath.append(AppRoute.conversationList)
        Task { await listVM.loadConversations(from: path) }
    }

    private func handleSelection(_ convo: Conversation) {
        if convo.unlockKeys.contains(where: storeManager.isContactUnlocked) {
            select(convo)
        } else if storeManager.hasAccess(for: convo.primaryUnlockKey) {
            storeManager.unlockContact(convo.primaryUnlockKey)
            select(convo)
        } else {
            paywallConversation = convo
        }
    }

    private func select(_ convo: Conversation) {
        appState.selectedConversation = convo
        appState.navigationPath.append(AppRoute.setup)
    }

    private func startAnalysis(_ convo: Conversation, period: AnalysisPeriod, relationship: RelationshipType?) {
        guard let dbPath = appState.databasePath else { return }
        appState.navigationPath.append(AppRoute.processing)
        wrappedVM.analyze(dbPath: dbPath, conversation: convo, names: listVM.names,
                          period: period, relationship: relationship)
    }
}

#Preview {
    ContentView()
}
