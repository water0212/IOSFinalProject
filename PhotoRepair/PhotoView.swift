import SwiftUI

extension Damage {
    var label: String {
        switch self {
        case .missing: return L("缺失")
        case .wear: return L("磨損")
        case .fade: return L("褪色")
        case .noise: return L("噪聲")
        }
    }
}

extension Region {
    var label: String {
        switch self {
        case .topLeft: return L("左上")
        case .topRight: return L("右上")
        case .bottomLeft: return L("左下")
        case .bottomRight: return L("右下")
        }
    }

    func anchor(in size: CGSize) -> CGPoint {
        let right = self == .topRight || self == .bottomRight
        let bottom = self == .bottomLeft || self == .bottomRight
        return CGPoint(x: size.width * (right ? 0.82 : 0.18),
                       y: size.height * (bottom ? 0.76 : 0.24))
    }
}

extension Stage {
    var label: String {
        switch self {
        case .waiting: return L("待修復")
        case .repairing: return L("修復中")
        case .ready: return L("可交付")
        case .queuedFinish: return L("等待加工")
        case .finishing: return L("加工中")
        case .polished: return L("已加工")
        case .delivered, .deliveredPolished: return L("已交付")
        }
    }
}

struct PhotoView: View {
    let job: Job
    let heatmap: Bool

    var body: some View {
        GeometryReader { geometry in
            Image("photo\(job.id)")
                .resizable()
                .scaledToFill()
                .saturation(job.variant == .faded && [.waiting, .repairing].contains(job.stage) ? 0.12 : 1)
                .saturation([Stage.polished, .deliveredPolished].contains(job.stage) ? 1.45 : 1)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .overlay {
                    if job.stage == .waiting || job.stage == .repairing {
                        Canvas { context, size in
                            job.drawDamage(&context, size: size, highlight: heatmap)
                        }
                    }
                }
                .clipped()
        }
        .aspectRatio(4 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityLabel(L("待處理照片"))
    }
}

extension Job {
    func drawDamage(_ ctx: inout GraphicsContext, size: CGSize, highlight: Bool) {
        let w = size.width, h = size.height
        let scale = w / 320
        // Draw in a 320 × 240 reference frame. Edge defects follow the real paper edges.
        ctx.scaleBy(x: scale, y: h / 240)
        let x: CGFloat = [.topLeft, .bottomLeft].contains(region) ? 1 : -1
        let y: CGFloat = [.topLeft, .topRight].contains(region) ? 1 : -1
        ctx.translateBy(x: x > 0 ? 0 : 320, y: y > 0 ? 0 : 240)
        ctx.scaleBy(x: x, y: y)
        let paper = Color(red: 1, green: 0.95, blue: 0.82)
        var seed: UInt32 = 4207
        func random(_ n: UInt32) -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat((seed >> 12) % n)
        }
        var ring = CGRect(x: 12, y: 22, width: 94, height: 76)
        switch variant {
        case .corner, .tear, .hole:
            var path = Path()
            if variant == .hole {
                for i in 0..<48 {
                    let a = CGFloat(i) * .pi / 24
                    let r = 21 + random(6)
                    let p = CGPoint(x: 58 + cos(a)*r, y: 58 + sin(a)*r)
                    if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
            } else if variant == .corner {
                ring = CGRect(x: 2, y: 2, width: 76, height: 70)
                path.move(to: .zero)
                for i in 0...14 {
                    path.addLine(to: CGPoint(x: CGFloat(14-i)*5, y: CGFloat(i)*4 + random(6)))
                }
            } else {
                path.move(to: CGPoint(x: 0, y: 30))
                for i in 0...12 {
                    path.addLine(to: CGPoint(x: CGFloat(i*8), y: CGFloat(30+i*4) + random(12)))
                }
                for i in (0...12).reversed() {
                    path.addLine(to: CGPoint(x: CGFloat(i*8), y: CGFloat(56+i*2) + random(8)))
                }
            }
            path.closeSubpath()
            ctx.stroke(path, with: .color(.black.opacity(0.4)), lineWidth: 7)
            ctx.stroke(path, with: .color(.white), lineWidth: 4)
            ctx.fill(path, with: .color(paper))
        case .fine, .parallel, .scuff:
            let count = variant == .fine ? 1 : (variant == .parallel ? 4 : 62)
            for i in 0..<count {
                let dx = variant == .scuff ? random(42) : CGFloat(i * 8)
                let dy = variant == .scuff ? random(30) : 0
                let length: CGFloat = variant == .fine ? 61 : (variant == .parallel ? 44 : 10 + random(31))
                var line = Path()
                line.move(to: CGPoint(x: 24 + dx, y: 80 - dy))
                line.addLine(to: CGPoint(x: 24 + dx + length, y: 80 - dy - length * (variant == .scuff ? 0.35 : 0.9)))
                ctx.stroke(line, with: .color(.black.opacity(0.23)), lineWidth: 4)
                ctx.stroke(line, with: .color(.white.opacity(0.88)), lineWidth: variant == .fine ? 1.7 : 2.5)
            }
        case .mono, .chroma, .coarse:
            let colors: [Color] = variant == .chroma ? [.pink,.cyan,.green,.yellow,.red,.blue] : [.white,.black]
            let side: CGFloat = variant == .coarse ? 7 : 2.4
            for _ in 0..<(variant == .coarse ? 66 : 270) {
                let rect = CGRect(x: 28 + random(56), y: 36 + random(42), width: side, height: side)
                ctx.fill(Path(rect), with: .color(colors[Int(random(UInt32(colors.count)))].opacity(0.92)))
            }
        case .bleach, .yellow:
            let color = variant == .bleach ? Color.white : Color.orange
            let center = CGPoint(x: 58, y: 58)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 120, height: 120)),
                     with: .radialGradient(Gradient(colors: [color.opacity(0.94), color.opacity(0.65), .clear]), center: center, startRadius: 10, endRadius: 55))
        case .faded:
            ring = CGRect(x: 4, y: 4, width: 312, height: 232)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 320, height: 240)), with: .color(.white.opacity(0.38)))
        }
        if highlight {
            ctx.stroke(Path(roundedRect: ring, cornerRadius: 15), with: .color(.orange), lineWidth: 3)
        }
    }
}
