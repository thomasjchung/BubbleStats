import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class ImportViewModel {
    var isShowingFilePicker = false
    var importedDatabasePath: String?
    var errorMessage: String?
    var isImporting = false
    var hasExistingDatabase: Bool {
        ChatDatabaseService.existingDatabasePath() != nil
    }

    func importFile(from result: Result<URL, Error>) {
        errorMessage = nil
        switch result {
        case .success(let url):
            isImporting = true
            Task {
                do {
                    let path = try await Task.detached(priority: .userInitiated) {
                        try ChatDatabaseService.copyToSandbox(from: url)
                    }.value
                    importedDatabasePath = path
                } catch {
                    errorMessage = error.localizedDescription
                }
                isImporting = false
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    func useExistingDatabase() {
        if let path = ChatDatabaseService.existingDatabasePath() {
            importedDatabasePath = path
        }
    }
}
