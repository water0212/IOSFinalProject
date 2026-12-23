import SwiftUI

struct Requirements: View {
    let game: Game
    let index: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if game.running, let job = game.jobs.first(where: { $0.id == index }) {
                        HStack {
                            Text(L("照片 0{0}", index + 1))
                            Spacer()
                            Text(job.mark != nil && job.stage == .waiting ? L("已標記") : job.stage.label)
                        }.foregroundStyle(violet)
                        if job.stage != .waiting || job.mark != nil {
                            Text(job.mark?.autoColor == true ? L("已預約上色。加工完成後即可交件。") : L("這張已完成標記。以下用語供下一張照片參考。"))
                                .font(.subheadline)
                        }
                    }
                    section(L("標示方位"), L("必填"), mint) {
                        Text(L("左上　右上　左下　右下"))
                        Text(L("輸入方位或用方位判斷章點選照片。若影響整張照片，可直接描述整張。")).font(.subheadline)
                    }
                    section(L("破損樣式"), L("擇一"), lemon) {
                        ForEach(Damage.allCases, id: \.self) { damage in
                            HStack {
                                Text(damage.label).foregroundStyle(violet)
                                Spacer()
                                Text(damage.branches.map { game.title(for: $0) }.joined(separator: "、")).font(.subheadline)
                            }
                        }
                        Text(L("未知分支需用文字探索，精確答對後解鎖。只描述大類也能修復。")).font(.footnote)
                        if !game.canPickBranch { Text(L("文字可直接描述分支。")).font(.footnote) }
                    }
                    section(L("加工步驟"), game.colorKit == true ? L("選填") : L("未解鎖"), mint) {
                        Text(L("上色　補色　讓顏色更鮮豔"))
                        Text(game.colorKit == true ? L("加在描述最後，確認後將在照片修補好後自動上色。花 6 秒，多 $15。") : L("到商店花 $80 購買「自動上色機」，即可用文字預約上色。也可修好後手動上色。")).font(.subheadline)
                    }
                    Text(L("試著這樣說")).foregroundStyle(violet)
                    Text(game.colorKit == true ? L("「右下角有幾條刮痕，修好後幫我補色。」") : L("「右下角有幾條細細的刮痕。」"))
                }.padding(18)
            }
            .background(Stationery(ruled:true))
            .navigationTitle(L("需求")).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(L("完成")) { dismiss() } }
        }.buttonStyle(.automatic)
    }

    func section<Content: View>(_ title: String, _ status: String, _ tint: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text(status).font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 5).background(tint, in: Capsule())
            }
            content()
        }.padding(16).printCard()
    }
}
