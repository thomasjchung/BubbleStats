import SwiftUI
import AppKit

extension Color {
    init(hex: String) {
        let v = Int(hex, radix: 16)!
        self.init(red: Double((v >> 16) & 0xFF)/255, green: Double((v >> 8) & 0xFF)/255, blue: Double(v & 0xFF)/255)
    }
}
let lime = Color(hex: "C6F432"), pink = Color(hex: "FF5FA2"), cobalt = Color(hex: "3446F5")
let orange = Color(hex: "FF6A1F"), yellow = Color(hex: "FFE24A"), ink = Color(hex: "101010"), lilac = Color(hex: "C3A6FF")

struct Starburst: Shape {
    var points: Int; var inner: CGFloat = 0.62
    func path(in r: CGRect) -> Path {
        var p = Path(); let c = CGPoint(x: r.midX, y: r.midY); let R = min(r.width, r.height)/2
        for i in 0..<(points*2) {
            let a = Double(i) * .pi / Double(points) - .pi/2
            let rad = i.isMultiple(of: 2) ? R : R*inner
            let pt = CGPoint(x: c.x + CGFloat(cos(a))*rad, y: c.y + CGFloat(sin(a))*rad)
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath(); return p
    }
}

struct Bubble: Shape {
    func path(in r: CGRect) -> Path {
        let body = Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height*0.84), cornerRadius: r.height*0.3)
        var t = Path()
        t.move(to: CGPoint(x: r.minX + r.width*0.14, y: r.minY + r.height*0.62))
        t.addLine(to: CGPoint(x: r.minX + r.width*0.36, y: r.minY + r.height*0.80))
        t.addQuadCurve(to: CGPoint(x: r.minX + r.width*0.02, y: r.maxY),
                       control: CGPoint(x: r.minX + r.width*0.20, y: r.minY + r.height*0.98))
        t.addQuadCurve(to: CGPoint(x: r.minX + r.width*0.14, y: r.minY + r.height*0.62),
                       control: CGPoint(x: r.minX + r.width*0.13, y: r.minY + r.height*0.90))
        t.closeSubpath()
        let p = body.union(t)
        return p
    }
}

struct Icon: View {
    var body: some View {
        ZStack {
            cobalt
            // concentric lime rings from top-left
            ForEach(0..<4, id: \.self) { i in
                Circle().stroke(lime, lineWidth: 30)
                    .frame(width: 260 + CGFloat(i)*170, height: 260 + CGFloat(i)*170)
                    .position(x: 40, y: 40)
            }
            // big pink sun bottom-right
            Circle().fill(pink).frame(width: 820, height: 820).position(x: 1000, y: 1010)
            // orange starburst bottom-left
            Starburst(points: 14).fill(orange).frame(width: 380, height: 380)
                .rotationEffect(.degrees(8)).position(x: 110, y: 960)

            // bubble with hard shadow
            let bw: CGFloat = 640, bh: CGFloat = 520
            Bubble().fill(ink).frame(width: bw, height: bh).position(x: 512 + 26, y: 500 + 26)
            Bubble().fill(lime).frame(width: bw, height: bh).position(x: 512, y: 500)
            Bubble().stroke(ink, lineWidth: 14).frame(width: bw, height: bh).position(x: 512, y: 500)

            // rising bars inside bubble
            HStack(alignment: .bottom, spacing: 34) {
                ForEach(Array([(150.0, pink), (230.0, orange), (310.0, cobalt)].enumerated()), id: \.offset) { _, b in
                    RoundedRectangle(cornerRadius: 22).fill(b.1)
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(ink, lineWidth: 12))
                        .frame(width: 112, height: b.0)
                }
            }
            .position(x: 512, y: 455)
            .offset(y: 0)

            // yellow sparkle popping off the corner
            Starburst(points: 4, inner: 0.28).fill(yellow)
                .overlay(Starburst(points: 4, inner: 0.28).stroke(ink, lineWidth: 12))
                .frame(width: 230, height: 230).position(x: 800, y: 245)
            Starburst(points: 4, inner: 0.28).fill(Color.white)
                .overlay(Starburst(points: 4, inner: 0.28).stroke(ink, lineWidth: 8))
                .frame(width: 100, height: 100).position(x: 905, y: 395)
        }
        .frame(width: 1024, height: 1024)
        .clipped()
    }
}

@MainActor func render() {
    let r = ImageRenderer(content: Icon())
    r.scale = 1
    guard let cg = r.cgImage else { fatalError("render failed") }
    // flatten to opaque RGB (App Store icons must have no alpha)
    let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
MainActor.assumeIsolated { render() }
