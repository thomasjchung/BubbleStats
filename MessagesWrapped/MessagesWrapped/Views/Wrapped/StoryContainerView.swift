import SwiftUI

struct ShareableImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Full-screen, story-style player: progress bars on top, tap right/left to
/// move, swipe down to close, share any card as a 9:16 image.
struct StoryContainerView: View {
    @Bindable var viewModel: WrappedViewModel
    var onClose: () -> Void

    @State private var shareItem: ShareableImage?
    @State private var forward = true

    private var stories: [Story] { viewModel.stories }
    private var index: Int { min(max(viewModel.currentIndex, 0), max(stories.count - 1, 0)) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()

                if !stories.isEmpty {
                    let story = stories[index]
                    StoryCardView(
                        story: story,
                        onShareSummary: { share(story) },
                        onWrapAnother: onClose
                    )
                    .id(story.id)
                    // Progress bar + header sit inside the safe area; keep card content below them.
                    .environment(\.storyTopInset, geo.safeAreaInsets.top + 74)
                    .transition(.asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading),
                        removal: .move(edge: forward ? .leading : .trailing)))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { location in
                        location.x < geo.size.width * 0.3 ? back() : next()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { value in
                                let dx = value.translation.width, dy = value.translation.height
                                if dy > 140 && abs(dy) > abs(dx) { onClose() }
                                else if dx < -50 { next() }
                                else if dx > 50 { back() }
                            }
                    )

                    topBar(palette: WrappedPalette.at(story.paletteIndex), story: story)
                }
            }
        }
        .statusBarHidden()
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $shareItem) { item in
            ShareSheetView(image: item.image)
                .presentationDetents([.medium, .large])
        }
    }

    private func topBar(palette: WrappedPalette, story: Story) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(stories.indices, id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? palette.ink : palette.ink.opacity(0.25))
                        .frame(height: 3.5)
                }
            }
            HStack {
                Text("BUBBLESTATS")
                    .font(.kicker(11)).tracking(2)
                    .foregroundStyle(palette.ink)
                Spacer()
                Button { share(story) } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Share this card")
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Close")
            }
            .foregroundStyle(palette.ink)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .animation(.easeInOut(duration: 0.2), value: index)
    }

    private func next() {
        guard index < stories.count - 1 else { return }
        forward = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { viewModel.currentIndex = index + 1 }
    }

    private func back() {
        guard index > 0 else { return }
        forward = false
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { viewModel.currentIndex = index - 1 }
    }

    private func share(_ story: Story) {
        if let image = ImageExportService.render(story: story) {
            shareItem = ShareableImage(image: image)
        }
    }
}

struct ShareSheetView: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
