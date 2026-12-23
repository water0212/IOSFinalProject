import Foundation

enum Damage: String, Codable, CaseIterable {
    case missing, wear, noise, fade

    var words: [String] {
        switch self {
        case .missing: return ["缺失", "缺角", "破洞", "撕裂", "missing", "torn"]
        case .wear: return ["磨損", "刮痕", "擦傷", "wear", "scratch"]
        case .fade: return ["褪色", "退色"]
        case .noise: return ["噪聲", "雜訊", "噪點", "noise", "grain"]
        }
    }
}

enum Region: String, Codable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight

    var words: [String] {
        switch self {
        case .topLeft: return ["左上", "top left", "upper left"]
        case .topRight: return ["右上", "top right", "upper right"]
        case .bottomLeft: return ["左下", "bottom left", "lower left"]
        case .bottomRight: return ["右下", "bottom right", "lower right"]
        }
    }
}

struct Mark: Codable, Equatable {
    let damage: Damage
    let region: Region?
    var branch: Branch? = nil
    var autoColor: Bool? = nil
}

enum Stage: String, Codable {
    case waiting, repairing, ready, queuedFinish, finishing, polished, delivered, deliveredPolished
}

struct Job: Identifiable, Codable, Equatable {
    let id: Int
    let damage: Damage
    let region: Region
    let arrivesAt: Int
    var branch: Branch? = nil
    var stage: Stage = .waiting
    var mark: Mark?
    var endsAt: Int?
    var inspected = false
    var autoDelivered: Bool? = nil
    var halfPrice: Bool?
    var baseFee: Double {
        guard stage == .delivered || stage == .deliveredPolished else { return 0 }
        return halfPrice == true ? 15 : 30
    }
    var colorFee: Double {
        guard stage == .deliveredPolished else { return 0 }
        return halfPrice == true ? 7.5 : 15
    }
    var fee: Double { baseFee + colorFee }
}

struct Game: Codable, Equatable {
    static let duration = 90
    static let branchPrice = 100
    static let stampPrice = 60
    static let deliveryPrice = 120.0

    var cash = 0.0
    var stamp = false
    var regionStamp: Bool?
    mutating func buyRegionStamp() {
        guard regionStamp != true, cash >= Double(Self.stampPrice) else { return }
        cash -= Double(Self.stampPrice)
        regionStamp = true
    }
    var branchUpgrade: Bool?
    var canPickBranch: Bool { stamp && branchUpgrade == true }

    mutating func upgradeStamp() {
        guard stamp, !canPickBranch, cash >= Double(Self.branchPrice) else { return }
        cash -= Double(Self.branchPrice)
        branchUpgrade = true
    }
    static let confirmationPrice = 120.0
    var confirmationStamp: Bool?

    mutating func buyConfirmationStamp() {
        guard confirmationStamp != true, cash >= Self.confirmationPrice else { return }
        cash -= Self.confirmationPrice
        confirmationStamp = true
    }

    func canAutoConfirm(_ id: Int, mark: Mark) -> Bool {
        guard confirmationStamp == true, running,
              let job = visible.first(where: { $0.id == id }),
              job.mark == nil, job.stage == .waiting,
              known.contains(job.variant), mark.damage == job.damage,
              mark.branch == job.variant else { return false }
        return job.variant == .faded ? mark.region == nil : mark.region == job.region
    }

    var heatmap = false // Honor existing purchases from older saves.
    var deliveryMachine: Bool?
    var colorKit: Bool? = nil

    mutating func buyColorKit() {
        guard colorKit != true, cash >= 80 else { return }
        cash -= 80
        colorKit = true
    }
    var elapsed = 0
    var running = false
    var shift = 0
    var jobs: [Job] = []
    var inspected = 0
    var typed = 0
    var savedSeconds = 0
    var earned = 0.0
    var streak = 0, best = 0
    var record = 0.0

    // Optional fields preserve saves created before the discovery system.
    var unlockDescriptions: [String: String]?
    var missedDescriptions: [String: [String]]?

    func attempts(for branch: Branch) -> [String] {
        missedDescriptions?[branch.rawValue] ?? []
    }

    var discoveries: Set<Branch>?
    var discoveryOrder: [Branch]?
    var newDiscoveries: [Branch]?

    var known: Set<Branch> {
        Set(Damage.allCases.compactMap { $0.branches.first }).union(discoveries ?? [])
    }

    func title(for branch: Branch) -> String {
        known.contains(branch) ? L(branch.rawValue) : L("未知")
    }

    private mutating func dealBranches() -> [Branch] {
        let unlocked = known
        let order = discoveryOrder ?? Branch.allCases.shuffled()
        discoveryOrder = order
        // Keep the first locked branch of each family in play until discovered.
        let challenges = Damage.allCases.compactMap { category in
            order.first { $0.damage == category && !unlocked.contains($0) }
        }
        let familiar = unlocked.shuffled().prefix(6 - challenges.count)
        return (challenges + familiar).shuffled()
    }

    var remaining: Int { max(0, Self.duration - elapsed) }
    var urgent: Bool { remaining <= 10 }
    var visible: [Job] { jobs.filter { $0.arrivesAt <= elapsed } }
    var delivered: Int { jobs.filter { $0.stage == .delivered || $0.stage == .deliveredPolished }.count }
    var worker: Job? { jobs.first { $0.stage == .repairing || $0.stage == .finishing } }

    mutating func start() {
        shift += 1
        elapsed = 0
        inspected = 0
        typed = 0
        savedSeconds = 0
        earned = 0
        streak = 0; best = 0
        running = true
        let regions: [Region] = [.topRight, .bottomLeft, .topLeft, .bottomRight, .topRight, .bottomLeft]
        let arrivals = [0, 4, 12, 22, 33, 45]
        newDiscoveries = []
        let variants = dealBranches()
        jobs = regions.enumerated().map { index, region in
            Job(id: index, damage: variants[index].damage,
                region: Region.allCases.randomElement() ?? region, arrivesAt: arrivals[index], branch: variants[index])
        }
    }

    mutating func tick() {
        guard running else { return }
        elapsed += 1
        if let index = jobs.firstIndex(where: { $0.endsAt == elapsed }) {
            if jobs[index].stage == .repairing {
                jobs[index].stage = jobs[index].mark?.autoColor == true ? .queuedFinish : .ready
            } else {
                jobs[index].stage = .polished
            }
            jobs[index].endsAt = nil
        }
        if elapsed >= Self.duration {
            // Resolve the last tick before crediting finished repairs exactly once.
            for i in jobs.indices {
                let eligible = jobs[i].stage == .ready || jobs[i].stage == .polished
                switch jobs[i].stage {
                case .queuedFinish, .finishing:
                    jobs[i].endsAt = nil
                    jobs[i].stage = .ready
                case .ready, .polished: break
                default: continue
                }
                let id = jobs[i].id
                _ = deliver(id, automaticDelivery: true, discounted: !(eligible && deliveryMachine == true))
            }
            running = false
            return
        }
        schedule()
    }

    mutating func inspect(_ id: Int) {
        guard running, let index = jobs.firstIndex(where: { $0.id == id && !$0.inspected }) else { return }
        jobs[index].inspected = true
        inspected += 1
    }

    mutating func annotate(_ id: Int, with mark: Mark, typed: Bool, aiBranch: Branch? = nil, description: String? = nil) -> Bool {
        if let branch = mark.branch, !known.contains(branch) {
            guard typed && aiBranch == branch else { return false }
        }
        guard mark.branch == nil || mark.branch?.damage == mark.damage,
              mark.region != nil || mark.branch == .faded else { return false }
        guard typed || (stamp && (regionStamp == true || mark.branch == .faded)
                        && (mark.branch == nil || canPickBranch)) else { return false }
        guard mark.autoColor != true || colorKit == true, running, let index = jobs.firstIndex(where: { $0.id == id && $0.mark == nil && $0.stage == .waiting }) else { return false }
        jobs[index].mark = mark
        let actual = jobs[index].variant
        if typed, !known.contains(actual), mark.branch != actual,
           let phrase = description?.trimmingCharacters(in: .whitespacesAndNewlines),
           !phrase.isEmpty {
            var entries = attempts(for: actual)
            entries.removeAll { $0 == phrase }
            entries.insert(phrase, at: 0)
            if missedDescriptions == nil { missedDescriptions = [:] }
            missedDescriptions?[actual.rawValue] = Array(entries.prefix(10))
        }
        if let branch = aiBranch, typed, mark.branch == branch,
           jobs[index].variant == branch, !known.contains(branch) {
            if let phrase = description, !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if unlockDescriptions == nil { unlockDescriptions = [:] }
                unlockDescriptions?[branch.rawValue] = phrase
            }
            discoveries = (discoveries ?? []).union([branch])
            newDiscoveries = (newDiscoveries ?? []) + [branch]
        }
        streak = mark.damage == jobs[index].damage && jobs[index].locationCorrect ? streak + 1 : 0
        best = max(best, streak)
        earned += Double(streak * 5); cash += Double(streak * 5)
        schedule()
        if typed { self.typed += 1 }
        return true
    }

    mutating func requestFinish(_ id: Int) {
        guard running, let index = jobs.firstIndex(where: { $0.id == id && $0.stage == .ready }) else { return }
        jobs[index].stage = .queuedFinish
        schedule()
    }

    mutating func deliver(_ id: Int) -> Bool {
        deliver(id, automaticDelivery: false, discounted: false)
    }

    private mutating func deliver(_ id: Int, automaticDelivery: Bool, discounted: Bool) -> Bool {
        guard running, let index = jobs.firstIndex(where: { $0.id == id }),
              jobs[index].stage == .ready || jobs[index].stage == .polished else { return false }
        jobs[index].stage = jobs[index].stage == .polished ? .deliveredPolished : .delivered
        jobs[index].autoDelivered = automaticDelivery
        jobs[index].halfPrice = discounted
        let fee = jobs[index].fee
        cash += fee
        earned += fee
        if delivered == jobs.count { running = false }
        return true
    }

    mutating func buyStamp() {
        guard !stamp, cash >= Double(Self.stampPrice) else { return }
        cash -= Double(Self.stampPrice)
        stamp = true
    }

    mutating func buyDeliveryMachine() {
        guard deliveryMachine != true, cash >= Self.deliveryPrice else { return }
        cash -= Self.deliveryPrice
        deliveryMachine = true
    }

    private mutating func schedule() {
        guard worker == nil else { return }
        if let index = jobs.firstIndex(where: { $0.stage == .queuedFinish }) {
            jobs[index].stage = .finishing
            jobs[index].endsAt = elapsed + 6
            return
        }
        guard let index = jobs.firstIndex(where: { $0.stage == .waiting && $0.mark != nil }) else { return }
        let job = jobs[index]
        savedSeconds += 16 - job.repairSeconds
        jobs[index].stage = .repairing
        jobs[index].endsAt = elapsed + job.repairSeconds
    }
}

// Combine player-provided fields only. The answer is unavailable at this stage.
struct MarkParts {
    var damage: Damage?
    var region: Region?
    var branch: Branch?

    enum Issue: String, Error {
        case area = "文字與印章的方位不同，請修改其中一項。"
        case kind = "文字與印章的破損樣式不同，請修改其中一項。"
        case detail = "文字與印章的分支不同，請修改其中一項。"
        case missingArea = "還缺方位，請輸入左上、右上、左下或右下。"
        case missingKind = "還缺破損樣式，請描述照片的問題。"
    }

    func combined(with text: MarkParts, autoColor: Bool) throws -> Mark {
        if let region, let other = text.region, region != other { throw Issue.area }
        if let branch, let other = text.branch, branch != other { throw Issue.detail }
        let subtype = branch ?? text.branch
        let categories = [damage, text.damage, subtype?.damage].compactMap { $0 }
        guard let category = categories.first else { throw Issue.missingKind }
        guard categories.allSatisfy({ $0 == category }) else { throw Issue.kind }
        let location = region ?? text.region
        guard location != nil || subtype == .faded else { throw Issue.missingArea }
        return Mark(damage: category, region: subtype == .faded ? nil : location,
                    branch: subtype, autoColor: autoColor)
    }
}

extension Double {
    var coins: String { String(format: self == rounded() ? "%.0f" : "%.2f", self) }
}
