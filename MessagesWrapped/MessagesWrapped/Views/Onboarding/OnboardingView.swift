import SwiftUI

struct OnboardingView: View {
    @Binding var isComplete: Bool
    @State private var currentPage = 0

    private struct Page {
        let kicker: String
        let title: String
        let body: String
        let palette: WrappedPalette
        let decor: Int
    }

    private let pages: [Page] = [
        Page(kicker: "Welcome to BubbleStats",
             title: "Your texts,\nwrapped.",
             body: "Who double-texts. Who replies in 4 seconds. Who's the group chat's night owl. Find out.",
             palette: WrappedPalette.at(0), decor: 0),
        Page(kicker: "Step 1 · On your Mac",
             title: "Grab your chat.db",
             body: "Open Finder, press ⌘⇧G and go to ~/Library/Messages. Copy chat.db to your iPhone with AirDrop or iCloud Drive.",
             palette: WrappedPalette.at(2), decor: 1),
        Page(kicker: "Step 2 · Right here",
             title: "Pick a person.\nOr a group chat.",
             body: "Everything is analyzed on your device. Your messages never leave your phone.",
             palette: WrappedPalette.at(3), decor: 4)
    ]

    var body: some View {
        let page = pages[currentPage]
        ZStack {
            page.palette.background.ignoresSafeArea()
            StoryDecor(variant: page.decor, palette: page.palette)
                .ignoresSafeArea()
                .id(currentPage)

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 4) {
                    ForEach(pages.indices, id: \.self) { i in
                        Capsule().fill(i <= currentPage ? page.palette.ink : page.palette.ink.opacity(0.25))
                            .frame(height: 3.5)
                    }
                }
                .padding(.top, 8)

                Spacer()
                Kicker(text: page.kicker, color: page.palette.ink)
                DisplayText(text: page.title, size: 64, color: page.palette.ink)
                Text(page.body)
                    .font(.bodyBold(19))
                    .foregroundStyle(page.palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Spacer()

                Button {
                    if currentPage < pages.count - 1 {
                        withAnimation(.snappy) { currentPage += 1 }
                    } else {
                        isComplete = true
                    }
                } label: {
                    Text(currentPage < pages.count - 1 ? "Next" : "Let's go")
                }
                .buttonStyle(PillButtonStyle(fill: page.palette.ink, ink: page.palette.background))

                Button("Skip") { isComplete = true }
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(page.palette.ink)
                    .frame(maxWidth: .infinity)
                    .opacity(currentPage < pages.count - 1 ? 1 : 0)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 10)
            .id("content-\(currentPage)")
            .transition(.opacity)
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -50, currentPage < pages.count - 1 { withAnimation(.snappy) { currentPage += 1 } }
            if v.translation.width > 50, currentPage > 0 { withAnimation(.snappy) { currentPage -= 1 } }
        })
    }
}
