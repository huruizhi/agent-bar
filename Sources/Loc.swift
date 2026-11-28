import Foundation

enum AppLanguage {
    case english, simplified, traditional

    static var current: Self {
        resolve(appTuning.t.language, system: Locale.preferredLanguages.first ?? "en")
    }

    static func resolve(_ preference: String, system: String) -> Self {
        switch preference {
        case "en": return .english
        case "zh-Hans": return .simplified
        case "zh", "zh-Hant": return .traditional
        default:
            let parts = system.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" })
            guard parts.first == "zh" else { return .english }
            if parts.contains("hans") { return .simplified }
            if parts.contains("hant") || parts.contains(where: { ["tw", "hk", "mo"].contains($0) }) {
                return .traditional
            }
            return .simplified
        }
    }

    private static let simplifiedCache: NSCache<NSString, NSString> = {
        let cache = NSCache<NSString, NSString>()
        cache.countLimit = 512
        return cache
    }()
    private static let simplifiedWords = [
        ("设定档", "设置文件"), ("设定", "设置"), ("滑鼠", "鼠标"), ("浏海", "刘海"),
        ("选单", "菜单"), ("分页", "标签页"), ("中断连接", "断开连接"),
        ("档案", "文件"), ("资料夹", "文件夹"), ("荧幕", "屏幕"), ("终端机", "终端"),
        ("网路", "网络"), ("登入", "登录"), ("登出", "退出登录"), ("程式码", "代码"),
        ("应用程式", "应用程序"), ("程式", "脚本"), ("指令", "命令"), ("资讯", "信息"),
        ("预设", "默认"), ("音效", "提示音"), ("连结", "链接"), ("图示", "图标"),
        ("置中", "居中"),
    ]

    static func simplify(_ text: String) -> String {
        let key = text as NSString
        if let cached = simplifiedCache.object(forKey: key) { return cached as String }
        let converted = text.applyingTransform(StringTransform("Hant-Hans"), reverse: false) ?? text
        let result = simplifiedWords.reduce(converted) {
            $0.replacingOccurrences(of: $1.0, with: $1.1)
        }
        simplifiedCache.setObject(result as NSString, forKey: key)
        return result
    }

    func text(_ zh: String, _ en: String) -> String {
        switch self {
        case .english: return en
        case .simplified: return Self.simplify(zh)
        case .traditional: return zh
        }
    }
}

func L(_ zh: String, _ en: String) -> String { AppLanguage.current.text(zh, en) }
