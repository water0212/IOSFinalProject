import SwiftUI
import SwiftData
import FirebaseCore
import FirebaseAuth
import FirebaseAppCheck

struct CloudSnapshot: Codable {
    struct Entry: Codable {
        let date: Date
        let data: Data
    }
    let version: Int
    let game: Game
    let recent: [Entry]

    @MainActor static func capture(_ save: PlayerSave, _ context: ModelContext) throws -> Data {
        let uid = save.owner
        var query = FetchDescriptor<ShiftLog>(predicate: #Predicate { $0.owner == uid },
                                              sortBy: [SortDescriptor(\ShiftLog.finished, order: .reverse)])
        query.fetchLimit = 30
        let logs = try context.fetch(query).map { Entry(date: $0.finished, data: $0.snapshot) }
        let game = try JSONDecoder().decode(Game.self, from: save.data)
        let snapshot = CloudSnapshot(version: 1, game: game, recent: logs)
        let data = try JSONEncoder().encode(snapshot)
        let bytes = try (data as NSData).compressed(using: .lzfse) as Data
        guard bytes.count <= 900000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return bytes
    }

    static func unpack(_ bytes: Data) throws -> Self {
        let raw = try (bytes as NSData).decompressed(using: .lzfse) as Data
        let value = try JSONDecoder().decode(Self.self, from: raw)
        guard value.version == 1, !value.game.running || value.game.visible.count > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return value
    }

    @MainActor func restore(_ save: PlayerSave, _ context: ModelContext, revision: String) throws {
        let uid = save.owner
        let rows = try context.fetch(FetchDescriptor<ShiftLog>(predicate: #Predicate { $0.owner == uid }))
        let decoded = try recent.map { try JSONDecoder().decode(Game.self, from: $0.data) }
        let kept = Set(decoded.map { "\(uid)/\($0.shift)" })
        let existing = Dictionary(uniqueKeysWithValues: rows.map { ($0.key, $0) })
        for row in rows where !kept.contains(row.key) {
            if recent.count < 30 || row.finished >= (recent.last?.date ?? .distantPast) { context.delete(row) }
        }
        for (item, past) in zip(recent, decoded) {
            let key = "\(uid)/\(past.shift)"
            let row = existing[key] ?? ShiftLog(uid, past, item.data)
            if existing[key] == nil { context.insert(row) }
            row.finished = item.date
            row.snapshot = item.data
        }
        save.data = try JSONEncoder().encode(game)
        save.revision = revision
        save.pending = false
        try context.save()
    }
}

// Firestore updateTime is an opaque compare-and-swap token. Never write unconditionally.
@MainActor enum CloudAPI {
    struct Document: Decodable {
        struct Value: Decodable { let bytesValue: Data }
        let fields: [String: Value]
        let updateTime: String
    }
    enum Failure: Error { case stale, denied, unavailable }
    static func request(_ uid: String, body: Data? = nil, base: String? = nil) async throws -> Document? {
        guard let project = FirebaseApp.app()?.options.projectID,
              let user = Auth.auth().currentUser, user.uid == uid,
              var url = URLComponents(string: "https://firestore.googleapis.com/v1/projects/\(project)/databases/(default)/documents/repairSaves/\(uid)") else { throw Failure.denied }
        if body != nil {
            url.queryItems = [URLQueryItem(name: base == nil ? "currentDocument.exists" : "currentDocument.updateTime", value: base ?? "false")]
        }
        guard let endpoint = url.url else { throw Failure.unavailable }
        var r = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        r.setValue("Bearer " + (try await user.getIDToken()), forHTTPHeaderField: "Authorization")
        if let check = try? await AppCheck.appCheck().token(forcingRefresh: false) {
            r.setValue(check.token, forHTTPHeaderField: "X-Firebase-AppCheck")
        }
        if let body {
            r.httpMethod = "PATCH"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: ["fields":["payload":["bytesValue":body.base64EncodedString()]]])
        }
        try Task.checkCancellation()
        guard Auth.auth().currentUser?.uid == uid else { throw Failure.denied }
        let (data, response) = try await URLSession.shared.data(for: r)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return try JSONDecoder().decode(Document.self, from: data)
        case 404 where body == nil: return nil
        case 409, 412: throw Failure.stale
        case 400 where String(decoding: data, as: UTF8.self).contains("FAILED_PRECONDITION"): throw Failure.stale
        case 401, 403: throw Failure.denied
        default: throw Failure.unavailable
        }
    }
}

@MainActor struct CloudSession: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    let profile: PlayerSave
    let logout: () -> Void
    @State private var initial: Game
    @State private var generation = UUID()
    @State private var fetching = true
    @State private var busy = false
    @State private var retry = false
    @State private var retriedStale = false
    @State private var state = ""
    @State private var conflict = false
    @State private var remote: CloudSnapshot?
    @State private var remoteID: String?
    @State private var leaving = false
    @State private var warnExit = false

    init(profile: PlayerSave, initial: Game, logout: @escaping () -> Void) {
        self.profile = profile
        self.logout = logout
        _initial = State(initialValue: initial)
    }

    var body: some View {
        Group {
            if fetching { ProgressView(L("正在讀取雲端進度")) }
            else {
                Studio(profile: profile, initial: initial, logout: {
                    leaving = true
                    sync()
                }, freeze: conflict || leaving, cloudStatus: busy ? L("同步中") : state, sync: { sync() }).id(generation)
            }
        }
        .task { await transfer() }
        .onChange(of: phase) { _, next in
            if next == .active || profile.pending == true { sync() }
        }
        .alert(L("兩台裝置的進度不同"), isPresented: $conflict) {
            Button(L("使用雲端進度"), role: .destructive) {
                do { try applyRemote() } catch { context.rollback(); state = L("同步失敗，點此重試") }
            }
            Button(L("以本機覆蓋雲端"), role: .destructive) {
                sync(overwrite: true)
            }
            Button(L("稍後處理"), role: .cancel) {}
        } message: {
            Text(L("雲端第 {0} 班，金額 {1}。本機第 {2} 班，金額 {3}。選擇後將取代另一份進度。", remote?.game.shift ?? 0, remote?.game.cash.coins ?? "0", local?.shift ?? 0, local?.cash.coins ?? "0"))
        }
        .alert(L("進度尚未同步"), isPresented: $warnExit) {
            Button(L("僅保存在本機並登出"), role: .destructive, action: logout)
            Button(L("取消"), role: .cancel) {}
        }
    }

    private var local: Game? { try? JSONDecoder().decode(Game.self, from: profile.data) }

    private func sync(overwrite: Bool = false) {
        if busy { retry = true; return }
        Task { await transfer(overwrite: overwrite) }
    }

    private func applyRemote() throws {
        guard let remote, let remoteID else { return }
        try remote.restore(profile, context, revision: remoteID)
        initial = remote.game
        generation = UUID()
        state = L("已同步")
    }

    private func transfer(overwrite: Bool = false) async {
        guard !busy, !conflict else { return }
        busy = true
        defer {
            fetching = false
            busy = false
            if retry && !conflict { retry = false; sync() }
            else if leaving {
                leaving = false
                if !conflict {
                    if profile.pending == true { warnExit = true } else { logout() }
                }
            }
            
        }
        do {
            var base = overwrite ? remoteID : profile.revision
            if !overwrite {
                let doc = try await CloudAPI.request(profile.owner)
                try Task.checkCancellation()
                if let doc, doc.updateTime != base {
                    retriedStale = false
                    guard let payload = doc.fields["payload"]?.bytesValue else { throw CloudAPI.Failure.unavailable }
                    remote = try CloudSnapshot.unpack(payload)
                    remoteID = doc.updateTime
                    if profile.pending == true || (base == nil && local != Game()) {
                        if local != remote?.game {
                            state = L("進度衝突，點此選擇")
                            conflict = true
                            retry = false
                            return
                        }
                    }
                    try applyRemote()
                    return
                }
                base = doc?.updateTime
                if doc != nil && profile.pending != true { state = L("已同步"); return }
            }
            let sent = profile.data
            let bytes = try CloudSnapshot.capture(profile, context)
            guard let written = try await CloudAPI.request(profile.owner, body: bytes, base: base) else { throw CloudAPI.Failure.unavailable }
            retriedStale = false
            profile.revision = written.updateTime
            profile.pending = sent != profile.data
            try context.save()
            state = profile.pending == true ? L("等待同步") : L("已同步")
        } catch CloudAPI.Failure.stale {
            if !retriedStale { retriedStale = true; retry = true }
            state = L("同步失敗，點此重試")
        } catch {
            context.rollback()
            state = error as? CloudAPI.Failure == .denied ? L("請檢查 Firebase 權限") : L("同步失敗，點此重試")
        }
    }
}
