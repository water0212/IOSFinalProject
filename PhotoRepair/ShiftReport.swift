import ConfettiSwiftUI
import SwiftUI
import Charts

struct ShiftReport: View {
    let game: Game
    let home: () -> Void
    let replay: (() -> Void)?
    @State private var celebration = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var printed = false
    private var marked: [Job] { game.jobs.filter { $0.mark != nil } }
    private var colored: Int { game.jobs.filter { $0.stage == .deliveredPolished }.count }
    private var stars: Int { [2,4,6].filter { game.delivered >= $0 }.count }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(L("本局統計")).font(.title2.bold())
                Spacer()
                Text(L("第 {0} 班  ·  {1} 秒", game.shift, game.elapsed)).font(.subheadline)
            }.foregroundStyle(ink)
            Picker(L("報表"), selection: $page) {
                Text(L("本局總覽")).tag(0)
                Text(L("照片明細")).tag(1)
            }.pickerStyle(.segmented).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 9))
            ScrollView {
                VStack(spacing: 14) {
                    if page == 0 {
                        summary
                        if let found = game.newDiscoveries, !found.isEmpty {
                            panel(L("本局新發現"), icon: "lock.open.fill") {
                                Text(found.map { L($0.rawValue) }.joined(separator: " · "))
                                Text(L("已收進圖鑑，回首頁可查看教學。")).font(.caption)
                            }
                        }
                        income
                        accuracy
                    } else {
                        ForEach(game.jobs) { job in detail(job) }
                    }
                }
            }.id(page).scrollIndicators(.hidden)
            HStack(spacing: 12) {
                Button(action: home) { Label(replay == nil ? L("返回紀錄") : L("回首頁"), systemImage: "chevron.left").frame(maxWidth: .infinity) }
                    .buttonStyle(Sticker(color: .white))
                if let replay { Button(action: replay) { Label(L("再玩一局"), systemImage: "play.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(Sticker(color: lemon)) }
            }.padding(.bottom, 5)
        }
        .padding(.horizontal, 18).padding(.top, 12).frame(maxWidth: 540)
        .frame(maxWidth: .infinity)
        .background(Stationery())
        .font(.system(.body, design: .rounded, weight: .bold)).foregroundStyle(ink)
        .preferredColorScheme(.light)
        .confettiCannon(trigger: $celebration, num: 48)
        .onAppear { printed = true; if stars == 3 && replay != nil && !reduceMotion { celebration += 1 } }
    }

    var summary: some View {
        VStack(spacing: 10) {
            FilmBadge()
            Rectangle().fill(ink).frame(height:14).overlay { FilmEdge() }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < stars ? "star.fill" : "star")
                        .foregroundStyle(i < stars ? lemon : ink.opacity(0.3))
                        .font(.system(size: i == 1 ? 32 : 24))
                        .scaleEffect(printed || reduceMotion ? 1 : 0.01)
                        .animation(.spring(duration:0.45).delay(Double(i)*0.13),value:printed)
                }
            }.accessibilityLabel(L("{0} 星", stars))
            Text("$\(game.earned.coins)").font(.system(size: 44, weight: .heavy, design: .monospaced)).foregroundStyle(violet)
            Text(L("本局收入  ·  歷史最高 ${0}", max(game.record, game.earned).coins)).font(.subheadline)
            Divider().overlay(ink.opacity(0.4))
            HStack {
                metric(L("已交件"), "\(game.delivered)/\(game.jobs.count)")
                metric(L("最高連擊"), "×\(game.best)")
                metric(L("節省工時"), L("{0} 秒", game.savedSeconds))
            }
        }.foregroundStyle(ink).padding(16).printCard(3).padding(.top,6)
            .offset(y: printed || reduceMotion ? 0 : -55).animation(.easeOut(duration:0.35),value:printed)
    }

    func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.bold()).foregroundStyle(pine)
            Text(title).font(.caption)
        }.frame(maxWidth: .infinity)
    }

    var income: some View {
        let base = game.jobs.reduce(0.0) { $0 + $1.baseFee }
        let extra = game.jobs.reduce(0.0) { $0 + $1.colorFee }
        let amounts = [base, extra, game.earned - base - extra]
        let colors = [violet, Color.teal, Color.orange]
        let names = [L("交件基本費 ×{0}", game.delivered), L("上色加價 ×{0}", colored), L("連擊獎金")]
        return panel(L("收入明細"), icon: "dollarsign.circle.fill") {
            let late = game.jobs.filter { $0.halfPrice == true }.count
            let automatic = game.jobs.filter { $0.autoDelivered == true }.count - late
            if late > 0 { Text(L("逾時半價交付 {0} 張", late)).foregroundStyle(.orange) }
            if automatic > 0 { Text(L("自動全額交付 {0} 張", automatic)).foregroundStyle(violet) }
            if game.earned > 0 {
                Chart(0..<3, id: \.self) { i in
                    BarMark(x: .value(L("收入"), amounts[i]), y: .value(L("項目"), L("總計")))
                        .foregroundStyle(colors[i])
                }.chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(domain: 0...game.earned)
                    .frame(height: 17).clipShape(Capsule())
            }
            ForEach(0..<3, id: \.self) { i in
                HStack {
                    Circle().fill(colors[i]).frame(width: 10, height: 10)
                    Text(names[i])
                    Spacer()
                    Text("$\(amounts[i].coins)")
                }
            }
        }
    }

    var accuracy: some View {
        let positions = marked.filter { $0.variant != .faded }
        let attempts = marked.filter { $0.mark?.branch != nil }
        return panel(L("標記準確度"), icon: "scope") {
            rate(L("破損大類"), marked.filter { $0.mark?.damage == $0.damage }.count, marked.count)
            rate(L("方位"), positions.filter(\.locationCorrect).count, positions.count)
            rate(L("分支"), attempts.filter { $0.branchBonus > 0 }.count, attempts.count)
            Divider()
            Text(L("文字輸入 {0} 張　純印章 {1} 張", game.typed, marked.count - game.typed))
            Text(L("方位統計含手選方位，排除全圖效果。分支只計入有作答的照片。節省工時以已開工的排程計算。"))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    func rate(_ name: String, _ hits: Int, _ total: Int) -> some View {
        HStack {
            Text(name)
            Spacer()
            if total > 0 {
                Text("\(hits)/\(total)").foregroundStyle(.secondary)
                Text(Double(hits)/Double(total), format: .percent.precision(.fractionLength(0))).foregroundStyle(violet).frame(width: 62, alignment: .trailing)
            } else { Text(L("尚無資料")).foregroundStyle(.secondary) }
        }
    }

    func detail(_ job: Job) -> some View {
        let fee = job.fee.coins
        let position = job.variant == .faded ? L("整張") : L(job.region.words[0])
        return panel(L("照片 0{0}", job.id + 1), icon: "photo") {
            HStack(spacing: 12) {
                PhotoView(job: Job(id: job.id, damage: job.damage, region: job.region, arrivesAt: 0, branch: job.branch), heatmap: false)
                    .frame(width: 106).allowsHitTesting(false)
                VStack(alignment: .leading, spacing: 5) {
                    Text(job.halfPrice == true ? L("逾時半價") : job.autoDelivered == true ? L("自動交件") : (job.mark != nil && job.stage == .waiting ? L("已標記") : job.stage.label)).foregroundStyle(violet)
                    Text(L("交件費 ${0}", fee))
                    if job.stage != .waiting { Text(L("排定修復 {0} 秒", job.repairSeconds)).font(.caption) }
                }
            }
            Text(L("實際　{0} · {1} · {2}", position, L(job.damage.words[0]), game.title(for: job.variant)))
            if let mark = job.mark {
                let area = mark.branch == .faded ? L("整張") : (mark.region.map { L($0.words[0]) } ?? L("未定位"))
                Text(L("標記　{0} · {1} · {2}", area, L(mark.damage.words[0]), mark.branch.map { game.title(for: $0) } ?? L("未填分支")))
                    .foregroundStyle(.secondary)
                if job.branchBonus > 0 && job.stage != .waiting {
                    Label(L("分支正確，省下 3 秒"), systemImage: "checkmark.circle.fill").foregroundStyle(.teal)
                }
            } else { Text(L("尚未確認標記")).foregroundStyle(.secondary) }
        }
    }

    func panel<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(violet)
            content()
        }.font(.subheadline).padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .printCard(8)
    }
}
