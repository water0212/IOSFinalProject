import SwiftData
import FirebaseAuth
import TipKit
import ConfettiSwiftUI
import FirebaseAppCheck
import FirebaseCore
import Combine
import SwiftUI

let ink = Color(red: 0.20, green: 0.15, blue: 0.23)
let violet = Color(red: 0.65, green: 0.22, blue: 0.10)
let lemon = Color(red: 1, green: 0.79, blue: 0.30)
let mint = Color(red: 0.49, green: 0.84, blue: 0.72)

@main
struct PhotoRepairApp: App {
    init() {
        try? Tips.configure([.displayFrequency(.immediate)])
        if FirebaseApp.app() == nil,
           let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
           let options = FirebaseOptions(contentsOfFile: path),
           options.bundleID == Bundle.main.bundleIdentifier,
           options.apiKey?.isEmpty == false, options.projectID?.isEmpty == false {
            #if DEBUG && targetEnvironment(simulator)
            AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
            #endif
            FirebaseApp.configure(options: options)
        }
    }

    var body: some Scene { WindowGroup { AccountGate().environment(\.locale, StudioLanguage.shared.locale).preferredColorScheme(.light) }.modelContainer(for: [PlayerSave.self, ShiftLog.self]) }
}

struct Sticker: ButtonStyle {
    var color = lemon
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, 12).frame(minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 15)
                    .fill(color)
            }
            .outline(15)
            .offset(y: configuration.isPressed ? 3 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Studio: View {
    @Environment(\.scenePhase) var phase
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let profile: PlayerSave
    let logout: () -> Void
    @State private var game: Game
    @State private var history = false
    @State private var saveFailed = false
    @State private var celebration = 0

    let freeze: Bool
    let cloudStatus: String
    let sync: (() -> Void)?
    init(profile: PlayerSave, initial: Game, logout: @escaping () -> Void, freeze: Bool = false, cloudStatus: String = "", sync: (() -> Void)? = nil) {
        self.freeze = freeze
        self.cloudStatus = cloudStatus
        self.sync = sync
        self.profile = profile
        self.logout = logout
        _game = State(initialValue: initial)
        _paused = State(initialValue: initial.running)
    }

    private func persist(reset: Bool = false) {
        do { try Archive.persist(game, save: profile, in: context, reset: reset) }
        catch { context.rollback(); saveFailed = true }
    }

    @State private var index = 0
    @State private var reviews = ReviewStore()
    @State private var feedback = ""
    @State private var showStats = false
    @State private var paused = false
    @State private var requirements = false
    @State private var shop = false
    @State private var original = false
    let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Stationery()
            ScrollView {
                VStack(spacing: 12) {
                    HStack {
                        Label(L("照片修復室"), systemImage: "camera.fill").font(.title3.bold()).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.7)
                        Button(L("需求")) { requirements = true }.buttonStyle(Sticker(color: mint)).fixedSize()
                        Spacer()
                        Button { shop = true } label: { Label("\(game.cash.coins)", systemImage: "storefront.fill").contentTransition(.numericText()) }.accessibilityIdentifier("labshop")
                            .overlay { if game.running && game.delivered > 0 { Payout().id(game.delivered) } }
                            .zIndex(4)
                    }.zIndex(2)
                    if game.running { desk } else {
                        accountBar
                        lobby
                        if game.cash >= 60 && !game.stamp && game.regionStamp != true {
                            TipView(ShopTip())
                        } else { TipView(ExploreTip()) }
                    }
                }.padding(18).frame(maxWidth: 540).frame(maxWidth: .infinity)
            }.scrollDismissesKeyboard(.interactively)
        }
        .font(.system(.body, design: .rounded, weight: .bold)).foregroundStyle(ink)
        .buttonStyle(Sticker())
        .confettiCannon(trigger: $celebration, num: 32)
        .sheet(isPresented: $history) { History(owner: profile.owner) }
        .alert(L("存檔失敗"), isPresented: $saveFailed) {
            Button(L("重試")) { persist(reset: game.shift == 0) }
        }
        .fullScreenCover(isPresented: $showStats) {
            ShiftReport(game: game, home: { showStats = false }, replay: {
                showStats = false
                select(0)
                game.start()
            })
        }
        .sheet(isPresented: $requirements) {
            Requirements(game: game, index: index)
        }
        .sheet(isPresented: $shop) {
            ScrollView {
            VStack(spacing: 18) {
                FilmBadge()
                Text(L("工具商店   •   ${0}", game.cash.coins)).font(.title2)
                shopItem(L("破損判斷章"), L("選擇破損大類，方位仍需自行提供。"), "seal.fill", 60, game.stamp) { game.buyStamp() }
                shopItem(L("破損判斷章升級"), game.stamp ? L("加選已發現的分支，答對再省 3 秒。") : L("需先購買破損判斷章。"), "seal.fill", 100, game.canPickBranch, locked: !game.stamp) { game.upgradeStamp() }
                shopItem(L("方位判斷章"), L("點照片選方位，再描述或蓋章指定樣式。"), "scope", 60, game.regionStamp == true) { game.buyRegionStamp() }
                shopItem(L("自動確認章"), L("已解鎖的分支與方位都答對時，自動確認並排入修復。"), "checkmark.seal.fill", Game.confirmationPrice, game.confirmationStamp == true) { game.buyConfirmationStamp() }
                shopItem(L("自動上色機"), L("輸入「修好後幫我補色」，加 6 秒上色再交件。"), "paintpalette.fill", 80, game.colorKit == true) { game.buyColorKit() }
                shopItem(L("自動交件機"), L("倒數結束時，可交付及已上色的成品自動按全額交件。局中仍可手動上色。"), "shippingbox.fill", Game.deliveryPrice, game.deliveryMachine == true) { game.buyDeliveryMachine() }
                Button(L("返回工作室")) { shop = false }.buttonStyle(Sticker(color:mint))
            }.padding().frame(maxWidth: .infinity)
            }.background(Stationery()).presentationDetents([.large])
        }
        .onReceive(clock) { _ in
            if !freeze && phase == .active && !paused && !shop && !history && !requirements && game.running { game.tick() }
        }
        .sensoryFeedback(.success, trigger: game.delivered)
        .sensoryFeedback(.impact, trigger: game.inspected)
        .onChange(of: game.delivered) { old,new in if new > old { LabSound.shared.play("coins") } }
        .onChange(of: game.running) {
            if !game.running {
                reviews.reset()
                game.record = max(game.record, game.earned)
                showStats = true
            }
        }
        .onChange(of: paused) { if paused { sync?() } }
        .onChange(of: game) { old, new in
            persist(reset: game.shift == 0)
            if !saveFailed && (!new.running || new.elapsed % 15 == 0 || old.jobs != new.jobs || old.cash != new.cash) { sync?() }
        }
        .onChange(of: game.newDiscoveries?.count ?? 0) { old, new in
            if new > old && !reduceMotion { celebration += 1 }
        }
    }

    @ViewBuilder private var accountBar: some View {
        if let sync {
            Button(action: sync) {
                Label(cloudStatus, systemImage: "arrow.triangle.2.circlepath.icloud")
                    .font(.subheadline.bold()).foregroundStyle(ink)
            }.buttonStyle(.plain)
        }
        HStack {
            Menu {
                Button(L("歷史紀錄")) { history = true }
                Button(L("登出")) { reviews.reset(); logout() }
            } label: {
                Label(profile.owner == "guest" ? L("訪客") : Auth.auth().currentUser?.email ?? L("帳號"), systemImage: "person.crop.circle.fill")
                    .lineLimit(1)
            }.accessibilityIdentifier("account")
            Spacer()
            Button { history = true } label: { Label(L("歷史紀錄"), systemImage: "clock") }
                .fixedSize().accessibilityIdentifier("history")
        }.font(.subheadline.bold()).buttonStyle(.plain).foregroundStyle(ink)
    }

    func shopItem(_ title: String, _ note: String, _ symbol: String, _ price: Double,
                  _ owned: Bool, locked: Bool = false, buy: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Group {
                if symbol == "seal.fill" {
                    VStack(spacing:-2) {
                        Circle().fill(wood).frame(width:17,height:17).outline(10)
                        RoundedRectangle(cornerRadius:3).fill(paper).frame(width:30,height:10).outline(3)
                        Capsule().fill(ink).frame(width:28,height:5)
                    }.overlay(alignment:.topTrailing) {
                        if price > 60 { Image(systemName:"sparkle").font(.caption.bold()).offset(x:6,y:-4) }
                    }
                } else {
                    Image(systemName:symbol).font(.title2.bold())
                }
            }.foregroundStyle(ink).frame(width:44,height:48)
                .background(owned ? mint : (symbol == "scope" ? Color.cyan.opacity(0.55) : (price == 60 ? coral : lemon)),in:RoundedRectangle(cornerRadius:9))
                .outline(9).rotationEffect(.degrees(-6))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(note).font(.footnote).foregroundStyle(ink.opacity(0.82))
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button(owned ? L("已購買") : "$\(price.coins)", action: buy)
                .buttonStyle(Sticker(color: owned ? mint : lemon)).fixedSize()
                .accessibilityLabel(title).disabled(owned || locked || game.cash < price)
                .opacity(!owned && (locked || game.cash < price) ? 0.55 : 1)
        }.padding(12).printCard().sensoryFeedback(.success, trigger: owned)
    }

    var lobby: some View {
        Gallery(game: game, report: { showStats = true }, returnToLogin: { reviews.reset(); logout() }, reset: {
            reviews.reset()
            select(0)
            paused = false
            game = Game()
        }) { select(0); game.start() }
    }

    @ViewBuilder var desk: some View {
        HStack {
            Label("\(game.remaining)s", systemImage: "timer")
            Spacer()
            Text(L("交件 {0}/6", game.delivered))
            Spacer()
            Label("×\(game.streak)", systemImage: "flame.fill").foregroundStyle(violet)
            Button { paused.toggle() } label: { Image(systemName: paused ? "play.fill" : "pause.fill").foregroundStyle(ink) }
        }.foregroundStyle(ink).monospacedDigit().padding(7).printCard()
        ProgressView(value: Double(game.remaining), total: Double(Game.duration))
            .tint(game.urgent ? Color.red : pine)
            .scaleEffect(x:1,y:game.urgent && !reduceMotion && game.remaining % 2 == 0 ? 2.5 : 1.6)
            .animation(.easeInOut(duration:0.35),value:game.remaining)
        if paused {
            Text(L("休息中 • 點 ▶ 繼續")).foregroundStyle(ink)
            accountBar
        } else {
            VStack(spacing:5) {
                FilmEdge()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing:8) {
                        ForEach(game.visible) { job in
                            thumbnail(job, review: reviews[job.id])
                        }
                        ForEach(game.jobs.filter { $0.arrivesAt > game.elapsed }) { job in
                            VStack(spacing:5) {
                                Image(systemName:"clock")
                                Text("\(job.arrivesAt - game.elapsed)s").monospacedDigit()
                            }.font(.caption).foregroundStyle(paper.opacity(0.84))
                                .frame(width:69,height:68)
                                .overlay(RoundedRectangle(cornerRadius:4).stroke(paper.opacity(0.4),style:StrokeStyle(dash:[4,3])))
                        }
                    }
                }
                FilmEdge()
            }.padding(5).background(ink,in:RoundedRectangle(cornerRadius:9))
            card(game.jobs[index])
            if game.visible.contains(where: { reviews[$0.id].proposal != nil }) {
                TipView(ResultTip())
            } else if game.visible.contains(where: { $0.stage == .ready || $0.stage == .polished }) {
                TipView(DeliveryTip())
            } else if game.jobs.allSatisfy({ $0.mark == nil }) { TipView(InputTip()) }
        }
    }

    func thumbnail(_ job: Job, review: PhotoReview) -> some View {
        let ready = review.proposal != nil
        let selected = index == job.id
        let finished = job.stage == .ready || job.stage == .polished
        let color = ready ? Color(red: 0.08, green: 0.32, blue: 0.83) : (selected ? lemon : (finished ? mint : (review.busy ? Color(red:0.8,green:0.72,blue:1.0) : paper)))
        let title: String = {
            if ready { return L("待確認") }
            if review.busy { return L("判讀中") }
            if !review.message.isEmpty { return L("需修改") }
            if job.mark != nil && job.stage == .waiting { return L("已標記") }
            return job.stage.label
        }()
        return Button { select(job.id) } label: {
            VStack {
                Image("photo\(job.id)").resizable().scaledToFill()
                    .frame(width: 60, height: 42).clipped().allowsHitTesting(false)
                Text(title).font(.caption.bold()).foregroundStyle(ready ? .white : ink)
            }.padding(5).background(color, in: RoundedRectangle(cornerRadius: 4))
                .overlay(alignment:.topTrailing) {
                    if finished || job.stage == .delivered || job.stage == .deliveredPolished {
                        Image(systemName:"checkmark.circle.fill").foregroundStyle(pine,paper)
                    } else if review.busy { ProgressView().tint(.white) }
                    else if job.stage == .repairing { Image(systemName:"timer").foregroundStyle(lemon).background(ink,in:Circle()) }
                }
                .overlay {
                    if ready && selected { RoundedRectangle(cornerRadius: 10).strokeBorder(lemon, lineWidth: 3) }
                }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("thumbnail-\(job.id)")
    }

    func card(_ job: Job) -> some View {
        let review = reviews[job.id]
        let area = review.area
        return VStack(spacing: 12) {
            HStack {
                Text("35 MM   /   NO. 0\(index+1)").foregroundStyle(violet)
                Spacer()
                Text(job.stage.label)
                if let end = job.endsAt { Text("\(end-game.elapsed)s") }
            }
            PhotoView(job: original ? damaged(job) : job, heatmap: game.heatmap)
                // A portrait image can extend above its clipped frame into the thumbnail row.
                .allowsHitTesting(false)
                .overlay {
                    GeometryReader { geo in
                        if let area, job.stage == .waiting && job.mark == nil {
                            Image(systemName: "scope").font(.largeTitle).foregroundStyle(lemon).position(area.anchor(in: geo.size))
                        }
                        Color.clear.contentShape(Rectangle()).onTapGesture { p in
                            guard game.regionStamp == true, job.stage == .waiting && job.mark == nil else { return }
                            let right = p.x > geo.size.width/2
                            review.area = p.y < geo.size.height/2 ? (right ? .topRight : .topLeft) : (right ? .bottomRight : .bottomLeft)
                            game.inspect(index)
                        }
                    }
                    .allowsHitTesting(game.regionStamp == true && !review.busy && review.subtype != .faded && job.stage == .waiting && job.mark == nil)
                }
                .overlay { if job.stage == .repairing || job.stage == .finishing { Scanner() } }
            if !feedback.isEmpty { Text(feedback).foregroundStyle(violet).font(.subheadline) }
            if game.newDiscoveries?.contains(job.variant) == true && job.mark != nil {
                Label(L("圖鑑解鎖 · {0}", L(job.variant.rawValue)), systemImage: "lock.open.fill")
                    .padding(8).background(lemon, in: Capsule())
            }
            if job.mark != nil {
                Text(L("{0} · 修復 {1} 秒", game.title(for: job.variant), job.repairSeconds) + (job.branchBonus > 0 ? L("（分支省 3 秒）") : ""))
                    .font(.subheadline).foregroundStyle(violet)
            }
            switch job.stage {
            case .waiting where job.mark == nil:
                if game.regionStamp == true && review.subtype != .faded {
                    if let area {
                        Button(L("方位判斷章 · {0}  ×", L(area.words[0]))) { review.area = nil }
                            .buttonStyle(.plain).foregroundStyle(violet).disabled(review.busy)
                    } else { Text(L("點照片蓋方位判斷章，或直接輸入方位")).font(.subheadline) }
                }
                if game.stamp {
                    HStack {
                        ForEach(Damage.allCases, id: \.self) { d in
                            if game.canPickBranch {
                                Menu {
                                    Button(L("只標記大類")) { review.choose(d) }
                                    ForEach(d.branches.filter(game.known.contains), id: \.self) { branch in
                                        Button(L(branch.rawValue)) { review.choose(d, branch) }
                                    }
                                } label: {
                                    Text(d.label).frame(maxWidth: .infinity)
                                }
                            } else {
                                Button { review.choose(d) } label: {
                                    Text(d.label).frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }.buttonStyle(Sticker(color: mint)).disabled(review.busy)
                    if let style = review.style {
                        Button(L("破損判斷章 · {0}  ×", L(review.subtype?.rawValue ?? style.words[0]))) { review.choose(nil) }
                            .buttonStyle(.plain).foregroundStyle(violet).disabled(review.busy)
                    }
                }
                RepairAssistant(review: review, known: game.known, colorKit: game.colorKit == true, onProposal: { proposal in
                    guard reviews[job.id] === review, game.canAutoConfirm(job.id, mark: proposal) else { return }
                    submit(job, proposal, typed: review.hasText, aiBranch: review.aiBranch, automatic: true)
                }) { proposal in
                    submit(job, proposal, typed: review.hasText, aiBranch: review.aiBranch)
                }.id(job.id)
            case .ready, .polished:
                Button(original ? L("看修復成果") : L("查看原照")) { original.toggle() }.buttonStyle(.plain).foregroundStyle(violet)
                HStack {
                    if job.stage == .ready {
                        Button(L("上色 +$15")) { original = false; game.requestFinish(index) }.buttonStyle(Sticker(color: mint))
                    }
                    Button(job.stage == .ready ? L("交件 $30") : L("交件 $45")) {
                        if game.deliver(index) { original = false; feedback = L("交件成功！") }
                    }
                }
            case .delivered, .deliveredPolished: Label(job.autoDelivered == true ? L("自動交付 +${0}", job.fee.coins) : L("已收入相冊"), systemImage: "checkmark.seal.fill")
            default: Text(L("工作站處理中，可切換其他照片")).font(.subheadline)
            }
        }.padding(13).printCard()
    }

    func damaged(_ job: Job) -> Job {
        var copy = job
        copy.stage = .waiting
        return copy
    }

    func select(_ id: Int) {
        index = id; feedback = ""; original = false
    }

    func submit(_ job: Job, _ mark: Mark, typed: Bool, aiBranch: Branch?, automatic: Bool = false) {
        if game.annotate(job.id, with: mark, typed: typed, aiBranch: aiBranch,
                         description: reviews[job.id].interpretedPhrase) {
            LabSound.shared.play("stamp")
            reviews.clear(job.id)
            guard index == job.id else { return }
            if automatic {
                feedback = L("已自動確認 · 連擊 +{0}", game.streak * 5)
                return
            }
            feedback = game.streak > 0 ? L("精準修復！ +${0}", game.streak*5) : L("已標記，連擊歸零")
        }
    }
}
