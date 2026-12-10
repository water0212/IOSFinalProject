import Foundation

enum Damage: String, Codable, CaseIterable {
    case missing, wear, noise

    var words: [String] {
        switch self {
        case .missing: return ["缺失", "缺角", "missing", "torn"]
        case .wear: return ["磨損", "刮痕", "wear", "scratch"]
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
}

enum Stage: String, Codable {
    case waiting, repairing, ready, queuedFinish, finishing, polished, delivered, deliveredPolished
}

struct Job: Identifiable, Codable {
    let id: Int
    let damage: Damage
    let region: Region
    let arrivesAt: Int
    var stage: Stage = .waiting
    var mark: Mark?
    var endsAt: Int?
    var inspected = false
}

struct Game: Codable {
    static let duration = 90
    static let stampPrice = 60
    static let heatmapPrice = 95

    var cash = 0
    var stamp = false
    var heatmap = false
    var elapsed = 0
    var running = false
    var shift = 0
    var jobs: [Job] = []
    var inspected = 0
    var typed = 0
    var savedSeconds = 0
    var earned = 0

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
        running = true
        let regions: [Region] = [.topRight, .bottomLeft, .topLeft, .bottomRight, .topRight, .bottomLeft]
        let arrivals = [0, 4, 12, 22, 33, 45]
        jobs = regions.enumerated().map { index, region in
            Job(id: index, damage: Damage.allCases[(index + shift - 1) % 3],
                region: region, arrivesAt: arrivals[index])
        }
    }

    mutating func tick() {
        guard running else { return }
        elapsed += 1
        if let index = jobs.firstIndex(where: { $0.endsAt == elapsed }) {
            jobs[index].stage = jobs[index].stage == .repairing ? .ready : .polished
            jobs[index].endsAt = nil
        }
        if elapsed >= Self.duration {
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

    mutating func annotate(_ id: Int, with mark: Mark, typed: Bool) -> Bool {
        guard running, let index = jobs.firstIndex(where: { $0.id == id && $0.stage == .waiting }) else { return false }
        jobs[index].mark = mark
        if typed { self.typed += 1 }
        return true
    }

    mutating func requestFinish(_ id: Int) {
        guard running, let index = jobs.firstIndex(where: { $0.id == id && $0.stage == .ready }) else { return }
        jobs[index].stage = .queuedFinish
        schedule()
    }

    mutating func deliver(_ id: Int) -> Bool {
        guard running, let index = jobs.firstIndex(where: { $0.id == id }),
              jobs[index].stage == .ready || jobs[index].stage == .polished else { return false }
        let fee = jobs[index].stage == .polished ? 45 : 30
        jobs[index].stage = fee == 45 ? .deliveredPolished : .delivered
        cash += fee
        earned += fee
        return true
    }

    mutating func buyStamp() {
        guard !stamp, cash >= Self.stampPrice else { return }
        cash -= Self.stampPrice
        stamp = true
    }

    mutating func buyHeatmap() {
        guard !heatmap, cash >= Self.heatmapPrice else { return }
        cash -= Self.heatmapPrice
        heatmap = true
    }

    private mutating func schedule() {
        guard worker == nil else { return }
        if let index = jobs.firstIndex(where: { $0.stage == .queuedFinish }) {
            jobs[index].stage = .finishing
            jobs[index].endsAt = elapsed + 6
            return
        }
        // The intake window gives the player time to inspect each new photo.
        guard let index = jobs.firstIndex(where: { $0.stage == .waiting && $0.arrivesAt + 8 <= elapsed }) else { return }
        let job = jobs[index]
        let bonus = job.mark?.damage == job.damage ? (job.mark?.region == job.region ? 8 : 4) : 0
        savedSeconds += bonus
        jobs[index].stage = .repairing
        jobs[index].endsAt = elapsed + 16 - bonus
    }
}
