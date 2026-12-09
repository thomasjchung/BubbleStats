import SwiftUI

@MainActor
enum ImageExportService {
    /// 9:16 story-sized image (1170 × 2080 px), ready for Instagram/Snap stories.
    static func render(story: Story) -> UIImage? {
        let size = CGSize(width: 390, height: 693)
        let view = StoryCardView(story: story)
            .environment(\.isExportRender, true)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}
