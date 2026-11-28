import Combine
import Foundation

enum DisplayMode: String, Codable, CaseIterable {
    case compact, auto, always, hover
    var title: String {
        switch self {
        case .compact: return L("緊湊", "Compact")
        case .auto: return L("自動", "Auto")
        case .always: return L("常駐", "Always")
        case .hover: return L("滑鼠靠近", "On hover")
        }
    }
    var hint: String {
        switch self {
        case .compact: return L("平時顯示窄條，任務執行時圖示旋轉。點擊瀏海展開額度，再點一次或點外面收合。", "Uses a narrow strip with spinning task icons. Click it to open quotas, then click it again or click outside to close.")
        case .auto: return L("有任務時展開，完成後縮回瀏海。滑鼠碰到瀏海也會展開。", "Expands while a task runs and shrinks back into the notch when it's done. Hovering the notch also expands it.")
        case .always: return L("保持展開，沒有任務時顯示額度。", "Keeps the island open and shows quotas when idle.")
        case .hover: return L("平常縮在瀏海裡，滑鼠碰到瀏海才展開。", "Stays tucked in the notch and expands only when you hover it.")
        }
    }
}

struct Tuning: Codable, Equatable {
    var mode: DisplayMode = .compact
    // 多螢幕時小島怎麼換螢幕："top" 滑鼠碰到那個螢幕的頂端才丟過去／"follow" 滑鼠在哪就跟到哪／"fixed" 固定主螢幕
    var screenSwitch = "top"
    var vGap: Double = 16          // 瀏海下緣到內容、內容到島底
    var sidePad: Double = 32       // 內容到內凹之間的左右留白
    var lineGap: Double = 8        // 兩行之間
    var wing: Double = 28          // 兩側內凹寬度
    var radius: Double = 28        // 下緣圓角
    var minWidth: Double = 320
    var maxWidth: Double = 480
    var labelSize: Double = 17
    var detailSize: Double = 14
    var iconCell: Double = 6       // 圖示每一格的邊長（光核的大小也跟著它）
    var iconStyle = "agent"        // "agent" 旋轉標誌 / "pixel" 像素格 / "orb" 光核
    var spinOnWork = true          // 執行任務時圖示持續旋轉
    var notchBar = true            // 沒有展開時，常駐在瀏海兩側顯示任務狀態與用量提醒
    var notchUsage = "hover"       // "always" 常駐顯示用量數字 / "hover" 靠近時顯示 / "off" 只顯示圖示
    var usageWarn: Double = 75     // 用量達到幾 % 時顯示預警（⚠ 與橙紅光）
    var unreadBadge = true         // 背景任務完成後在瀏海保留綠點提醒，直到查看
    var orbAura = true             // 小島底部的漸層光（沿用舊的設定名稱，已存的開關才不會失效）
    var showTitle = true           // 多個任務時在最上面顯示 session 標題
    var titleSize: Double = 10.5
    var bounce: Double = 55        // 展開／收合的彈跳程度，0 不彈、100 最彈
    var popOnFinish = true         // 任務結束時，就算小島沒在顯示也彈出來提醒
    var systemNotify = true        // 完成時發 macOS 系統通知（hook/notify.py 讀這兩個）
    var completionSound = true     // 完成時播音效
    var idlePause: Double = 10     // 送出後幾秒完全沒動靜就自動暫停（0 = 不自動暫停）
    var catScene = true            // 小島底部的點陣貓咪場景
    var autoUpdate = true
    var language = "auto"          // auto／zh-Hans／zh-Hant／en
    var codexEnabled = true        // 也顯示 Codex 的任務（讀 ~/.codex/sessions 的紀錄）
    var funVerbs = false           // Thinking 改成 Whirring…、Pondering… 這類趣味動詞（預設用好懂的 Thinking）
    var yieldOnHover = true        // 滑鼠經過展開的小島時先縮回瀏海讓開
    var showDetail = true          // 最上面那行細節（正在讀的檔案、跑的指令…）
    var showLabel = true           // 狀態字（Thinking、Running command…）
    var showTokens = true          // token 數
    var showIcon = true            // 狀態字左邊的圖示（光核／像素格）；有貓的時候可以關掉
    var sound = "zen-success"      // 音效名稱：repo sounds/ 的檔名或 macOS 內建音效名（hook/notify.py 用同一套規則找檔案）
    var islandOffset: Double = 0   // 小島離螢幕正中央的水平偏移（點），拖動小島可以左右移動；0 = 置中

    init() {}

    private enum LegacyCodingKeys: String, CodingKey {
        case external
    }

    mutating func resetAppearance() {
        let defaults = Tuning()
        vGap = defaults.vGap
        sidePad = defaults.sidePad
        lineGap = defaults.lineGap
        wing = defaults.wing
        radius = defaults.radius
        minWidth = defaults.minWidth
        maxWidth = defaults.maxWidth
        labelSize = defaults.labelSize
        detailSize = defaults.detailSize
        iconCell = defaults.iconCell
        iconStyle = defaults.iconStyle
        titleSize = defaults.titleSize
        bounce = defaults.bounce
        catScene = defaults.catScene
        orbAura = defaults.orbAura
        funVerbs = defaults.funVerbs
        showTitle = defaults.showTitle
        showDetail = defaults.showDetail
        showLabel = defaults.showLabel
        showTokens = defaults.showTokens
        showIcon = defaults.showIcon
    }

    // 舊版 tuning.json 少了新欄位時，用預設值補上，不要整份讀失敗。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Tuning()
        let savedMode = try c.decodeIfPresent(String.self, forKey: .mode)
        mode = savedMode.flatMap(DisplayMode.init(rawValue:)) ?? d.mode
        if let saved = try c.decodeIfPresent(String.self, forKey: .screenSwitch) {
            screenSwitch = saved
        } else {
            let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
            let followsDisplays = try legacy.decodeIfPresent(Bool.self, forKey: .external)
            screenSwitch = followsDisplays == false ? "fixed" : d.screenSwitch
        }
        vGap = try c.decodeIfPresent(Double.self, forKey: .vGap) ?? d.vGap
        sidePad = try c.decodeIfPresent(Double.self, forKey: .sidePad) ?? d.sidePad
        lineGap = try c.decodeIfPresent(Double.self, forKey: .lineGap) ?? d.lineGap
        wing = try c.decodeIfPresent(Double.self, forKey: .wing) ?? d.wing
        radius = try c.decodeIfPresent(Double.self, forKey: .radius) ?? d.radius
        minWidth = try c.decodeIfPresent(Double.self, forKey: .minWidth) ?? d.minWidth
        maxWidth = try c.decodeIfPresent(Double.self, forKey: .maxWidth) ?? d.maxWidth
        labelSize = try c.decodeIfPresent(Double.self, forKey: .labelSize) ?? d.labelSize
        detailSize = try c.decodeIfPresent(Double.self, forKey: .detailSize) ?? d.detailSize
        iconCell = try c.decodeIfPresent(Double.self, forKey: .iconCell) ?? d.iconCell
        spinOnWork = try c.decodeIfPresent(Bool.self, forKey: .spinOnWork) ?? d.spinOnWork
        iconStyle = try c.decodeIfPresent(String.self, forKey: .iconStyle) ?? d.iconStyle
        notchBar = try c.decodeIfPresent(Bool.self, forKey: .notchBar) ?? d.notchBar
        notchUsage = try c.decodeIfPresent(String.self, forKey: .notchUsage) ?? d.notchUsage
        usageWarn = try c.decodeIfPresent(Double.self, forKey: .usageWarn) ?? d.usageWarn
        unreadBadge = try c.decodeIfPresent(Bool.self, forKey: .unreadBadge) ?? d.unreadBadge
        orbAura = try c.decodeIfPresent(Bool.self, forKey: .orbAura) ?? d.orbAura
        showTitle = try c.decodeIfPresent(Bool.self, forKey: .showTitle) ?? d.showTitle
        titleSize = try c.decodeIfPresent(Double.self, forKey: .titleSize) ?? d.titleSize
        bounce = try c.decodeIfPresent(Double.self, forKey: .bounce) ?? d.bounce
        popOnFinish = try c.decodeIfPresent(Bool.self, forKey: .popOnFinish) ?? d.popOnFinish
        systemNotify = try c.decodeIfPresent(Bool.self, forKey: .systemNotify) ?? d.systemNotify
        completionSound = try c.decodeIfPresent(Bool.self, forKey: .completionSound) ?? d.completionSound
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? d.sound
        idlePause = try c.decodeIfPresent(Double.self, forKey: .idlePause) ?? d.idlePause
        catScene = try c.decodeIfPresent(Bool.self, forKey: .catScene) ?? d.catScene
        autoUpdate = try c.decodeIfPresent(Bool.self, forKey: .autoUpdate) ?? d.autoUpdate
        let savedLanguage = try c.decodeIfPresent(String.self, forKey: .language) ?? d.language
        language = savedLanguage == "zh" ? "zh-Hant" : savedLanguage
        codexEnabled = try c.decodeIfPresent(Bool.self, forKey: .codexEnabled) ?? d.codexEnabled
        funVerbs = try c.decodeIfPresent(Bool.self, forKey: .funVerbs) ?? d.funVerbs
        yieldOnHover = try c.decodeIfPresent(Bool.self, forKey: .yieldOnHover) ?? d.yieldOnHover
        showDetail = try c.decodeIfPresent(Bool.self, forKey: .showDetail) ?? d.showDetail
        showLabel = try c.decodeIfPresent(Bool.self, forKey: .showLabel) ?? d.showLabel
        showTokens = try c.decodeIfPresent(Bool.self, forKey: .showTokens) ?? d.showTokens
        showIcon = try c.decodeIfPresent(Bool.self, forKey: .showIcon) ?? d.showIcon
        islandOffset = try c.decodeIfPresent(Double.self, forKey: .islandOffset) ?? d.islandOffset
    }
}

let tuningPath = islandDataDir + "/tuning.json"

final class TuningStore: ObservableObject {
    @Published var t: Tuning {
        didSet {
            if t != oldValue { save() }
        }
    }
    @Published var preview = false      // 在真的螢幕上用範例內容展開
    @Published var dragOffset: Double?  // 拖動中的即時位置；放手才寫進設定檔
    var islandOffset: Double { dragOffset ?? t.islandOffset }

    init() {
        if let d = FileManager.default.contents(atPath: tuningPath),
           let v = try? JSONDecoder().decode(Tuning.self, from: d) {
            t = v
        } else {
            t = Tuning()
        }
    }

    func resetAppearance() {
        var updated = t
        updated.resetAppearance()
        t = updated
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(t) {
            try? FileManager.default.createDirectory(atPath: islandDataDir, withIntermediateDirectories: true)
            try? d.write(to: URL(fileURLWithPath: tuningPath), options: .atomic)
        }
    }
}
