import SwiftUI

struct ProcessingView: View {
    let title: String
    let isGroup: Bool
    let errorMessage: String?
    var onBack: () -> Void

    @State private var lineIndex = 0
    @State private var spin = false
    @State private var pulse = false

    private var lines: [String] {
        isGroup
            ? ["Counting every 'lol'…", "Finding the group's night owl…", "Tallying the tapbacks…",
               "Exposing the lurkers…", "Handing out superlatives…"]
            : ["Counting every 'lol'…", "Measuring double texts…", "Timing your replies…",
               "Finding your peak hour…", "Picking your texting personality…"]
    }

    private let timer = Timer.publish(every: 1.1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            (errorMessage == nil ? WrappedColors.lime : WrappedColors.pink)
                .ignoresSafeArea()
                // Decorative shapes are larger than the screen; keeping them in an
                // overlay stops them from stretching the layout (which made the
                // whole screen look zoomed in).
                .overlay {
                    GeometryReader { geo in
                        ZStack {
                            Starburst(points: 14, innerRatio: 0.7)
                                .fill(Color(hex: "101010"))
                                .frame(width: geo.size.width * 1.3, height: geo.size.width * 1.3)
                                .rotationEffect(.degrees(spin ? 360 : 0))
                                .position(x: geo.size.width * 0.95, y: geo.size.height * 0.98)
                            Circle()
                                .fill(errorMessage == nil ? WrappedColors.cobalt : WrappedColors.yellow)
                                .frame(width: geo.size.width * 0.45, height: geo.size.width * 0.45)
                                .scaleEffect(pulse ? 1.08 : 0.92)
                                .position(x: geo.size.width * 0.15, y: geo.size.height * 0.14)
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
                .clipped()

            VStack(alignment: .leading, spacing: 14) {
                Spacer()
                if let errorMessage {
                    Text("Hmm.")
                        .font(.display(72))
                    Text(errorMessage)
                        .font(.bodyBold(19))
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Go back", action: onBack)
                        .buttonStyle(PillButtonStyle(fill: Color(hex: "101010"), ink: WrappedColors.textPrimary))
                        .padding(.top, 10)
                } else {
                    Text("Wrapping up")
                        .font(.kicker(13))
                    Text(title)
                        .font(.display(58))
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                    Text(lines[lineIndex % lines.count])
                        .font(.bodyBold(19))
                        .id(lineIndex)
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .opacity))
                }
                Spacer()
                Spacer()
            }
            .foregroundStyle(Color(hex: "101010"))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 26)
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            withAnimation(.linear(duration: 12).repeatForever(autoreverses: false)) { spin = true }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .onReceive(timer) { _ in
            guard errorMessage == nil else { return }
            withAnimation(.snappy) { lineIndex += 1 }
        }
    }
}
