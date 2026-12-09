import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Bindable var viewModel: ImportViewModel
    var onImportComplete: (String) -> Void
    @State private var showingInstructions = false

    var body: some View {
        ZStack {
            WrappedColors.background.ignoresSafeArea()
            StoryDecor(variant: 3, palette: WrappedPalette.at(1))
                .ignoresSafeArea()
                .opacity(0.9)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Spacer(minLength: 150)

                    Kicker(text: "BubbleStats", color: WrappedColors.lime)
                    Text("Import your\nmessages")
                        .font(.display(60))
                        .foregroundStyle(WrappedColors.textPrimary)
                    Text("Drop in your chat.db and we'll wrap any 1:1 or group chat.")
                        .font(.bodyBold(18))
                        .foregroundStyle(WrappedColors.textSecondary)

                    VStack(spacing: 12) {
                        Button {
                            viewModel.isShowingFilePicker = true
                        } label: {
                            Label("Choose chat.db", systemImage: "doc.badge.plus")
                        }
                        .buttonStyle(PillButtonStyle())
                        .disabled(viewModel.isImporting)

                        if viewModel.hasExistingDatabase {
                            Button {
                                viewModel.useExistingDatabase()
                            } label: {
                                Label("Use last import", systemImage: "arrow.clockwise")
                            }
                            .buttonStyle(OutlinePillButtonStyle())
                            .disabled(viewModel.isImporting)
                        }
                    }
                    .padding(.top, 8)

                    if viewModel.isImporting {
                        HStack(spacing: 10) {
                            ProgressView().tint(WrappedColors.lime)
                            Text("Copying & checking your database…")
                                .font(.bodyBold(15))
                                .foregroundStyle(WrappedColors.textSecondary)
                        }
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.bodyBold(15))
                            .foregroundStyle(WrappedColors.pink)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        withAnimation(.snappy) { showingInstructions.toggle() }
                    } label: {
                        HStack {
                            Text("Where do I find chat.db?")
                            Spacer()
                            Image(systemName: showingInstructions ? "minus" : "plus")
                        }
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(WrappedColors.lime)
                    }
                    .padding(.top, 10)

                    if showingInstructions {
                        instructionsView
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 24)
            }
            .scrollIndicators(.hidden)
        }
        .fileImporter(
            isPresented: $viewModel.isShowingFilePicker,
            allowedContentTypes: [.database, .data, .item],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    viewModel.importFile(from: .success(url))
                }
            case .failure(let error):
                viewModel.importFile(from: .failure(error))
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            viewModel.importedDatabasePath = nil
            viewModel.errorMessage = nil
        }
        .onChange(of: viewModel.importedDatabasePath) { _, newValue in
            if let path = newValue {
                onImportComplete(path)
            }
        }
    }

    private var instructionsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            step(1, "Open the Messages folder",
                 "On your Mac, open **Finder** and press **⌘⇧G**. Type `~/Library/Messages` and press Return.")
            step(2, "Copy chat.db",
                 "AirDrop **chat.db** to your iPhone or save it to **iCloud Drive**.")
            step(3, "Import it here",
                 "Tap **Choose chat.db** and pick the file.")
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(WrappedColors.surface))
    }

    private func step(_ number: Int, _ title: String, _ details: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.bigNumber(20))
                .foregroundStyle(Color(hex: "101010"))
                .frame(width: 30, height: 30)
                .background(Circle().fill(WrappedColors.lime))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(WrappedColors.textPrimary)
                Text(LocalizedStringKey(details))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WrappedColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
