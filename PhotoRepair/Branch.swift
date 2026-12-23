import Foundation

enum Branch: String, Codable, CaseIterable {
    case corner = "缺角", tear = "撕裂", hole = "破洞"
    case fine = "細刮痕", parallel = "平行擦痕", scuff = "大片擦傷"
    case mono = "黑白雜點", chroma = "彩色雜訊", coarse = "粗顆粒"
    case bleach = "局部泛白", faded = "整體褪色", yellow = "泛黃"

    var damage: Damage {
        switch self {
        case .corner, .tear, .hole: return .missing
        case .fine, .parallel, .scuff: return .wear
        case .mono, .chroma, .coarse: return .noise
        case .bleach, .faded, .yellow: return .fade
        }
    }

    var example: String {
        switch self {
        case .corner: return L("右上角整個缺了一塊，紙邊斜斜的。")
        case .tear: return L("右上方的紙邊裂開了，有一道鋸齒狀的撕痕。")
        case .hole: return L("右上方破了一個圓洞，四周的紙還在。")
        case .fine: return L("右上有一條又細又長的白色刮痕。")
        case .parallel: return L("右上有好幾道平行的斜刮痕。")
        case .scuff: return L("右上方磨掉了一大片，露出一團毛糙的白痕。")
        case .mono: return L("右上有一堆黑白小點，像電視雪花。")
        case .chroma: return L("右上方布滿了紅綠藍的小亮點。")
        case .coarse: return L("右上有一塊粗粗的方形顆粒，像馬賽克。")
        case .bleach: return L("右上有一小片泛白，還看得見底下的景物。")
        case .faded: return L("整張照片都褪色了，像蒙了一層灰霧。")
        case .yellow: return L("右上那片像舊紙一樣泛黃。")
        }
    }
}

extension Damage {
    var branches: [Branch] { Branch.allCases.filter { $0.damage == self } }
}

extension Job {
    var variant: Branch { branch ?? damage.branches[0] }
    var locationCorrect: Bool { variant == .faded || mark?.region == region }
    var branchBonus: Int { mark?.damage == damage && mark?.branch == variant ? 3 : 0 }
    var repairSeconds: Int {
        guard mark?.damage == damage else { return 16 }
        return (locationCorrect ? 8 : 12) - branchBonus
    }
}
