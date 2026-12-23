import SwiftUI

struct Specimen: Identifiable {
    let id: Int
    let type: Damage
    let photo: Int
    let tint: Color
    var name: String { L(type.words[0]) }
    static let catalog = [
        Specimen(id: 1, type: .missing, photo: 1, tint: lemon),
        Specimen(id: 2, type: .wear, photo: 0, tint: mint),
        Specimen(id: 3, type: .noise, photo: 5, tint: .cyan),
        Specimen(id: 4, type: .fade, photo: 2, tint: .orange)
    ]

    func picture(_ branch: Branch) -> some View {
        PhotoView(job: Job(id: photo, damage: type, region: .topRight, arrivesAt: 0, branch: branch), heatmap: false)
    }
}

struct BranchGuide: View {
    let item: Specimen
    let game: Game
    @State private var selection: Branch?
    var body: some View {
        let current = selection ?? item.type.branches[0]
        item.picture(current).allowsHitTesting(false).padding(7).printCard(3)
            .overlay(alignment:.top) { Tape(tint:item.tint) }
            .padding(.vertical,10)
            .gesture(DragGesture(minimumDistance:30).onEnded { value in
                let list = item.type.branches
                guard let i = list.firstIndex(of:current), abs(value.translation.width) > abs(value.translation.height) else { return }
                selection = list[(i + (value.translation.width < 0 ? 1 : list.count-1)) % list.count]
            })
            .onChange(of:selection) { LabSound.shared.play("flip") }
        if game.known.contains(current) {
            Text(current.example).font(.body).lineSpacing(4)
        } else {
            Label(L("未知分支"), systemImage: "lock.fill").foregroundStyle(violet)
        }
        Text(L("點選分支，比較外觀")).font(.headline)
        HStack(spacing: 6) {
            ForEach(item.type.branches, id: \.self) { branch in
                Button { selection = branch } label: {
                    Text(game.title(for: branch)).font(.subheadline.bold()).minimumScaleFactor(0.75).lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(current == branch ? Color.white : ink)
                        .background(current == branch ? violet : item.tint.opacity(0.26), in: Capsule())
                }.buttonStyle(.plain)
            }
        }
        let attempts = game.attempts(for: current)
        let success = game.unlockDescriptions?[current.rawValue]
        if game.known.contains(current) {
            HStack {
                Label(L("精準描述破損可節省時間。"), systemImage: "timer").font(.subheadline)
                Spacer()
                Label(L("已發現"),systemImage:"checkmark.seal.fill")
                    .font(.caption.bold()).foregroundStyle(pine).padding(6)
                    .overlay(RoundedRectangle(cornerRadius:4).stroke(pine,lineWidth:2))
                    .rotationEffect(.degrees(-7))
            }
        } else {
            Text(attempts.isEmpty ? L("用自己的話描述這種破損，確認答對後就能解鎖教學。") : L("下次試著描述形狀、邊緣或紋理，讓 AI 更容易辨認。"))
                .font(.subheadline).lineSpacing(4).padding()
                .background(violet.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        }
        if success != nil || !attempts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if let success {
                    Label(L("成功解鎖的描述"), systemImage: "checkmark.seal.fill")
                        .font(.headline).foregroundStyle(ink)
                    phraseCard(success, tint: mint.opacity(0.34))
                }
                if !attempts.isEmpty {
                    Label(L("先前試過的描述"), systemImage: "clock.arrow.circlepath")
                        .font(.headline).foregroundStyle(violet)
                    ForEach(attempts, id: \.self) { phrase in
                        phraseCard(phrase, tint: .white)
                    }
                }
            }.padding(14).background(violet.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func phraseCard(_ text: String, tint: Color) -> some View {
        Text(verbatim: text).font(.body).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12).background(tint, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Gallery: View {
    let game: Game
    let report: () -> Void
    let returnToLogin: () -> Void
    let reset: () -> Void
    @State private var confirmReset = false
    let start: () -> Void
    @State private var selected: Specimen?
    @State private var help = false
    @AppStorage("labSound") private var sound = false

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing:16) {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        FilmBadge()
                        Text(L("破損圖鑑")).font(.title.bold())
                        Text(L("已發現 {0} / {1} 種分支", game.known.count, Branch.allCases.count)).font(.caption).foregroundStyle(pine)
                    }
                    Spacer()
                    CameraBuddy().scaleEffect(0.86)
                }
                ForEach(0..<2,id: \.self) { row in
                    VStack(spacing:3) {
                        HStack(spacing:22) {
                            ForEach(Specimen.catalog.filter { ($0.id-1)/2 == row }) { item in
                                specimenCard(item)
                            }
                        }.padding(.horizontal,11)
                        Shelf()
                    }
                }
            }.padding(.bottom,4)
            if game.shift > 0 {
                Button(action: report) {
                    Label(L("上局統計  ·  交件 {0}/6  ·  ${1}", game.delivered, game.earned.coins), systemImage: "chart.bar.fill")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(Sticker(color: mint)).accessibilityLabel(L("上局統計"))
            } else {
                Label(L("每班 90 秒　•　6 張照片"), systemImage: "timer").foregroundStyle(ink)
            }
            Button(action: start) {
                Label(L("開始修復"), systemImage: "play.fill").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 54)
            }.buttonStyle(Sticker(color:coral))
        }
        .safeAreaPadding(.bottom, 72)
        .sheet(item: $selected) { item in
            panel(item.name) {
                BranchGuide(item: item, game: game)
            }
        }
        .sheet(isPresented: $help) {
            panel(L("遊玩教學")) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i+1)").frame(width: 32, height: 32).background(mint, in: Circle())
                        VStack(alignment: .leading, spacing: 5) {
                            Text(step.0).font(.headline)
                            Text(step.1).font(.body).lineSpacing(3)
                        }
                    }
                }
            }
        }
        .overlay(alignment: .bottom) {
            HStack {
                Menu {
                    LanguageMenu(compact: true)
                    Toggle(L("音效"),isOn:$sound)
                    Button(action: returnToLogin) {
                        Label(L("返回登入頁面"), systemImage:"rectangle.portrait.and.arrow.right")
                    }
                    Divider()
                    Button(L("重置進度"),role:.destructive) { confirmReset = true }
                } label: {
                    Label(L("設定"), systemImage: "gearshape.fill")
                        .font(.subheadline).foregroundStyle(ink).frame(minHeight: 44)
                }.buttonStyle(.plain)
                Spacer()
                Button { help = true } label: {
                    Label(L("教學"), systemImage: "questionmark.circle.fill")
                }.buttonStyle(Sticker(color: mint))
            }
        }
        .alert(L("重置遊玩進度？"), isPresented: $confirmReset) {
            Button(L("取消"), role: .cancel) {}
            Button(L("確認重置"), role: .destructive, action: reset)
        } message: {
            Text(L("將清除目前玩家的進度及紀錄。登入帳號的重置會同步至其他裝置，無法復原。"))
        }
    }

    private func specimenCard(_ item: Specimen) -> some View {
        let count = item.type.branches.filter(game.known.contains).count
        return Button {
            LabSound.shared.play("flip")
            selected = item
        } label: {
            VStack(spacing:5) {
                item.picture(item.type.branches[0]).allowsHitTesting(false)
                    .overlay(alignment:.bottomLeading) {
                        Text(String(format:"%02d",item.id)).font(.caption2.monospaced().bold()).padding(3).background(item.tint)
                    }
                HStack(spacing:4) {
                    Text(item.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    ForEach(item.type.branches,id: \.self) { branch in
                        Circle().fill(game.known.contains(branch) ? item.tint : paper)
                            .frame(width:9,height:9).overlay(Circle().stroke(ink,lineWidth:1))
                    }
                }.padding(.horizontal,3)
            }.padding(7).padding(.bottom,2).printCard(4)
                .overlay { if count == item.type.branches.count { RoundedRectangle(cornerRadius:4).strokeBorder(lemon,lineWidth:4) } }
                .overlay(alignment:.top) { Tape(tint:item.tint) }
                .rotationEffect(.degrees(item.id % 2 == 1 ? -2 : 2))
        }.buttonStyle(.plain).accessibilityLabel(item.name).accessibilityValue("\(count)/3").accessibilityIdentifier("frame-\(item.id)")
    }

    var steps: [(String, String)] { [
        (L("觀察照片"), L("每輪 90 秒，照片會接續送達。請在下方輸入匡輸入破損樣式與方位．")),
        (L("告訴 AI"), L("由ＡＩ判讀玩家輸入，等待時照常倒數，縮圖變藍時可回來確認。")),
        (L("確認並排隊"), L("按「確認標記」。根據描述正確度減少對應的修復時間，最多減少至5秒．等待時可切換其他照片。")),
        (L("交件收款"), L("修補完成後需手動交付，也可選擇上色賺取更多金額，時間截止時未交付的圖片收益減半．升級自動交付後時間截止將會將未交付的圖片交付，一般圖片 $30，上色後 $45。交件 2、4、6 張圖片各得一、二、三星評價。")),
        (L("升級工具"), L("兩種判斷章分別填寫位置與大類。自動交件機只在倒數結束時生效，將可交件成品按全價交付。"))
    ] }

    func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) { content() }.padding(20)
            }.background(Stationery(ruled:true)).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button(L("完成")) { selected = nil; help = false } }
        }.buttonStyle(.automatic).presentationDragIndicator(.visible)
    }
}
