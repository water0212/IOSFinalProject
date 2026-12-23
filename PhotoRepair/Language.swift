import Foundation
import Observation

enum LanguageChoice: String, CaseIterable {
    case system, traditional = "zh-Hant", english = "en"
    var title: String {
        switch self {
        case .system: return L("跟隨系統")
        case .traditional: return "繁體中文"
        case .english: return "English"
        }
    }
}

@Observable final class StudioLanguage {
    static let shared = StudioLanguage()
    private static let key = "studio.language"
    private init() {}
    var choice = LanguageChoice(rawValue: UserDefaults.standard.string(forKey: StudioLanguage.key) ?? "") ?? .system {
        didSet { UserDefaults.standard.set(choice.rawValue, forKey: Self.key) }
    }

    var locale: Locale {
        choice == .system ? .autoupdatingCurrent : Locale(identifier: choice.rawValue)
    }

    var bundle: Bundle {
        guard choice != .system,
              let url = Bundle.main.url(forResource: choice.rawValue, withExtension: "lproj"),
              let selected = Bundle(url: url) else { return .main }
        return selected
    }
}

func L(_ key: String, _ arguments: Any...) -> String {
    let localized = StudioLanguage.shared.bundle.localizedString(forKey: key, value: nil, table: nil)
    return arguments.enumerated().reduce(localized) { result, pair in
        result.replacingOccurrences(of: "{\(pair.offset)}", with: String(describing: pair.element))
    }
}
