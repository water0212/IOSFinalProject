import SwiftUI

extension Damage {
    var label: LocalizedStringKey {
        switch self {
        case .missing: return "缺失"
        case .wear: return "磨損"
        case .noise: return "噪聲"
        }
    }
}

extension Region {
    var label: LocalizedStringKey {
        switch self {
        case .topLeft: return "左上"
        case .topRight: return "右上"
        case .bottomLeft: return "左下"
        case .bottomRight: return "右下"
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
    var label: LocalizedStringKey {
        switch self {
        case .waiting: return "待修復"
        case .repairing: return "修復中"
        case .ready: return "可交付"
        case .queuedFinish: return "等待加工"
        case .finishing: return "加工中"
        case .polished: return "已加工"
        case .delivered, .deliveredPolished: return "已交付"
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
                .saturation([Stage.polished, .deliveredPolished].contains(job.stage) ? 0 : 1)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .overlay {
                    if job.stage == .waiting || job.stage == .repairing {
                        Canvas { context, size in
                            let point = job.region.anchor(in: size)
                            switch job.damage {
                            case .missing:
                                let outline = Path { path in
                                    path.move(to: CGPoint(x: point.x - 31, y: point.y - 16))
                                    path.addLine(to: CGPoint(x: point.x + 6, y: point.y - 25))
                                    path.addLine(to: CGPoint(x: point.x + 25, y: point.y - 6))
                                    path.addLine(to: CGPoint(x: point.x + 14, y: point.y + 22))
                                    path.addLine(to: CGPoint(x: point.x - 12, y: point.y + 18))
                                    path.closeSubpath()
                                }
                                context.fill(outline, with: .color(Color(red: 0.93, green: 0.90, blue: 0.82)))
                            case .wear:
                                for line in 0..<4 {
                                    let offset = Double(line) * 6
                                    let scratch = Path { path in
                                        path.move(to: CGPoint(x: point.x - 22 + offset, y: point.y + 16))
                                        path.addLine(to: CGPoint(x: point.x + 13 + offset, y: point.y - 18))
                                    }
                                    context.stroke(scratch, with: .color(.white.opacity(0.83)), lineWidth: 2)
                                }
                            case .noise:
                                for index in 0..<180 {
                                    let x = point.x - 31 + Double((index * 83) % 67)
                                    let y = point.y - 24 + Double((index * 61) % 49)
                                    let pixel = CGRect(x: x, y: y, width: 2, height: 2)
                                    context.fill(Path(pixel), with: .color(index.isMultiple(of: 2) ? .white : .black))
                                }
                            }
                            if heatmap {
                                let ring = CGRect(x: point.x - 40, y: point.y - 32, width: 80, height: 64)
                                context.stroke(Path(ellipseIn: ring), with: .color(.orange), lineWidth: 3)
                            }
                        }
                    }
                }
                .clipped()
        }
        .aspectRatio(4 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel("待處理照片")
    }
}
