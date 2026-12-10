import Charts
import ConfettiSwiftUI
import SwiftData
import SwiftUI
import TipKit

@Model
final class SavedShift {
    @Attribute(.unique) var account: String
    var data: Data

    init(account: String, data: Data) {
        self.account = account
        self.data = data
    }
}

@main
@MainActor
struct PhotoRepairApp: App {
    @StateObject private var session = Session()

    init() {
        try? Tips.configure()
    }

    var body: some Scene {
        WindowGroup {
            if session.online && session.userID == nil {
                LoginView(session: session)
            } else {
                Workshop(account: session.userID ?? "guest", session: session)
                    .id(session.userID ?? "guest")
            }
        }
        .modelContainer(for: SavedShift.self)
    }
}

struct LoginView: View {
    let session: Session
    @State private var email = ""
    @State private var password = ""
    @State private var error = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("電子郵件", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                SecureField("密碼", text: $password)
                Button("登入") { authenticate(register: false) }
                Button("註冊") { authenticate(register: true) }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            .disabled(busy)
            .navigationTitle("檔案修復室")
        }
    }

    private func authenticate(register: Bool) {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await session.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                                         password: password, register: register)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct InspectTip: Tip {
    var title: Text { Text("先檢查排隊的照片") }
    var message: Text? { Text("點開照片，標記破損種類與位置，能縮短修復工時。") }
    var image: Image? { Image(systemName: "photo") }
}

struct StampTip: Tip {
    var title: Text { Text("用印章快速標記") }
    var message: Text? { Text("選擇破損種類與位置，按下蓋章就能送出。") }
}

struct Workshop: View {
    let account: String
    let session: Session
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @State private var game = Game()
    @State private var record: SavedShift?
    @State private var loaded = false
    @State private var saveFailed = false
    @State private var selected: Int?
    @State private var input = ""
    @State private var feedback: LocalizedStringKey?
    @State private var reviewing = false
    @State private var stampDamage: Damage = .wear
    @State private var stampRegion: Region = .topRight
    @State private var confetti = 0
    private let inspectTip = InspectTip()
    private let stampTip = StampTip()
    private let ink = Color(red: 0.16, green: 0.22, blue: 0.19)
    private let paper = Color(red: 0.96, green: 0.94, blue: 0.89)

    private var current: Job? { game.visible.first { $0.id == selected } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if game.running {
                        workbench
                    } else if game.shift > 0 {
                        summary
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("檢查、修復、交件").font(.title2.bold())
                            Text("照片會陸續進件。查看排隊中的照片，告訴助手哪裡破損，修完後交件收費。")
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    }
                    upgrades
                    if !game.running {
                        Button(game.shift > 0 ? "開始下一班" : "開始營業") {
                            game.start()
                            choose(game.visible.first?.id)
                            persist()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!loaded)
                    }
                    if saveFailed { Text("存檔失敗，請確認裝置儲存空間。").foregroundStyle(.red) }
                }
                .padding(20)
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
            }
            .background(paper.ignoresSafeArea())
            .foregroundStyle(ink)
            .tint(ink)
            .preferredColorScheme(.light)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if session.online {
                    Button("登出") { try? session.signOut() }
                }
            }
        }
        .task { restore() }
        .task(id: phase) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard game.running else { continue }
                game.tick()
                persist()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("檔案修復室").font(.system(.largeTitle, design: .serif).bold())
            HStack {
                Label("$\(game.cash)", systemImage: "banknote")
                Spacer()
                if game.running {
                    Label("\(Game.duration - game.elapsed) 秒", systemImage: "clock")
                        .monospacedDigit()
                }
            }
            .font(.headline)
            if !session.online { Text("離線試玩・本機文字規則").font(.caption).foregroundStyle(.secondary) }
        }
        .confettiCannon(trigger: $confetti)
    }

    private var workbench: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let worker = game.worker, let end = worker.endsAt {
                Label("工作站 · #\(worker.id + 1) · \(end - game.elapsed) 秒", systemImage: "gearshape")
                    .font(.subheadline.monospacedDigit())
            } else {
                Label("工作站待命", systemImage: "gearshape")
                    .font(.subheadline)
            }
            TipView(inspectTip)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(game.visible) { job in
                        Button {
                            choose(job.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("#\(job.id + 1)").font(.headline)
                                Text(job.stage.label).font(.caption)
                                if game.heatmap && job.stage == .waiting {
                                    Text(job.region.label).font(.caption2)
                                }
                            }
                            .padding(10)
                            .frame(minWidth: 66, alignment: .leading)
                            .background(selected == job.id ? Color.green.opacity(0.23) : .white,
                                        in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected == job.id ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            if let job = current { detail(job) }
        }
    }

    private func detail(_ job: Job) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if job.inspected || job.stage != .waiting {
                PhotoView(job: job, heatmap: game.heatmap)
            } else {
                Button("打開照片 #\(job.id + 1)") {
                    game.inspect(job.id)
                    inspectTip.invalidate(reason: .actionPerformed)
                    persist()
                }
                .buttonStyle(.borderedProminent)
            }
            if job.stage == .waiting && (job.inspected || game.heatmap) {
                if let mark = job.mark {
                    HStack {
                        Text("已標記")
                        Text(mark.damage.label).bold()
                        if let region = mark.region { Text(region.label) }
                    }
                    .font(.subheadline)
                }
                TextField("例如：右上角有磨損", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.send)
                    .onSubmit { submit(job) }
                Button(reviewing ? "解析中…" : "送出標記") { submit(job) }
                    .buttonStyle(.borderedProminent)
                    .disabled(reviewing || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if game.stamp {
                    TipView(stampTip)
                    HStack {
                        Picker("破損", selection: $stampDamage) {
                            ForEach(Damage.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        Picker("位置", selection: $stampRegion) {
                            ForEach(Region.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        Button("蓋章") {
                            _ = game.annotate(job.id, with: Mark(damage: stampDamage, region: stampRegion), typed: false)
                            stampTip.invalidate(reason: .actionPerformed)
                            persist()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            if let feedback { Text(feedback).font(.footnote) }
            if job.stage == .ready || job.stage == .polished {
                HStack {
                    Button(job.stage == .polished ? "交付 · $45" : "交付 · $30") {
                        if game.deliver(job.id) { persist() }
                    }
                    .buttonStyle(.borderedProminent)
                    if job.stage == .ready {
                        Button("黑白加工 · 6 秒") {
                            game.requestFinish(job.id)
                            persist()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }

    private var upgrades: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("工作室升級").font(.headline)
            Button(game.stamp ? "已解鎖：快速印章" : "購買快速印章 · $60") {
                game.buyStamp()
                confetti += 1
                persist()
            }
            .disabled(game.stamp || game.cash < Game.stampPrice)
            Button(game.heatmap ? "已解鎖：破損熱點" : "購買破損熱點 · $95") {
                game.buyHeatmap()
                confetti += 1
                persist()
            }
            .disabled(game.heatmap || game.cash < Game.heatmapPrice)
        }
        .buttonStyle(.bordered)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("班次結算").font(.title2.bold())
            Text("營收 $\(game.earned) · 節省 \(game.savedSeconds) 秒")
            Chart {
                BarMark(x: .value(String(localized: "項目"), String(localized: "檢查")), y: .value(String(localized: "次數"), game.inspected))
                BarMark(x: .value(String(localized: "項目"), String(localized: "打字")), y: .value(String(localized: "次數"), game.typed))
                BarMark(x: .value(String(localized: "項目"), String(localized: "交付")), y: .value(String(localized: "次數"), game.delivered))
            }
            .foregroundStyle(ink)
            .frame(height: 136)
        }
        .padding()
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }

    private func choose(_ id: Int?) {
        selected = id
        input = ""
        feedback = nil
    }

    private func submit(_ job: Job) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !reviewing else { return }
        let shift = game.shift
        reviewing = true
        Task {
            defer { reviewing = false }
            do {
                let mark = try await MarkInterpreter(online: session.online).parse(text)
                guard game.shift == shift else { return }
                let accepted = game.annotate(job.id, with: mark, typed: true)
                if selected == job.id {
                    feedback = accepted ? "已記下標記。" : "這張照片已開始修復。"
                    if accepted && input == text { input = "" }
                }
                if accepted { persist() }
            } catch is ServiceError {
                if selected == job.id && game.shift == shift {
                    feedback = "請描述一種破損與位置，例如「左下角有缺失」。"
                }
            } catch {
                if selected == job.id && game.shift == shift { feedback = "暫時無法解析，請再試一次。" }
            }
        }
    }

    private func restore() {
        guard !loaded else { return }
        do {
            let key = account
            let request = FetchDescriptor<SavedShift>(predicate: #Predicate { $0.account == key })
            record = try context.fetch(request).first
            if let record { game = try JSONDecoder().decode(Game.self, from: record.data) }
            loaded = true
            choose(game.visible.first?.id)
        } catch {
            saveFailed = true
        }
    }

    private func persist() {
        guard loaded else { return }
        do {
            let data = try JSONEncoder().encode(game)
            if let record {
                record.data = data
            } else {
                let newRecord = SavedShift(account: account, data: data)
                context.insert(newRecord)
                record = newRecord
            }
            try context.save()
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }
}
