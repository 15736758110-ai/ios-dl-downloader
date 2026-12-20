import SwiftUI
import Foundation

enum AppLanguage: String, Codable {
    case zh
    case en

    var locale: Locale {
        Locale(identifier: self == .zh ? "zh-Hans" : "en")
    }

    var displayName: String {
        self == .zh ? "中" : "EN"
    }
}

// 语言状态：记忆到 UserDefaults；文案从 Localizable.strings 读取。
final class LocalizationStore: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "dl_app_lang")
        }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "dl_app_lang") ?? "zh"
        self.language = AppLanguage(rawValue: raw) ?? .zh
    }

    func toggle() {
        language = language == .zh ? .en : .zh
    }

    // 取当前语言文案；缺键回退到 key 本身。
    func t(_ key: String) -> String {
        let localeCode = language == .zh ? "zh-Hans" : "en"
        guard let path = Bundle.main.path(forResource: localeCode, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return NSLocalizedString(key, comment: "")
        }
        let value = bundle.localizedString(forKey: key, value: nil, table: nil)
        return value == key ? key : value
    }
}

// 引擎层静态本地化入口；App 启动时把 translate 绑定到 LocalizationStore.t。
enum LS {
    static var translate: (String) -> String = { $0 }
    private static func t(_ key: String) -> String { translate(key) }

    static var errInvalidUrl: String { t("errInvalidUrl") }
    static var errEmptyUrl: String { t("errEmptyUrl") }
    static var errProbeFail: String { t("errProbeFail") }
    static var errSizeMismatch: String { t("errSizeMismatch") }
    static var errOpenFail: String { t("errOpenFail") }
    static var errNetwork: String { t("errNetwork") }
    static var errUnknown: String { t("errUnknown") }
}
