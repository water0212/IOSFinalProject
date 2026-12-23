import SwiftUI
import AVFoundation

let paper = Color(red: 1, green: 0.979, blue: 0.896)
let coral = Color(red: 1, green: 0.51, blue: 0.31)
let wood = Color(red: 0.72, green: 0.36, blue: 0.20)
let pine = Color(red: 0.05, green: 0.37, blue: 0.33)

struct Stationery: View {
    var ruled = false
    var body: some View {
        Canvas { c,s in
            let step = ruled ? 27.0 : 21.0
            for y in stride(from: 0.0, to: s.height, by: step) {
                c.fill(Path(CGRect(x:0,y:y,width:s.width,height:0.9)),with:.color(wood.opacity(0.13)))
            }
            if !ruled {
                for x in stride(from: 0.0, to: s.width, by: step) {
                    c.fill(Path(CGRect(x:x,y:0,width:0.9,height:s.height)),with:.color(wood.opacity(0.11)))
                }
            } else {
                c.fill(Path(CGRect(x:12,y:0,width:1.5,height:s.height)),with:.color(coral.opacity(0.6)))
            }
        }.background(LinearGradient(colors:[paper, Color(red:1,green:0.89,blue:0.72)],startPoint:.top,endPoint:.bottom))
        .ignoresSafeArea().allowsHitTesting(false)
    }
}

struct Tape: View {
    var tint: Color = lemon
    var body: some View {
        HStack(spacing:6) {
            ForEach(0..<7,id: \.self) { _ in Rectangle().fill(.white.opacity(0.4)).frame(width:3).rotationEffect(.degrees(26)) }
        }.frame(width:65,height:17).background(tint.opacity(0.88)).clipped()
            .rotationEffect(.degrees(-5)).offset(y:-9).allowsHitTesting(false)
    }
}

struct Shelf: View {
    var body: some View {
        RoundedRectangle(cornerRadius:4).fill(wood)
            .overlay(alignment:.top) { Capsule().fill(Color(red:1,green:0.73,blue:0.44)).frame(height:6) }
            .overlay { HStack { Circle().frame(width:4); Spacer(); Circle().frame(width:4) }.padding(.horizontal,10).foregroundStyle(ink.opacity(0.6)) }
            .overlay(RoundedRectangle(cornerRadius:4).stroke(ink,lineWidth:1.5))
            .frame(height:13)
    }
}

struct CameraBuddy: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:4).fill(coral).frame(width:18,height:10).outline(4).offset(x:-24,y:-27)
            RoundedRectangle(cornerRadius:5).fill(mint).frame(width:32,height:14).outline(5).offset(x:9,y:-26)
            RoundedRectangle(cornerRadius:12).fill(paper).frame(width:92,height:56).outline(12)
            Rectangle().fill(coral).frame(width:89,height:26).offset(y:4)
            HStack(spacing:51) {
                ForEach(0..<2,id:\.self) { _ in
                    VStack(spacing:3) { Capsule().fill(ink).frame(width:6,height:9); Capsule().fill(.pink.opacity(0.55)).frame(width:11,height:4) }
                }
            }.offset(y:5)
            Circle().fill(mint).frame(width:42).outline(22)
            Circle().fill(ink).frame(width:32)
            Circle().fill(paper).frame(width:9).offset(x:-6,y:-6)
            Circle().fill(.white).frame(width:4).offset(x:6,y:6)
            Capsule().fill(ink).frame(width:15,height:5).offset(x:30,y:-20)
            Image(systemName:"sparkle").foregroundStyle(wood).offset(x:52,y:-29)
            Image(systemName:"sparkle").foregroundStyle(pine).offset(x:-54,y:21)
        }.frame(width:122,height:74).rotationEffect(.degrees(-7)).accessibilityHidden(true)
    }
}

extension View {
    func outline(_ radius: CGFloat) -> some View {
        overlay(RoundedRectangle(cornerRadius:radius).stroke(ink,lineWidth:2))
    }
    func printCard(_ radius: CGFloat = 10) -> some View {
        background(paper,in:RoundedRectangle(cornerRadius:radius))
            .outline(radius)
    }
}

struct FilmEdge: View {
    var body: some View {
        Canvas { c,s in
            for x in stride(from:6.0,to:s.width-8,by:16) {
                c.fill(Path(roundedRect:CGRect(x:x,y:0,width:8,height:5),cornerRadius:1),with:.color(paper))
            }
        }.frame(height:5).allowsHitTesting(false)
    }
}

struct FilmBadge: View {
    var body: some View {
        HStack(spacing:5) {
            ForEach([coral,lemon,mint],id:\.self) { color in Circle().fill(color).frame(width:8) }
            Text(verbatim:"35 MM   •   PHOTO LAB").font(.system(size:11,weight:.black,design:.monospaced)).tracking(1)
        }.fixedSize().foregroundStyle(ink)
    }
}

struct Scanner: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var moved = false
    var body: some View {
        GeometryReader { geo in
            if !reduce {
                LinearGradient(colors:[.clear,.white.opacity(0.65),.clear],startPoint:.leading,endPoint:.trailing)
                    .frame(width:54).offset(x:moved ? geo.size.width : -54)
                    .onAppear { withAnimation(.linear(duration:1.8).repeatForever(autoreverses:false)) { moved = true } }
            }
        }.clipped().allowsHitTesting(false)
    }
}

@MainActor final class LabSound {
    static let shared = LabSound()
    private var player: AVAudioPlayer?
    func play(_ name: String) {
        guard UserDefaults.standard.bool(forKey:"labSound"),
              let url = Bundle.main.url(forResource:name,withExtension:"wav") else { return }
        player = try? AVAudioPlayer(contentsOf:url)
        player?.play()
    }
}

struct Payout: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var landed = false
    var body: some View {
        if !reduce {
            Image(systemName:"dollarsign.circle.fill").font(.title).foregroundStyle(ink,lemon)
                .scaleEffect(landed ? 0.5 : 1.2)
                .opacity(landed ? 0 : 1)
                .offset(x:landed ? 0 : -115,y:landed ? 0 : 270)
                .onAppear { withAnimation(.easeIn(duration:0.64)) { landed = true } }
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
