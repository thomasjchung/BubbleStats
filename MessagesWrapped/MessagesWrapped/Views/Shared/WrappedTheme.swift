import SwiftUI

// MARK: - App-wide tokens (non-story screens)

enum WrappedColors {
    static let background = Color(hex: "0E0E0E")
    static let surface = Color(hex: "1C1C1C")
    static let textPrimary = Color(hex: "F7F3EA")
    static let textSecondary = Color(hex: "F7F3EA").opacity(0.65)
    static let textTertiary = Color(hex: "F7F3EA").opacity(0.38)
    static let cardBorder = Color.white.opacity(0.08)
    static let lime = Color(hex: "C6F432")
    static let pink = Color(hex: "FF5FA2")
    static let cobalt = Color(hex: "3446F5")
    static let orange = Color(hex: "FF6A1F")
    static let lilac = Color(hex: "C3A6FF")
    static let yellow = Color(hex: "FFE24A")
}

// MARK: - Story palettes

struct WrappedPalette {
    let background: Color
    let ink: Color
    let accent: Color
    /// Color for text sitting *on* the accent.
    let onAccent: Color

    var soft: Color { ink.opacity(0.72) }
    var faint: Color { ink.opacity(0.14) }

    static let all: [WrappedPalette] = [
        .init(background: Color(hex: "C6F432"), ink: Color(hex: "101010"), accent: Color(hex: "7B2CF5"), onAccent: Color(hex: "F7F3EA")),
        .init(background: Color(hex: "101010"), ink: Color(hex: "F7F3EA"), accent: Color(hex: "C6F432"), onAccent: Color(hex: "101010")),
        .init(background: Color(hex: "FF5FA2"), ink: Color(hex: "1A0710"), accent: Color(hex: "FFE24A"), onAccent: Color(hex: "1A0710")),
        .init(background: Color(hex: "3446F5"), ink: Color(hex: "F7F3EA"), accent: Color(hex: "C6F432"), onAccent: Color(hex: "101010")),
        .init(background: Color(hex: "FFE24A"), ink: Color(hex: "141414"), accent: Color(hex: "FF4D2E"), onAccent: Color(hex: "F7F3EA")),
        .init(background: Color(hex: "C3A6FF"), ink: Color(hex: "140A26"), accent: Color(hex: "FF5FA2"), onAccent: Color(hex: "140A26")),
        .init(background: Color(hex: "FF6A1F"), ink: Color(hex: "1A0A02"), accent: Color(hex: "3446F5"), onAccent: Color(hex: "F7F3EA")),
        .init(background: Color(hex: "0B5E45"), ink: Color(hex: "F7F3EA"), accent: Color(hex: "FF9BD2"), onAccent: Color(hex: "101010")),
        .init(background: Color(hex: "F4EEE2"), ink: Color(hex: "121212"), accent: Color(hex: "3446F5"), onAccent: Color(hex: "F7F3EA")),
    ]

    static func at(_ index: Int) -> WrappedPalette { all[((index % all.count) + all.count) % all.count] }
}

// MARK: - Typography

extension Font {
    /// Heavy, condensed display type for headlines.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.condensed)
    }
    /// Giant compressed numerals.
    static func bigNumber(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.compressed).monospacedDigit()
    }
    /// Small all-caps labels.
    static func kicker(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .heavy).width(.expanded)
    }
    static func bodyBold(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }
}

struct Kicker: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text.uppercased())
            .font(.kicker(12))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

struct DisplayText: View {
    let text: String
    var size: CGFloat = 44
    let color: Color
    var lines: Int = 4
    var body: some View {
        Text(text)
            .font(.display(size))
            .tracking(-0.5)
            .foregroundStyle(color)
            .lineLimit(lines)
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Export / animation environment

private struct ExportRenderKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True while rendering a card to an image: all animations jump to their end state.
    var isExportRender: Bool {
        get { self[ExportRenderKey.self] }
        set { self[ExportRenderKey.self] = newValue }
    }
}

/// Springy entrance used by every element on a story card.
struct Reveal: ViewModifier {
    @Environment(\.isExportRender) private var exporting
    @State private var shown = false
    let delay: Double
    var offset: CGFloat = 40
    var scale: CGFloat = 1

    func body(content: Content) -> some View {
        let visible = exporting || shown
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : offset)
            .scaleEffect(visible ? 1 : scale)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.78).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func reveal(_ delay: Double = 0, offset: CGFloat = 40, scale: CGFloat = 1) -> some View {
        modifier(Reveal(delay: delay, offset: offset, scale: scale))
    }
}

/// A number that rolls up from zero.
struct CountUpText: View {
    @Environment(\.isExportRender) private var exporting
    let value: Int
    var delay: Double = 0.25
    @State private var current = 0

    var body: some View {
        Text(Fmt.number(exporting ? value : current))
            .contentTransition(.numericText(value: Double(current)))
            .onAppear {
                guard !exporting else { return }
                let steps = 24
                for i in 1...steps {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay + Double(i) * 0.035) {
                        let t = Double(i) / Double(steps)
                        let eased = 1 - pow(1 - t, 3)
                        withAnimation(.snappy(duration: 0.08)) {
                            current = Int((Double(value) * eased).rounded())
                        }
                    }
                }
            }
    }
}

// MARK: - Decorative shapes

struct Starburst: Shape {
    var points = 12
    var innerRatio: CGFloat = 0.62

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * innerRatio
        var path = Path()
        for i in 0..<(points * 2) {
            let r = i.isMultiple(of: 2) ? outer : inner
            let angle = Double(i) * .pi / Double(points) - .pi / 2
            let p = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
            i == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        path.closeSubpath()
        return path
    }
}

struct Squiggle: Shape {
    var waves = 5
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / CGFloat(waves * 2)
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        for i in 0..<(waves * 2) {
            let x = rect.minX + step * CGFloat(i + 1)
            let cy = i.isMultiple(of: 2) ? rect.minY : rect.maxY
            path.addQuadCurve(to: CGPoint(x: x, y: rect.midY), control: CGPoint(x: x - step / 2, y: cy))
        }
        return path
    }
}

/// Big, bold background shapes — one of several layouts per card.
struct StoryDecor: View {
    let variant: Int
    let palette: WrappedPalette
    @Environment(\.isExportRender) private var exporting
    @State private var spin = false
    @State private var float = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                // Shapes live in the bottom ~30% / corners so headlines stay clean.
                switch variant % 6 {
                case 0:
                    Circle().fill(palette.accent)
                        .frame(width: w * 1.1).position(x: w * 0.95, y: h * 1.05)
                    Circle().stroke(palette.ink.opacity(0.9), lineWidth: 3)
                        .frame(width: w * 0.3).position(x: w * 0.62, y: h * 0.82 + (float ? 6 : -6))
                case 1:
                    Starburst(points: 14).fill(palette.accent)
                        .frame(width: w * 0.8, height: w * 0.8)
                        .rotationEffect(.degrees(spin ? 360 : 0))
                        .position(x: w * 0.02, y: h * 1.0)
                case 2:
                    ForEach(0..<4, id: \.self) { i in
                        Capsule().fill(i.isMultiple(of: 2) ? palette.accent : palette.ink.opacity(0.9))
                            .frame(width: w * (0.35 + 0.12 * CGFloat(i % 3)), height: 26)
                            .position(x: w * 0.92, y: h * 0.9 + CGFloat(i) * 32 + (float ? 4 : -4) * CGFloat(i % 2 == 0 ? 1 : -1))
                    }
                case 3:
                    ForEach(0..<4, id: \.self) { i in
                        Circle().stroke(palette.accent, lineWidth: 14)
                            .frame(width: w * (0.3 + 0.28 * CGFloat(i)))
                    }
                    .position(x: w, y: h)
                    .scaleEffect(float ? 1.03 : 0.97, anchor: .bottomTrailing)
                case 4:
                    RoundedRectangle(cornerRadius: 40).fill(palette.accent)
                        .frame(width: w * 0.9, height: w * 0.9)
                        .rotationEffect(.degrees(spin ? 375 : 15))
                        .position(x: w * 1.05, y: h * 1.02)
                default:
                    let cols = 6
                    ForEach(0..<(cols * 3), id: \.self) { i in
                        Circle().fill(palette.ink.opacity(0.18))
                            .frame(width: 9, height: 9)
                            .position(x: w * 0.6 + CGFloat(i % cols) * 24, y: h * 0.8 + CGFloat(i / cols) * 24)
                    }
                    Capsule().fill(palette.accent)
                        .frame(width: w * 0.9, height: 110)
                        .rotationEffect(.degrees(-18))
                        .position(x: w * 0.25, y: h * (float ? 1.0 : 1.02))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            guard !exporting else { return }
            withAnimation(.linear(duration: 40).repeatForever(autoreverses: false)) { spin = true }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

// MARK: - Chat bubble

struct StoryBubble: View {
    let bubble: Bubble
    let palette: WrappedPalette
    var fullText = false

    var body: some View {
        HStack(alignment: .bottom) {
            if bubble.isMe { Spacer(minLength: 48) }
            VStack(alignment: bubble.isMe ? .trailing : .leading, spacing: 3) {
                if let sender = bubble.sender {
                    Text(sender.uppercased())
                        .font(.kicker(9))
                        .foregroundStyle(palette.soft)
                }
                Text(bubble.text)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(bubble.isMe ? palette.onAccent : palette.background)
                    .lineLimit(fullText ? nil : 4)
                    .fixedSize(horizontal: false, vertical: fullText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(bubble.isMe ? palette.accent : palette.ink)
                    )
            }
            if !bubble.isMe { Spacer(minLength: 48) }
        }
    }
}

// MARK: - Buttons

struct PillButtonStyle: ButtonStyle {
    var fill: Color = WrappedColors.lime
    var ink: Color = Color(hex: "101010")

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .heavy))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(Capsule().fill(fill))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct OutlinePillButtonStyle: ButtonStyle {
    var ink: Color = WrappedColors.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .heavy))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule().stroke(ink.opacity(0.5), lineWidth: 2))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

/// Colored initials avatar, consistent per name.
struct Avatar: View {
    let name: String
    var size: CGFloat = 46

    private static let fills: [Color] = [
        WrappedColors.lime, WrappedColors.pink, WrappedColors.cobalt,
        WrappedColors.orange, WrappedColors.lilac, WrappedColors.yellow
    ]

    private var color: Color {
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Self.fills[hash % Self.fills.count]
    }

    private var initials: String {
        if name.first?.isLetter != true { return "#" }
        let words = name.split(separator: " ")
        let first = words.first.map { String($0.prefix(1)) } ?? ""
        let last = words.count > 1 ? String(words.last!.prefix(1)) : ""
        return (first + last).uppercased()
    }

    var body: some View {
        Circle().fill(color)
            .frame(width: size, height: size)
            .overlay(
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .black).width(.condensed))
                    .foregroundStyle(color == WrappedColors.cobalt ? WrappedColors.textPrimary : Color(hex: "101010"))
            )
    }
}
