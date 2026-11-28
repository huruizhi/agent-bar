import Combine
import Foundation

enum ToolSelection: String, Codable, CaseIterable {
    case automatic, claudeCodex, antigravityCodex, claudeAntigravity

    var tools: [AgentBrand] {
        switch self {
        case .automatic: return []
        case .claudeCodex: return [.claude, .codex]
        case .antigravityCodex: return [.antigravity, .codex]
        case .claudeAntigravity: return [.claude, .antigravity]
        }
    }

    var title: String {
        tools.isEmpty ? L("自動選擇", "Automatically select") : tools.map(\.name).joined(separator: " + ")
    }
}

struct Tuning: Codable, Equatable {
    var screenSwitch = "top"
    var showCompactQuota = false
    var unreadBadge = true
    var systemNotify = true
    var completionSound = true
    var idlePause: Double = 10
    var language = "auto"
    var codexEnabled = true
    var claudeVisible = true
    var antigravityVisible = true
    var toolSelection = ToolSelection.automatic
    var sound = "zen-success"
    var islandOffset: Double = 0

    init() {}

    func shows(_ brand: AgentBrand) -> Bool {
        switch brand {
        case .claude: return claudeVisible
        case .codex: return codexEnabled
        case .antigravity: return antigravityVisible
        }
    }

    mutating func setVisible(_ on: Bool, for brand: AgentBrand) {
        switch brand {
        case .claude: claudeVisible = on
        case .codex: codexEnabled = on
        case .antigravity: antigravityVisible = on
        }
    }

    private enum LegacyCodingKeys: String, CodingKey {
        case external, notchUsage
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
        let defaults = Tuning()
        let external = try legacy.decodeIfPresent(Bool.self, forKey: .external)
        screenSwitch = try c.decodeIfPresent(String.self, forKey: .screenSwitch)
            ?? (external == false ? "fixed" : defaults.screenSwitch)
        let oldQuota = try legacy.decodeIfPresent(String.self, forKey: .notchUsage)
        showCompactQuota = try c.decodeIfPresent(Bool.self, forKey: .showCompactQuota) ?? (oldQuota == "always")
        unreadBadge = try c.decodeIfPresent(Bool.self, forKey: .unreadBadge) ?? defaults.unreadBadge
        systemNotify = try c.decodeIfPresent(Bool.self, forKey: .systemNotify) ?? defaults.systemNotify
        completionSound = try c.decodeIfPresent(Bool.self, forKey: .completionSound) ?? defaults.completionSound
        idlePause = try c.decodeIfPresent(Double.self, forKey: .idlePause) ?? defaults.idlePause
        let savedLanguage = try c.decodeIfPresent(String.self, forKey: .language) ?? defaults.language
        language = savedLanguage == "zh" ? "zh-Hant" : savedLanguage
        codexEnabled = try c.decodeIfPresent(Bool.self, forKey: .codexEnabled) ?? defaults.codexEnabled
        claudeVisible = try c.decodeIfPresent(Bool.self, forKey: .claudeVisible) ?? defaults.claudeVisible
        antigravityVisible = try c.decodeIfPresent(Bool.self, forKey: .antigravityVisible) ?? defaults.antigravityVisible
        let selection = try c.decodeIfPresent(String.self, forKey: .toolSelection)
        toolSelection = selection.flatMap(ToolSelection.init(rawValue:)) ?? defaults.toolSelection
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? defaults.sound
        islandOffset = try c.decodeIfPresent(Double.self, forKey: .islandOffset) ?? defaults.islandOffset
    }
}

let tuningPath = islandDataDir + "/tuning.json"

final class TuningStore: ObservableObject {
    @Published var t: Tuning {
        didSet {
            if t != oldValue { save() }
        }
    }
    @Published var dragOffset: Double?
    var islandOffset: Double { dragOffset ?? t.islandOffset }

    init() {
        if let data = FileManager.default.contents(atPath: tuningPath),
           let preferences = try? JSONDecoder().decode(Tuning.self, from: data) {
            t = preferences
        } else {
            t = Tuning()
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(t) {
            try? FileManager.default.createDirectory(atPath: islandDataDir, withIntermediateDirectories: true)
            try? data.write(to: URL(fileURLWithPath: tuningPath), options: .atomic)
        }
    }
}
