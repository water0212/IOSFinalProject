import SwiftUI
import SwiftData
import FirebaseCore
import FirebaseAuth

@Model
final class PlayerSave {
    @Attribute(.unique) var owner: String
    var data: Data
    var revision: String?
    var pending: Bool?
    init(owner: String, data: Data) { self.owner = owner; self.data = data }
}

@Model
final class ShiftLog {
    @Attribute(.unique) var key: String
    var owner: String
    var finished: Date
    var snapshot: Data
    init(_ owner: String, _ game: Game, _ data: Data) {
        self.owner = owner
        key = "\(owner)/\(game.shift)"
        finished = .now
        snapshot = data
    }
}

@MainActor
enum Archive {
    static func open(_ owner: String, in context: ModelContext) throws -> (PlayerSave, Game) {
        var request = FetchDescriptor<PlayerSave>(predicate: #Predicate { $0.owner == owner })
        request.fetchLimit = 1
        if let save = try context.fetch(request).first {
            return (save, try JSONDecoder().decode(Game.self, from: save.data))
        }
        let old = owner == "guest" ? UserDefaults.standard.data(forKey: "studio") : nil
        let data = try old ?? JSONEncoder().encode(Game())
        let game = try JSONDecoder().decode(Game.self, from: data)
        let save = PlayerSave(owner: owner, data: data)
        context.insert(save)
        if !game.running && game.shift > 0 { context.insert(ShiftLog(owner, game, data)) }
        try context.save()
        if old != nil { UserDefaults.standard.removeObject(forKey: "studio") }
        return (save, game)
    }

    static func persist(_ game: Game, save: PlayerSave, in context: ModelContext, reset: Bool = false) throws {
        let owner = save.owner
        let data = try JSONEncoder().encode(game)
        save.data = data
        if owner != "guest" { save.pending = true }
        if reset {
            let request = FetchDescriptor<ShiftLog>(predicate: #Predicate { $0.owner == owner })
            for log in try context.fetch(request) { context.delete(log) }
        } else if !game.running && game.shift > 0 {
            let key = "\(owner)/\(game.shift)"
            let request = FetchDescriptor<ShiftLog>(predicate: #Predicate { $0.key == key })
            if try context.fetch(request).isEmpty { context.insert(ShiftLog(owner, game, data)) }
        }
        try context.save()
    }
}

struct AccountGate: View {
    @Environment(\.modelContext) private var context
    @State private var profile: PlayerSave?
    @State private var initial = Game()
    @State private var email = ""
    @State private var password = ""
    @State private var signup = false
    @State private var busy = false
    @State private var error = ""
    @State private var exited = false
    @State private var restored = false

    var body: some View {
        Group {
            if let profile {
                if profile.owner == "guest" {
                    Studio(profile: profile, initial: initial, logout: logout)
                } else {
                    CloudSession(profile: profile, initial: initial, logout: logout).id(profile.owner)
                }
            } else if exited {
                ZStack {
                    Stationery()
                    VStack(spacing:20) {
                        CameraBuddy()
                        Text(L("工作室已打烊")).font(.title.bold())
                        Text(L("從螢幕底部向上滑，或按主畫面按鈕，即可離開。"))
                            .multilineTextAlignment(.center)
                        Button(L("返回登入頁面")) { exited = false }.buttonStyle(Sticker(color:mint))
                    }.foregroundStyle(ink).padding(24).printCard(16).padding(22)
                }
            } else {
                login
            }
        }
        .onAppear {
            guard !restored else { return }
            restored = true
            if FirebaseApp.app() != nil, let user = Auth.auth().currentUser { load(user.uid) }
        }
        .alert(L("無法完成操作"), isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) {
            Button(L("完成")) { error = "" }
        } message: { Text(error) }
    }

    var login: some View {
        ZStack {
            Stationery()
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing:8) {
                        CameraBuddy()
                        Text(L("照片修復室")).font(.system(size:36,weight:.black,design:.rounded)).tracking(2)
                        FilmBadge()
                    }
                    HStack(spacing: -22) {
                        ForEach(0..<3) { i in
                            Image("photo\(i)").resizable().scaledToFill().frame(width: 94,height: 102).clipped()
                                .padding(6).padding(.bottom,12).printCard(3).overlay(alignment:.top) { Tape(tint:[mint,lemon,coral][i]) }
                                .rotationEffect(.degrees(Double(i-1)*10)).zIndex(i==1 ? 1 : 0)
                        }
                    }.allowsHitTesting(false).padding(.vertical, 12)
                    VStack(spacing: 15) {
                        Picker(L("帳號"), selection: $signup) {
                            Text(L("登入")).tag(false)
                            Text(L("註冊")).tag(true)
                        }.pickerStyle(.segmented)
                        TextField(L("電子郵件"), text: $email).keyboardType(.emailAddress).textContentType(.username)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("email")
                        SecureField(L("密碼"), text: $password).textContentType(signup ? .newPassword : .password)
                        if signup { Text(L("密碼至少 6 個字元")).font(.caption) }
                        Button { authenticate() } label: {
                            Group {
                                if busy { ProgressView() }
                                else if signup { Text(L("建立帳號")) }
                                else { Text(L("登入工作室")) }
                            }.frame(maxWidth: .infinity)
                        }.buttonStyle(Sticker())
                        Button { load("guest") } label: {
                            Label(L("以訪客身分遊玩"), systemImage: "person.fill").frame(maxWidth: .infinity)
                        }.buttonStyle(Sticker(color: mint)).accessibilityIdentifier("guest")
                        Text(L("登入可同步進度，訪客僅存於本機。")).font(.caption).foregroundStyle(.secondary)
                    }.textFieldStyle(.roundedBorder).padding(20).printCard(18)
                    LanguageMenu().frame(minHeight:44)
                    Button {
                        email = ""
                        password = ""
                        signup = false
                        exited = true
                        if let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) {
                            UIApplication.shared.requestSceneSessionDestruction(scene.session, options:nil) { _ in
                                // The end screen stays available on single-window devices.
                            }
                        }
                    } label: {
                        Label(L("退出遊戲"),systemImage:"power").font(.subheadline.bold())
                            .foregroundStyle(violet).frame(minHeight:44)
                    }.buttonStyle(.plain).accessibilityIdentifier("exitGame")
                }.padding(22).padding(.top, 26).frame(maxWidth: 470).frame(maxWidth: .infinity)
            }.scrollDismissesKeyboard(.interactively)
        }.foregroundStyle(ink).font(.system(.body, design: .rounded, weight: .bold))
        .disabled(busy)
    }

    private func load(_ owner: String) {
        do {
            let (save, game) = try Archive.open(owner, in: context)
            initial = game
            password = ""
            profile = save
        } catch {
            context.rollback()
            self.error = L("無法讀取存檔，請重新啟動。")
        }
    }

    private func logout() {
        do {
            if FirebaseApp.app() != nil { try Auth.auth().signOut() }
            profile = nil
            email = ""; password = ""; signup = false
        } catch { self.error = error.localizedDescription }
    }

    private func authenticate() {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard address.contains("@"), !password.isEmpty, !signup || password.count >= 6 else {
            error = L("請檢查電子郵件與密碼。"); return
        }
        guard FirebaseApp.app() != nil else { error = L("請先設定 Firebase。"); return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let result: AuthDataResult
                if signup { result = try await Auth.auth().createUser(withEmail: address, password: password) }
                else { result = try await Auth.auth().signIn(withEmail: address, password: password) }
                load(result.user.uid)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct History: View {
    @Environment(\.dismiss) var dismiss
    @Query private var logs: [ShiftLog]
    @State private var selected: ShiftLog?
    init(owner: String) {
        _logs = Query(filter: #Predicate<ShiftLog> { $0.owner == owner }, sort: \.finished, order: .reverse)
    }
    var body: some View {
        NavigationStack {
            List(logs) { log in
                if let game = try? JSONDecoder().decode(Game.self, from: log.snapshot) {
                    Button { selected = log } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(L("第 {0} 班", game.shift)).font(.headline)
                                Text(log.finished.formatted(date: .abbreviated, time: .shortened)).font(.caption)
                            }
                            Spacer()
                            Text("\(game.delivered)/6   $\(game.earned.coins)")
                        }
                    }
                }
            }.overlay { if logs.isEmpty { ContentUnavailableView(L("尚無歷史紀錄"), systemImage: "clock") } }
            .scrollContentBackground(.hidden).background(Stationery(ruled:true)).navigationTitle(L("歷史紀錄"))
            .toolbar { Button(L("完成")) { dismiss() } }
            .fullScreenCover(item: $selected) { log in
                if let game = try? JSONDecoder().decode(Game.self, from: log.snapshot) {
                    ShiftReport(game: game, home: { selected = nil }, replay: nil)
                }
            }
        }.buttonStyle(.automatic)
    }
}

struct LanguageMenu: View {
    var compact = false
    var body: some View {
        let language = StudioLanguage.shared
        Menu {
            ForEach(LanguageChoice.allCases, id: \.self) { option in
                Button {
                    language.choice = option
                } label: {
                    if language.choice == option {
                        Label(option.title, systemImage:"checkmark")
                    } else {
                        Text(verbatim: option.title)
                    }
                }
            }
        } label: {
            Label(compact ? L("語言") : L("語言") + " · " + language.choice.title, systemImage:"globe")
                .font(.subheadline.bold()).foregroundStyle(ink)
        }.accessibilityIdentifier("studioLanguage")
    }
}
