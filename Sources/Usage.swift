import AppKit
import Foundation
import SwiftUI

// MARK: - Agent 品牌與旋轉圖示（參考 agent-island.dev/zh/#features）

enum AgentBrand: String, CaseIterable, Identifiable {
    case claude
    case codex
    case antigravity

    var id: String { rawValue }

    var name: String {
        switch self {
        case .claude: return "Claude"
        case .codex: return "Codex"
        case .antigravity: return "Antigravity"
        }
    }

    var color: Color {
        switch self {
        case .claude: return Color(.sRGB, red: 0.80, green: 0.47, blue: 0.36, opacity: 1)       // #CC785C
        case .codex: return Color(.sRGB, red: 0.35, green: 0.66, blue: 0.94, opacity: 1)        // #5AA8F0
        case .antigravity: return Color(.sRGB, red: 0.48, green: 0.55, blue: 1.00, opacity: 1)  // #7B8CFF
        }
    }

    var nsColor: NSColor {
        switch self {
        case .claude: return NSColor(srgbRed: 0.80, green: 0.47, blue: 0.36, alpha: 1)
        case .codex: return NSColor(srgbRed: 0.35, green: 0.66, blue: 0.94, alpha: 1)
        case .antigravity: return NSColor(srgbRed: 0.48, green: 0.55, blue: 1.00, alpha: 1)
        }
    }

    static func detect(id: String, title: String = "") -> AgentBrand {
        let lower = (id + " " + title).lowercased()
        if lower.contains("codex") { return .codex }
        if lower.contains("antigravity") { return .antigravity }
        return .claude
    }
}

// 1:1 精確向量繪製各家 Agent 官方輪廓（24×24 viewBox 預先轉為 M/L/C/Z 路徑並快取，任意尺寸與旋轉角度皆銳利無鋸齒）：
// - Claude：官方 12 芒非對稱手繪星芒（#CC785C）
// - Codex：OpenAI 交織六瓣迴旋結（奇偶填充鏤空中心六邊形，#5AA8F0）
// - Antigravity：Gemini 四角星芒標誌（#7B8CFF）
enum AgentVectorPaths {
    static let claude = parse(
        "M4.714 15.956 L9.432 13.308 L9.511 13.078 L9.431 12.95 L9.201 12.95 L8.411 12.902 L5.716 12.829 L3.379 12.732 L1.114 12.61 L0.544 12.489 L0.009 11.785 L0.064 11.432 L0.544 11.111 L1.229 11.171 L2.747 11.275 L5.024 11.432 L6.675 11.53 L9.122 11.785 L9.511 11.785 L9.565 11.627 L9.432 11.53 L9.329 11.432 L6.973 9.836 L4.423 8.148 L3.087 7.176 L2.365 6.685 L2 6.223 L1.842 5.215 L2.498 4.493 L3.378 4.553 L3.602 4.614 L4.495 5.3 L6.401 6.776 L8.891 8.609 L9.255 8.913 L9.401 8.809 L9.419 8.737 L9.255 8.463 L7.901 6.017 L6.456 3.527 L5.812 2.495 L5.642 1.876 C5.578 1.638 5.543 1.393 5.539 1.147 L6.287 0.133 L6.7 0 L7.695 0.134 L8.115 0.498 L8.734 1.913 L9.735 4.14 L11.29 7.17 L11.745 8.068 L11.988 8.9 L12.078 9.155 L12.237 9.155 L12.237 9.01 L12.364 7.304 L12.601 5.209 L12.831 2.514 L12.911 1.754 L13.287 0.844 L14.034 0.352 L14.617 0.632 L15.097 1.317 L15.03 1.761 L14.744 3.612 L14.186 6.515 L13.821 8.457 L14.034 8.457 L14.277 8.215 L15.26 6.909 L16.912 4.845 L17.64 4.025 L18.49 3.121 L19.037 2.69 L20.069 2.69 L20.828 3.819 L20.488 4.985 L19.425 6.332 L18.545 7.474 L17.282 9.174 L16.492 10.534 L16.566 10.644 L16.754 10.624 L19.607 10.018 L21.149 9.738 L22.989 9.423 L23.821 9.811 L23.911 10.206 L23.584 11.013 L21.617 11.499 L19.31 11.961 L15.874 12.774 L15.831 12.804 L15.88 12.865 L17.428 13.011 L18.09 13.047 L19.71 13.047 L22.728 13.272 L23.518 13.794 L23.991 14.432 L23.911 14.917 L22.698 15.537 L21.058 15.148 L17.233 14.238 L15.923 13.909 L15.74 13.909 L15.74 14.019 L16.833 15.087 L18.836 16.897 L21.344 19.227 L21.471 19.805 L21.15 20.26 L20.81 20.211 L18.606 18.554 L17.756 17.807 L15.831 16.187 L15.704 16.187 L15.704 16.357 L16.147 17.006 L18.49 20.527 L18.612 21.607 L18.442 21.96 L17.835 22.173 L17.167 22.051 L15.795 20.127 L14.38 17.959 L13.239 16.016 L13.099 16.096 L12.425 23.35 L12.109 23.72 L11.381 24 L10.774 23.539 L10.452 22.792 L10.774 21.316 L11.162 19.392 L11.478 17.862 L11.763 15.962 L11.933 15.33 L11.921 15.288 L11.781 15.306 L10.349 17.273 L8.169 20.218 L6.445 22.063 L6.032 22.227 L5.316 21.857 L5.382 21.195 L5.783 20.606 L8.169 17.57 L9.608 15.688 L10.537 14.602 L10.531 14.444 L10.476 14.444 L4.138 18.56 L3.008 18.706 L2.523 18.25 L2.583 17.504 L2.814 17.261 L4.721 15.949 Z"
    )

    static let codex = parse(
        "M22.282 9.821 C22.825 8.186 22.637 6.397 21.766 4.91 C20.457 2.632 17.826 1.46 15.256 2.01 C13.808 0.4 11.611 -0.317 9.492 0.131 C7.373 0.579 5.653 2.123 4.981 4.182 C3.293 4.528 1.836 5.585 0.983 7.082 C-0.34 9.357 -0.04 12.227 1.726 14.178 C1.181 15.812 1.367 17.602 2.237 19.089 C3.547 21.369 6.18 22.541 8.751 21.989 C9.895 23.277 11.538 24.01 13.26 24 C15.894 24.002 18.227 22.302 19.032 19.794 C20.719 19.447 22.176 18.391 23.029 16.894 C24.337 14.623 24.035 11.769 22.282 9.821 Z M13.26 22.429 C12.209 22.431 11.19 22.062 10.383 21.388 L10.525 21.308 L15.304 18.55 C15.546 18.408 15.695 18.149 15.696 17.869 L15.696 11.132 L17.716 12.3 C17.737 12.31 17.751 12.33 17.754 12.352 L17.754 17.935 C17.749 20.415 15.74 22.424 13.26 22.429 Z M3.599 18.304 C3.072 17.393 2.883 16.326 3.065 15.29 L3.207 15.375 L7.99 18.134 C8.231 18.275 8.529 18.275 8.77 18.134 L14.613 14.765 L14.613 17.097 C14.612 17.122 14.6 17.145 14.58 17.159 L9.74 19.95 C7.589 21.189 4.842 20.452 3.599 18.304 Z M2.341 7.896 C2.872 6.979 3.71 6.281 4.706 5.923 L4.706 11.6 C4.703 11.879 4.851 12.139 5.094 12.277 L10.909 15.631 L8.889 16.799 C8.866 16.811 8.84 16.811 8.818 16.799 L3.987 14.013 C1.841 12.769 1.105 10.023 2.341 7.872 Z M18.937 11.751 L13.104 8.364 L15.119 7.2 C15.141 7.188 15.168 7.188 15.19 7.2 L20.02 9.991 C21.528 10.861 22.398 12.523 22.253 14.258 C22.108 15.993 20.975 17.488 19.344 18.096 L19.344 12.418 C19.335 12.14 19.181 11.886 18.937 11.751 Z M20.948 8.728 L20.806 8.643 L16.032 5.861 C15.79 5.719 15.489 5.719 15.247 5.861 L9.409 9.23 L9.409 6.897 C9.406 6.873 9.417 6.85 9.437 6.836 L14.268 4.049 C15.779 3.179 17.657 3.26 19.088 4.258 C20.518 5.256 21.243 6.99 20.948 8.709 Z M8.306 12.863 L6.287 11.699 C6.266 11.687 6.252 11.666 6.248 11.643 L6.248 6.074 C6.251 4.33 7.26 2.745 8.84 2.005 C10.419 1.266 12.283 1.506 13.624 2.62 L13.482 2.701 L8.704 5.459 C8.462 5.601 8.313 5.86 8.311 6.14 Z M9.404 10.498 L12.006 8.998 L14.613 10.498 L14.613 13.497 L12.016 14.997 L9.409 13.497 Z"
    )

    static let antigravity = parse(
        "M12 0.75 C12.42 6.82 17.18 11.58 23.25 12 C17.18 12.42 12.42 17.18 12 23.25 C11.58 17.18 6.82 12.42 0.75 12 C6.82 11.58 11.58 6.82 12 0.75 Z"
    )

    static func path(for brand: AgentBrand) -> CGPath {
        switch brand {
        case .claude: return claude
        case .codex: return codex
        case .antigravity: return antigravity
        }
    }

    private static func parse(_ s: String) -> CGPath {
        let p = CGMutablePath()
        let sc = Scanner(string: s)
        sc.charactersToBeSkipped = .whitespaces
        func num() -> CGFloat { CGFloat(sc.scanDouble() ?? 0) }
        while !sc.isAtEnd {
            if sc.scanString("M") != nil {
                p.move(to: CGPoint(x: num(), y: num()))
            } else if sc.scanString("L") != nil {
                p.addLine(to: CGPoint(x: num(), y: num()))
            } else if sc.scanString("C") != nil {
                let c1 = CGPoint(x: num(), y: num())
                let c2 = CGPoint(x: num(), y: num())
                let end = CGPoint(x: num(), y: num())
                p.addCurve(to: end, control1: c1, control2: c2)
            } else if sc.scanString("Z") != nil {
                p.closeSubpath()
            } else {
                _ = sc.scanCharacter()
            }
        }
        return p
    }
}

struct AgentMarkView: View {
    let brand: AgentBrand
    let size: CGFloat
    var tintOverride: Color? = nil

    var body: some View {
        let tint = tintOverride ?? brand.color
        Canvas { g, sz in
            let scale = min(sz.width, sz.height) / 24.0
            var tr = CGAffineTransform(scaleX: scale, y: scale)
            if let cg = AgentVectorPaths.path(for: brand).copy(using: &tr) {
                g.fill(Path(cg), with: .color(tint), style: FillStyle(eoFill: true))
            }
        }
        .frame(width: size, height: size)
    }
}

// 連續平滑旋轉控制器：停止旋轉時繼續順著原方向減速轉回 0 度（豎直正位），不會歪著停住也不會突兀跳回
final class SpinTracker {
    var angle: Double = 0
    var lastTime: Double = 0

    func isSettling(period: Double) -> Bool {
        let norm = ((angle.truncatingRemainder(dividingBy: period)) + period).truncatingRemainder(dividingBy: period)
        return norm > 0.3 && norm < (period - 0.3)
    }

    func step(now: Double, spinning: Bool, speedDegPerSec: Double, reverse: Bool, brand: AgentBrand) -> Double {
        if lastTime == 0 { lastTime = now }
        let dt = now - lastTime
        lastTime = now
        guard dt > 0, dt < 0.25 else { return angle }
        let dir: Double = reverse ? -1 : 1
        if spinning {
            angle = (angle + dir * speedDegPerSec * dt).truncatingRemainder(dividingBy: 360)
            return angle
        }
        // 停止後順著旋轉方向平滑減速對齊到下一個對稱正位（Gemini 四角星每 90° 即完全豎直正位，其餘對齊 360°）
        let period: Double = brand == .antigravity ? 90.0 : 360.0
        let norm = ((angle.truncatingRemainder(dividingBy: period)) + period).truncatingRemainder(dividingBy: period)
        let remaining = reverse ? norm : (norm == 0 ? 0 : period - norm)
        if remaining <= 0.4 {
            angle = 0
            return 0
        }
        let settleSpeed = max(55.0, min(speedDegPerSec * 1.4, remaining * 5.0))
        let delta = min(remaining, settleSpeed * dt)
        let next = norm + dir * delta
        if (reverse && next <= 0.4) || (!reverse && next >= period - 0.4) {
            angle = 0
            return 0
        }
        angle = next
        return angle
    }
}

struct SpinningAgentIcon: View {
    let brand: AgentBrand
    let size: CGFloat
    var spinning: Bool = false
    var reverse: Bool = false
    var phase: String = "idle"
    var badge: WingBadge = .none
    var usePhaseColor: Bool = false
    @State private var tracker = SpinTracker()
    @State private var settling = false

    enum WingBadge: Equatable {
        case none
        case done       // 任務剛完成（綠色小點）
        case warning    // 用量預警或錯誤（橙紅小點）
    }

    private var tint: Color? {
        if phase == "done" && usePhaseColor {
            return Color(.sRGB, red: 0.45, green: 0.83, blue: 0.55, opacity: 1)
        }
        if phase == "error" || phase == "limit" {
            return Color(.sRGB, red: 0.96, green: 0.36, blue: 0.36, opacity: 1)
        }
        return nil
    }

    var body: some View {
        // 參考 agent-island.dev：3.8s 轉一圈（約 95°/s），越忙稍微加快
        let baseSpeed = 95.0 + 55.0 * orbEnergy
        let animating = spinning || settling
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !animating)) { ctx in
            let deg = animating
                ? tracker.step(now: ctx.date.timeIntervalSinceReferenceDate,
                               spinning: spinning, speedDegPerSec: baseSpeed, reverse: reverse, brand: brand)
                : 0
            ZStack(alignment: .bottomTrailing) {
                AgentMarkView(brand: brand, size: size, tintOverride: tint)
                    .rotationEffect(.degrees(deg))
                    .shadow(color: (tint ?? brand.color).opacity(spinning ? 0.55 : 0.2), radius: spinning ? 4 : 1.5)
                if badge != .none {
                    Circle()
                        .fill(badge == .done
                              ? Color(.sRGB, red: 0.24, green: 0.84, blue: 0.55, opacity: 1)
                              : Color(.sRGB, red: 0.96, green: 0.65, blue: 0.14, opacity: 1))
                        .frame(width: max(5, size * 0.30), height: max(5, size * 0.30))
                        .overlay(Circle().stroke(Color.black, lineWidth: 1.2))
                        .offset(x: 1.5, y: 1.5)
                }
            }
            .onChange(of: deg == 0 && !spinning) { _, settled in
                if settled && settling { settling = false }
            }
        }
        .frame(width: size, height: size)
        .onChange(of: spinning) { _, now in
            tracker.lastTime = Date.timeIntervalSinceReferenceDate
            if !now { settling = tracker.isSettling(period: brand == .antigravity ? 90.0 : 360.0) }
        }
    }
}

// MARK: - 用量與任務提醒資料模型

struct UsageWindow: Codable, Equatable, Identifiable {
    var id: String
    var titleZh: String
    var titleEn: String
    var usedPercent: Double         // 0～100
    var resetsAt: Date?             // 重置時間
    var tokens: Int = 0             // 視窗內累計 token（沒有官方百分比時輔助參考）
    var isEstimated: Bool = false   // 是否依本機 token 預算估算百分比
    var quotaGroup: String? = nil

    var title: String { L(titleZh, titleEn) }
    var percentText: String { "\(Int(usedPercent.rounded()))%" }
    // 舊的額度快取已保存週視窗的英文名稱；Codex 的 primary / secondary ID 不代表週期。
    var isWeekly: Bool { titleEn == "Weekly" }

    var resetCompact: String {
        guard let r = resetsAt else { return "" }
        let sec = max(0, r.timeIntervalSinceNow)
        if sec <= 0 { return "" }
        if sec >= 86400 {
            let d = Int((sec / 86400).rounded(.up))
            return "\(d)d"
        }
        if sec >= 3600 {
            let h = Int((sec / 3600).rounded(.up))
            return "\(h)h"
        }
        let m = max(1, Int((sec / 60).rounded(.up)))
        return "\(m)m"
    }

    var resetFull: String {
        let c = resetCompact
        if !c.isEmpty {
            return isEstimated ? L("估算 · \(c) 後移出", "Estimate · Ages out in \(c)")
                : L("\(c) 後重置", "Resets in \(c)")
        }
        if isEstimated { return L("本機用量估算", "Local usage estimate") }
        if resetsAt != nil { return L("已重置 · 等待同步", "Reset · Syncing") }
        return L("無重置時間", "Reset time unavailable")
    }
}

enum AntigravityQuotaSource: String, Codable {
    case desktop, cli
}

struct ProviderSnapshot: Equatable, Identifiable {
    var brand: AgentBrand
    var available: Bool = false
    var planTag: String = ""            // 例如 "MAX"、"PRO"、"LOCAL"
    var windows: [UsageWindow] = []     // 5 小時、週視窗
    var activeTasks: Int = 0            // 正在執行的任務數
    var activePhase: String = "idle"
    var unreadDone: String? = nil       // 剛在背景完成的任務摘要（使用者還沒查看）
    var hasError: Bool = false
    var lastActivity: Date = .distantPast
    var quotaUpdatedAt: Date?
    var quotaRefreshFailed = false
    var antigravityQuotaSource: AntigravityQuotaSource?

    var quotaSource: String {
        switch brand {
        case .claude: return L("Claude Code 本機估算", "Claude Code local estimate")
        case .codex: return L("Codex 本機額度紀錄", "Codex local quota log")
        case .antigravity:
            switch antigravityQuotaSource {
            case .desktop: return L("Antigravity 桌面版", "Antigravity Desktop")
            case .cli: return L("Antigravity 官方 CLI", "Official Antigravity CLI")
            case nil: return L("Antigravity 額度來源尚未確認", "Antigravity quota source not yet available")
            }
        }
    }

    var quotaUpdatedText: String {
        guard let quotaUpdatedAt else { return L("尚無額度更新", "No quota update yet") }
        let date = quotaUpdatedAt.formatted(date: .abbreviated, time: .shortened)
        return L("上次更新 \(date)", "Last updated \(date)")
    }

    var quotaStatus: String? {
        if quotaRefreshFailed {
            return windows.isEmpty ? L("額度讀取失敗", "Could not read quota")
                : L("刷新失敗，顯示上次資料", "Refresh failed. Showing previous data.")
        }
        return windows.isEmpty ? L("額度暫不可用", "Quota unavailable") : nil
    }

    var id: String { brand.rawValue }
    var isWorking: Bool { activeTasks > 0 }
    var quotaGroups: [String] {
        var groups: [String] = []
        for window in windows {
            if let group = window.quotaGroup, !groups.contains(group) { groups.append(group) }
        }
        return groups
    }

    // 劉海側翼顯示的主視窗：Antigravity 固定展示 Gemini 模型的使用量（優先 5 小時視窗，其次最緊迫的 Gemini 視窗）
    private var headlineWindow: UsageWindow? {
        if brand == .antigravity {
            let gemini = windows.filter { $0.id.hasPrefix("gemini-") || $0.quotaGroup == "Gemini" }
            if let g5h = gemini.first(where: { $0.id == "gemini-5h" }) { return g5h }
            if let bestGemini = gemini.max(by: { $0.usedPercent < $1.usedPercent }) { return bestGemini }
        }
        return windows.max(by: { $0.usedPercent < $1.usedPercent }) ?? windows.first
    }

    var compactWindows: [UsageWindow] {
        guard let headline = headlineWindow else { return [] }
        guard let other = windows.first(where: {
            $0.quotaGroup == headline.quotaGroup && $0.isWeekly != headline.isWeekly
        }) else { return [headline] }
        return headline.isWeekly ? [other, headline] : [headline, other]
    }
}

private let quotaCachePath = islandDataDir + "/quota-cache.json"

private struct PersistedQuotaCache: Codable {
    struct Entry: Codable {
        var available: Bool
        var planTag: String
        var windows: [UsageWindow]
        var lastActivity: Date
        var quotaUpdatedAt: Date?
    }
    var providers: [String: Entry] = [:]
    var antigravityQuota: AntigravityPersisted?

    struct AntigravityPersisted: Codable {
        var plan: String
        var buckets: [String: AntigravityBucketPersisted]
        var received: Date
        var source: AntigravityQuotaSource?
    }
    struct AntigravityBucketPersisted: Codable {
        var remainingFraction: Double
        var resetTime: String?
    }
}

// MARK: - UsageMonitor（讀 Codex rate_limits、Claude 會話統計與 Antigravity 額度）

final class UsageMonitor: ObservableObject {
    static let shared = UsageMonitor()

    @Published var providers: [AgentBrand: ProviderSnapshot] = [
        .claude: ProviderSnapshot(brand: .claude),
        .codex: ProviderSnapshot(brand: .codex),
        .antigravity: ProviderSnapshot(brand: .antigravity),
    ]

    private var scanTimer: Timer?
    private let queue = DispatchQueue(label: "agent-island.usage", qos: .utility)
    private var scanning = false
    private var refreshingAntigravity = false
    private var manualScanPending = false
    private var manualAntigravityPending = false
    private var lastDiskScan = Date.distantPast
    // 只有使用者手動點擊「立即刷新」時才顯示刷新狀態，背景定時／日誌觸發的靜默掃描不閃動按鈕
    @Published private(set) var isRefreshingQuota = false
    private var lastAntigravityQuotaAttempt = Date.distantPast
    private var lastAntigravityDesktopPID: pid_t?
    private var antigravityQuota: (snapshot: AntigravityQuota, received: Date, source: AntigravityQuotaSource)?
    private var antigravityRefreshFailed = false
    private var unreadSummaries: [AgentBrand: String] = [:]
    private var seenPhases: [String: String] = [:]

    // 沒有官方百分比欄位時，用可理解的預設視窗參考上限（5 小時 2M tokens、7 天 20M tokens）換算刻度條
    private let est5hBudget = 2_000_000.0
    private let est7dBudget = 20_000_000.0

    func start() {
        loadQuotaCache()
        refreshFromDisk()
        let t = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshFromDisk()
        }
        t.tolerance = 5.0
        scanTimer = t
    }

    private func loadQuotaCache() {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: quotaCachePath)),
              let cache = try? JSONDecoder().decode(PersistedQuotaCache.self, from: data) else { return }
        let now = Date()
        if let ag = cache.antigravityQuota {
            let mapped = Dictionary(uniqueKeysWithValues: ag.buckets.map {
                ($0.key, AntigravityQuota.Bucket(remainingFraction: $0.value.remainingFraction, resetTime: $0.value.resetTime))
            })
            let quota = AntigravityQuota(plan: Self.normalizePlanTag(ag.plan), buckets: mapped)
            let validWindows = quota.windows(at: now)
            if !validWindows.isEmpty {
                antigravityQuota = (quota, ag.received, ag.source ?? .cli)
            }
        }
        for brand in AgentBrand.allCases {
            guard let entry = cache.providers[brand.rawValue] else { continue }
            var snap = providers[brand] ?? ProviderSnapshot(brand: brand)
            let normalizedWindows: [UsageWindow] = entry.windows.map { w in
                if let r = w.resetsAt, r <= now {
                    var copy = w
                    copy.usedPercent = 0
                    return copy
                }
                return w
            }
            if brand == .antigravity, let ag = antigravityQuota {
                snap.available = true
                snap.planTag = Self.normalizePlanTag(ag.snapshot.plan.isEmpty ? entry.planTag : ag.snapshot.plan)
                snap.windows = ag.snapshot.windows(at: now)
                snap.quotaUpdatedAt = ag.received
                snap.antigravityQuotaSource = ag.source
            } else if !normalizedWindows.isEmpty || entry.available {
                snap.available = entry.available
                snap.planTag = Self.normalizePlanTag(entry.planTag)
                snap.windows = normalizedWindows
                snap.quotaUpdatedAt = entry.quotaUpdatedAt
                if brand == .antigravity && !normalizedWindows.isEmpty { snap.antigravityQuotaSource = .cli }
            }
            snap.lastActivity = max(snap.lastActivity, entry.lastActivity)
            providers[brand] = snap
        }
    }

    private func saveQuotaCache() {
        var cache = PersistedQuotaCache()
        for brand in AgentBrand.allCases {
            guard let s = providers[brand] else { continue }
            cache.providers[brand.rawValue] = PersistedQuotaCache.Entry(
                available: s.available, planTag: s.planTag, windows: s.windows,
                lastActivity: s.lastActivity, quotaUpdatedAt: s.quotaUpdatedAt
            )
        }
        if let ag = antigravityQuota {
            let buckets = Dictionary(uniqueKeysWithValues: ag.snapshot.buckets.map {
                ($0.key, PersistedQuotaCache.AntigravityBucketPersisted(
                    remainingFraction: $0.value.remainingFraction, resetTime: $0.value.resetTime))
            })
            cache.antigravityQuota = PersistedQuotaCache.AntigravityPersisted(
                plan: ag.snapshot.plan, buckets: buckets, received: ag.received, source: ag.source
            )
        }
        if let data = try? JSONEncoder().encode(cache) {
            try? FileManager.default.createDirectory(atPath: islandDataDir, withIntermediateDirectories: true)
            try? data.write(to: URL(fileURLWithPath: quotaCachePath), options: .atomic)
        }
    }

    private static func normalizePlanTag(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let upper = trimmed.uppercased()
        for tag in ["ULTRA", "MAX", "PRO", "PLUS", "TEAM", "ENTERPRISE", "FREE"] where upper.contains(tag) {
            return tag
        }
        return upper
    }

    // 每次 StateModel.tick（0.15s）同步即時任務狀態：誰在跑、誰剛完成、誰出錯
    func syncLiveSessions(trackers: [String: SessionTracker], hoveredOrExpanded: Bool) {
        var counts: [AgentBrand: Int] = [:]
        var phases: [AgentBrand: String] = [:]
        var errors: [AgentBrand: Bool] = [:]
        var latestTs: [AgentBrand: Date] = [:]

        for (id, t) in trackers {
            let brand = AgentBrand.detect(id: id, title: t.state.title)
            let p = t.state.phase
            if t.state.ts > 0 {
                let d = Date(timeIntervalSince1970: t.state.ts)
                if d > (latestTs[brand] ?? .distantPast) { latestTs[brand] = d }
            }

            let prev = seenPhases[id]
            seenPhases[id] = p
            // 任務從工作中變成 done：記下「待查看提醒」，就算展開卡片 5 秒後縮回劉海，劉海翼仍亮綠點提醒使用者
            if p == "done", let prev, !finishPhases.contains(prev) {
                let summary = t.state.detail.isEmpty ? (t.state.title.isEmpty ? L("任務已完成", "Task finished") : t.state.title) : t.state.detail
                if !hoveredOrExpanded {
                    unreadSummaries[brand] = summary
                }
            }

            if t.expanded && !finishPhases.contains(p) && p != "idle" {
                counts[brand, default: 0] += 1
                phases[brand] = p
                // 同一個 Agent 開始新任務時，自動收掉上一次的完成綠點
                unreadSummaries.removeValue(forKey: brand)
            }
            if t.expanded && (p == "error" || p == "limit") {
                errors[brand] = true
            }
        }
        if seenPhases.count > trackers.count {
            seenPhases = seenPhases.filter { trackers[$0.key] != nil }
        }

        for brand in AgentBrand.allCases {
            guard var snap = providers[brand] else { continue }
            let newCount = counts[brand] ?? 0
            let newPhase = phases[brand] ?? "idle"
            let newErr = errors[brand] ?? false
            let unread = unreadSummaries[brand]
            let act = max(snap.lastActivity, latestTs[brand] ?? .distantPast)
            let avail = snap.available || newCount > 0 || unread != nil || latestTs[brand] != nil
            if snap.activeTasks != newCount || snap.activePhase != newPhase
                || snap.hasError != newErr || snap.unreadDone != unread
                || snap.available != avail {
                snap.activeTasks = newCount
                snap.activePhase = newPhase
                snap.hasError = newErr
                snap.unreadDone = unread
                snap.available = avail
                snap.lastActivity = act
                providers[brand] = snap
            }
        }
    }

    func acknowledgeReminders() {
        guard !unreadSummaries.isEmpty else { return }
        unreadSummaries.removeAll()
        for brand in AgentBrand.allCases {
            if var s = providers[brand], s.unreadDone != nil {
                s.unreadDone = nil
                providers[brand] = s
            }
        }
    }

    // 挑出劉海左右兩翼要顯示的兩個 Agent（優先顯示執行中、有錯誤或待查看提醒的工具）
    func isConnectedAndVisible(_ brand: AgentBrand, tuning: Tuning) -> Bool {
        guard tuning.shows(brand) else { return false }
        switch brand {
        case .claude:
            let st = ClaudeCodeLink.status()
            return st == .connected || st == .outdated
        case .codex:
            return CodexWatcher.available
        case .antigravity:
            let st = AntigravityLink.fastStatus()
            return st == .connected || st == .outdated
        }
    }

    var wingPair: (left: ProviderSnapshot?, right: ProviderSnapshot?) {
        selectedPair(using: appTuning.t)
    }

    func selectedPair(using tuning: Tuning, now: Date = Date()) -> (left: ProviderSnapshot?, right: ProviderSnapshot?) {
        let selection = tuning.toolSelection
        if selection != .automatic {
            let fixed = selection.tools.filter { isConnectedAndVisible($0, tuning: tuning) }.compactMap { providers[$0] }
            if fixed.count == 1, fixed.first?.brand == .codex { return (nil, fixed.first) }
            return (fixed.first, fixed.dropFirst().first)
        }
        let ordered = AgentBrand.allCases
            .filter { isConnectedAndVisible($0, tuning: tuning) }
            .compactMap { providers[$0] }.filter(\.available).sorted { a, b in
            func score(_ s: ProviderSnapshot) -> Double {
                var v = 0.0
                if s.isWorking { v += 1_000_000 }
                if s.hasError { v += 500_000 }
                if s.unreadDone != nil { v += 250_000 }
                if !s.windows.isEmpty { v += 50_000 }
                if s.available { v += 10_000 }
                v += max(0, 1000 - now.timeIntervalSince(s.lastActivity) / 3600)
                return v
            }
            let aScore = score(a), bScore = score(b)
            return aScore == bScore ? a.id < b.id : aScore > bScore
        }
        // 保持品牌左右習慣：Claude / Antigravity 優先放左邊，Codex 優先放右邊
        let first = ordered.first, second = ordered.dropFirst().first
        return first?.brand == .codex ? (second, first) : (first, second)
    }

    var displayedProviders: [ProviderSnapshot] {
        let pair = wingPair
        return [pair.left, pair.right].compactMap { $0 }
    }

    var anyUnreadDone: String? {
        for provider in displayedProviders {
            if let s = provider.unreadDone { return "\(provider.brand.name)：\(s)" }
        }
        return nil
    }
    func anyWarning(threshold: Double) -> Bool {
        displayedProviders.contains { s in
            s.hasError || s.windows.contains { $0.usedPercent >= threshold }
        }
    }

    // MARK: - 背景掃描本機檔案

    private func updateManualRefreshState() {
        let active = manualScanPending || manualAntigravityPending
        if isRefreshingQuota != active { isRefreshingQuota = active }
    }

    func refreshFromDisk(force: Bool = false) {
        let now = Date()
        if force {
            manualScanPending = true
            updateManualRefreshState()
        }
        refreshAntigravityQuota(force: force)
        guard !scanning else {
            if force { updateManualRefreshState() }
            return
        }
        // 非手動刷新時節流：避免 Codex 執行期間每秒寫日誌重複觸發磁碟掃描
        if !force && now.timeIntervalSince(lastDiskScan) < 10 { return }
        lastDiskScan = now
        scanning = true
        queue.async { [weak self] in
            guard let self else { return }
            let scanTime = Date()
            let codexRes = Self.scanCodex(now: scanTime)
            let claudeRes = Self.scanClaude(now: scanTime, b5h: self.est5hBudget, b7d: self.est7dBudget)

            DispatchQueue.main.async {
                self.scanning = false
                self.manualScanPending = false
                self.updateManualRefreshState()
                self.merge(codexRes, for: .codex)
                self.merge(claudeRes, for: .claude)
            }
        }
    }

    private func merge(_ scanned: ScannedProvider, for brand: AgentBrand) {
        var cur = providers[brand] ?? ProviderSnapshot(brand: brand)
        cur.available = scanned.available || cur.activeTasks > 0 || cur.unreadDone != nil
        let normalizedPlan = Self.normalizePlanTag(scanned.planTag)
        let quotaSourceChanged = scanned.antigravityQuotaSource.map { $0 != cur.antigravityQuotaSource } ?? false
        if !normalizedPlan.isEmpty || quotaSourceChanged { cur.planTag = normalizedPlan }
        if !scanned.windows.isEmpty || cur.windows.isEmpty {
            cur.windows = scanned.windows
        }
        cur.quotaUpdatedAt = scanned.quotaUpdatedAt ?? cur.quotaUpdatedAt
        cur.quotaRefreshFailed = scanned.quotaRefreshFailed
        cur.antigravityQuotaSource = scanned.antigravityQuotaSource ?? cur.antigravityQuotaSource
        cur.lastActivity = max(cur.lastActivity, scanned.lastActivity)
        if providers[brand] != cur {
            providers[brand] = cur
            saveQuotaCache()
        }
    }

    private struct ScannedProvider {
        var available: Bool
        var planTag: String
        var windows: [UsageWindow]
        var lastActivity: Date
        var quotaUpdatedAt: Date? = nil
        var quotaRefreshFailed = false
        var antigravityQuotaSource: AntigravityQuotaSource? = nil
    }

    private struct CodexCachedFile {
        let mod: Date
        let size: Int
        let snapshot: ScannedProvider?
    }
    private static var codexScanCache: [String: CodexCachedFile] = [:]

    private struct ClaudeCachedRecord {
        let ts: Date
        let tokens: Int
        let isRateLimit: Bool
    }
    private struct ClaudeCachedFile {
        let mod: Date
        let size: Int
        let records: [ClaudeCachedRecord]
    }
    private static var claudeScanCache: [String: ClaudeCachedFile] = [:]

    // 1. Codex：直接讀 rollout-*.jsonl 裡最新的 token_count.rate_limits（官方百分比＋重置時間，未變動檔案直接走快取）
    private static func scanCodex(now: Date) -> ScannedProvider {
        let root = NSHomeDirectory() + "/.codex/sessions"
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
        guard fm.fileExists(atPath: root),
              let e = fm.enumerator(at: URL(fileURLWithPath: root),
                                    includingPropertiesForKeys: Array(keys),
                                    options: [.skipsHiddenFiles]) else {
            codexScanCache.removeAll()
            return ScannedProvider(available: false, planTag: "", windows: [], lastActivity: .distantPast)
        }
        var recent: [(path: String, mod: Date, size: Int)] = []
        for case let url as URL in e {
            let name = url.lastPathComponent
            guard name.hasPrefix("rollout-"), name.hasSuffix(".jsonl"),
                  let vals = try? url.resourceValues(forKeys: keys),
                  vals.isRegularFile == true,
                  let mod = vals.contentModificationDate,
                  let size = vals.fileSize,
                  now.timeIntervalSince(mod) < 7 * 86400 else { continue }
            recent.append((url.path, mod, size))
        }
        recent.sort { $0.mod > $1.mod }
        let latestAct = recent.first?.mod ?? .distantPast

        let iso = ISO8601DateFormatter()
        var nextCache: [String: CodexCachedFile] = [:]
        var newest: ScannedProvider?
        for item in recent.prefix(6) {
            let fileSnapshot: ScannedProvider?
            if let cached = codexScanCache[item.path], cached.mod == item.mod, cached.size == item.size {
                fileSnapshot = cached.snapshot
                nextCache[item.path] = cached
            } else {
                var parsed: ScannedProvider? = nil
                if let fh = FileHandle(forReadingAtPath: item.path) {
                    defer { try? fh.close() }
                    if let size = try? fh.seekToEnd() {
                        try? fh.seek(toOffset: size > 180_000 ? size - 180_000 : 0)
                        if let data = try? fh.readToEnd() {
                            for line in String(decoding: data, as: UTF8.self).split(separator: "\n").reversed() {
                                guard line.contains("\"rate_limits\""),
                                      let d = line.data(using: .utf8),
                                      let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                                      let payload = obj["payload"] as? [String: Any],
                                      let rl = payload["rate_limits"] as? [String: Any] else { continue }
                                let planRaw = (rl["plan_type"] as? String ?? "").uppercased()
                                let plan = planRaw == "PROLITE" ? "PRO" : planRaw
                                let totalTok = (((payload["info"] as? [String: Any])?["total_token_usage"] as? [String: Any])?["total_tokens"] as? Int) ?? 0
                                var wins: [(minutes: Int, window: UsageWindow)] = []
                                for key in ["primary", "secondary"] {
                                    guard let w = rl[key] as? [String: Any],
                                          let pct = (w["used_percent"] as? Double) ?? (w["used_percent"] as? Int).map(Double.init) else { continue }
                                    let mins = w["window_minutes"] as? Int ?? 10080
                                    let resetTs = (w["resets_at"] as? Double) ?? (w["resets_at"] as? Int).map(Double.init)
                                    let resetDate = resetTs.map { Date(timeIntervalSince1970: $0) }
                                    let isShort = mins <= 360
                                    wins.append((mins, UsageWindow(
                                        id: "codex-\(key)",
                                        titleZh: isShort ? "5小時" : "週",
                                        titleEn: isShort ? "5h window" : "Weekly",
                                        usedPercent: min(100, max(0, pct)),
                                        resetsAt: resetDate,
                                        tokens: totalTok,
                                        isEstimated: false
                                    )))
                                }
                                if !wins.isEmpty {
                                    let timestamp = obj["timestamp"] as? String ?? ""
                                    let recorded = isoFrac.date(from: timestamp) ?? iso.date(from: timestamp) ?? item.mod
                                    parsed = ScannedProvider(available: true, planTag: plan,
                                                             windows: wins.sorted { $0.minutes < $1.minutes }.map(\.window),
                                                             lastActivity: item.mod, quotaUpdatedAt: recorded)
                                    break
                                }
                            }
                        }
                    }
                }
                fileSnapshot = parsed
                nextCache[item.path] = CodexCachedFile(mod: item.mod, size: item.size, snapshot: parsed)
            }
            if var snap = fileSnapshot {
                snap.lastActivity = latestAct
                // 若日誌裡的重置時間已過而使用者尚未開啟新會話，自動將已過期視窗歸零顯示 0%
                snap.windows = snap.windows.map { w in
                    if let r = w.resetsAt, r <= now {
                        var copy = w
                        copy.usedPercent = 0
                        return copy
                    }
                    return w
                }
                if (snap.quotaUpdatedAt ?? .distantPast) > (newest?.quotaUpdatedAt ?? .distantPast) {
                    newest = snap
                }
            }
        }
        codexScanCache = nextCache
        return newest ?? ScannedProvider(available: true, planTag: "", windows: [], lastActivity: latestAct)
    }

    // 2. Claude Code：統計 ~/.claude/projects 內最近 5 小時與 7 天的本機對話用量（依 mtime+size 快取已解析紀錄）
    private static func scanClaude(now: Date, b5h: Double, b7d: Double) -> ScannedProvider {
        let root = NSHomeDirectory() + "/.claude"
        let fm = FileManager.default
        let projRoot = root + "/projects"
        guard fm.fileExists(atPath: projRoot) else {
            claudeScanCache.removeAll()
            return ScannedProvider(available: false, planTag: "", windows: [], lastActivity: .distantPast)
        }
        var tok5h = 0, tok7d = 0
        var earliest5h: Date? = nil
        var latestAct: Date = .distantPast
        var hitLimit5h = false
        var foundUsage = false
        var nextCache: [String: ClaudeCachedFile] = [:]
        let plainISO = ISO8601DateFormatter()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]

        if let e = fm.enumerator(at: URL(fileURLWithPath: projRoot),
                                 includingPropertiesForKeys: Array(keys),
                                 options: [.skipsHiddenFiles]) {
            for case let url as URL in e where url.pathExtension == "jsonl" {
                guard let vals = try? url.resourceValues(forKeys: keys),
                      vals.isRegularFile == true,
                      let mod = vals.contentModificationDate,
                      let size = vals.fileSize,
                      now.timeIntervalSince(mod) < 7 * 86400 else { continue }
                if mod > latestAct { latestAct = mod }

                let records: [ClaudeCachedRecord]
                if let cached = claudeScanCache[url.path], cached.mod == mod, cached.size == size {
                    records = cached.records
                    nextCache[url.path] = cached
                } else {
                    var parsed: [ClaudeCachedRecord] = []
                    if let fh = FileHandle(forReadingAtPath: url.path) {
                        defer { try? fh.close() }
                        if let endOffset = try? fh.seekToEnd() {
                            try? fh.seek(toOffset: endOffset > 500_000 ? endOffset - 500_000 : 0)
                            if let data = try? fh.readToEnd() {
                                for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
                                    guard line.contains("\"assistant\""),
                                          let d = line.data(using: .utf8),
                                          let rec = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                                          rec["type"] as? String == "assistant" else { continue }
                                    let rawTs = rec["timestamp"] as? String ?? ""
                                    let ts = isoFrac.date(from: rawTs) ?? plainISO.date(from: rawTs) ?? mod
                                    let isLimit = (rec["isApiErrorMessage"] as? Bool == true) && (rec["error"] as? String == "rate_limit")
                                    let u = (rec["message"] as? [String: Any])?["usage"] as? [String: Any] ?? [:]
                                    guard !u.isEmpty || isLimit else { continue }
                                    // 計入輸出與新建快取／輸入（快取命中權重折算 10%，避免單次大 context 把估算灌爆）
                                    let t = u.isEmpty ? 0 : (
                                        (u["output_tokens"] as? Int ?? 0) * 4
                                            + (u["input_tokens"] as? Int ?? 0)
                                            + (u["cache_creation_input_tokens"] as? Int ?? 0) / 2
                                            + (u["cache_read_input_tokens"] as? Int ?? 0) / 10
                                    )
                                    parsed.append(ClaudeCachedRecord(ts: ts, tokens: t, isRateLimit: isLimit))
                                }
                            }
                        }
                    }
                    records = parsed
                    nextCache[url.path] = ClaudeCachedFile(mod: mod, size: size, records: parsed)
                }

                for r in records {
                    let age = now.timeIntervalSince(r.ts)
                    guard age < 7 * 86400 else { continue }
                    if r.isRateLimit, age < 5 * 3600 {
                        hitLimit5h = true
                    }
                    guard r.tokens > 0 else { continue }
                    foundUsage = true
                    tok7d += r.tokens
                    if age < 5 * 3600 {
                        tok5h += r.tokens
                        if earliest5h == nil || r.ts < earliest5h! { earliest5h = r.ts }
                    }
                }
            }
        }
        claudeScanCache = nextCache
        let reset5h = earliest5h.map { $0.addingTimeInterval(5 * 3600) }
        let p5 = hitLimit5h ? 100 : min(99, (Double(tok5h) / b5h * 100).rounded())
        let p7 = min(99, (Double(tok7d) / b7d * 100).rounded())
        // 即使最近 5 小時或 7 天沒有對話紀錄，只要已安裝 ~/.claude/projects 就穩定保留 0% 的雙視窗，不會突然消失變成空白
        return ScannedProvider(
            available: true,
            planTag: "",
            windows: [
                UsageWindow(id: "claude-5h", titleZh: "5小時", titleEn: "5h window",
                            usedPercent: p5, resetsAt: reset5h, tokens: tok5h, isEstimated: true),
                UsageWindow(id: "claude-7d", titleZh: "週", titleEn: "Weekly",
                            usedPercent: p7, resetsAt: nil, tokens: tok7d, isEstimated: true),
            ],
            lastActivity: latestAct,
            quotaUpdatedAt: foundUsage || hitLimit5h ? now : (latestAct == .distantPast ? now : latestAct)
        )
    }

    // The desktop snapshot and CLI status line use the same quota bucket IDs.
    private struct AntigravityQuota: Decodable {
        struct Bucket: Decodable {
            let remainingFraction: Double
            let resetTime: String?
        }

        let plan: String
        let buckets: [String: Bucket]

        func hasExpiredBucket(at now: Date) -> Bool {
            let formatter = ISO8601DateFormatter()
            return buckets.values.contains { bucket in
                guard let reset = bucket.resetTime.flatMap({ isoFrac.date(from: $0) ?? formatter.date(from: $0) }) else {
                    return false
                }
                return reset <= now
            }
        }

        func windows(at now: Date) -> [UsageWindow] {
            let formatter = ISO8601DateFormatter()
            return [("gemini", "Gemini"), ("3p", "Claude / GPT")].flatMap { key, group in
                [("5h", "5小時", "5h window"), ("weekly", "週", "Weekly")].compactMap { period, zh, en in
                    let id = "\(key)-\(period)"
                    guard let bucket = buckets[id], (0...1).contains(bucket.remainingFraction) else { return nil }
                    let reset = bucket.resetTime.flatMap { isoFrac.date(from: $0) ?? formatter.date(from: $0) }
                    // 剛跨過重置時間時保留該視窗並顯示 0%（同時觸發背景重抓新週期），不把視窗整塊隱藏
                    let expired = reset.map { $0 <= now } ?? false
                    let used = expired ? 0 : (1 - bucket.remainingFraction) * 100
                    return UsageWindow(id: id, titleZh: zh, titleEn: en,
                                       usedPercent: used,
                                       resetsAt: reset, quotaGroup: group)
                }
            }
        }
    }

    private func refreshAntigravityQuota(force: Bool) {
        let now = Date()
        let home = NSHomeDirectory()
        let desktopPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.google.antigravity")
            .first?.processIdentifier
        let desktopChanged = desktopPID != lastAntigravityDesktopPID
        let needsStartupFallback = desktopPID == nil && lastAntigravityQuotaAttempt == .distantPast
            && antigravityQuota?.source == .desktop
        let found = desktopPID != nil || ["antigravity", "antigravity-cli"].contains {
            FileManager.default.fileExists(atPath: "\(home)/.gemini/\($0)")
        }
        applyAntigravityQuota(available: found, now: now)
        let anyBucketReset = antigravityQuota?.snapshot.hasExpiredBucket(at: now) ?? false
        // 已有未過期快取時不臨時重抓（15 分鐘才在背景靜默更新一次；但只要任一視窗剛跨過重置時間或缺少訂閱標籤，立刻觸發重抓）
        let cacheFresh: Bool = {
            guard let ag = antigravityQuota,
                  !ag.snapshot.windows(at: now).isEmpty,
                  !ag.snapshot.plan.isEmpty,
                  !anyBucketReset else {
                return false
            }
            return now.timeIntervalSince(ag.received) < 900
        }()
        let cooldown: TimeInterval = anyBucketReset ? 20 : 120
        guard found, !refreshingAntigravity,
              force || desktopChanged || needsStartupFallback
                || (!cacheFresh && now.timeIntervalSince(lastAntigravityQuotaAttempt) >= cooldown)
        else { return }
        lastAntigravityQuotaAttempt = now
        lastAntigravityDesktopPID = desktopPID
        refreshingAntigravity = true
        if force {
            manualAntigravityPending = true
            updateManualRefreshState()
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = Self.fetchAntigravityQuota()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                defer {
                    self.refreshingAntigravity = false
                    self.manualAntigravityPending = false
                    self.updateManualRefreshState()
                }
                let received = Date()
                if let result {
                    let normalized = Self.normalizePlanTag(result.snapshot.plan)
                    let previous = self.antigravityQuota
                    let prevPlan = previous?.source == result.source ? previous?.snapshot.plan ?? "" : ""
                    let snapshot = AntigravityQuota(plan: normalized.isEmpty ? prevPlan : normalized,
                                                    buckets: result.snapshot.buckets)
                    self.antigravityQuota = (snapshot, received, result.source)
                    self.antigravityRefreshFailed = false
                    self.saveQuotaCache()
                } else {
                    self.antigravityRefreshFailed = true
                }
                self.applyAntigravityQuota(available: true, now: received)
            }
        }
    }

    private func applyAntigravityQuota(available: Bool, now: Date) {
        // 只要視窗還沒到重置時間就繼續使用本機快取，不在幾分鐘後清空重轉圈
        let current = antigravityQuota.flatMap { entry -> AntigravityQuota? in
            guard available else { return nil }
            return entry.snapshot.windows(at: now).isEmpty ? nil : entry.snapshot
        }
        merge(ScannedProvider(available: available, planTag: current?.plan ?? "",
                              windows: current?.windows(at: now) ?? [], lastActivity: .distantPast,
                              quotaUpdatedAt: antigravityQuota?.received,
                              quotaRefreshFailed: available && antigravityRefreshFailed,
                              antigravityQuotaSource: antigravityQuota?.source),
              for: .antigravity)
    }

    private static func fetchAntigravityQuota() -> (snapshot: AntigravityQuota, source: AntigravityQuotaSource)? {
        guard let script = Bundle.main.url(forResource: "antigravity_quota", withExtension: "py", subdirectory: "hook") else {
            return nil
        }
        if let desktop = readAntigravityQuota(script, arguments: ["desktop"]) { return (desktop, .desktop) }
        let home = NSHomeDirectory()
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let candidates = ["\(home)/.local/bin/agy", "\(home)/.gemini/antigravity-cli/bin/agy",
                          "/opt/homebrew/bin/agy", "/usr/local/bin/agy"]
            + path.split(separator: ":").filter { $0.hasPrefix("/") }.map { "\($0)/agy" }
        guard let agy = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { return nil }
        return readAntigravityQuota(script, arguments: ["fetch", agy]).map { ($0, .cli) }
    }

    private static func readAntigravityQuota(_ script: URL, arguments: [String]) -> AntigravityQuota? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [script.path] + arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let snapshot = try? decoder.decode(AntigravityQuota.self, from: data),
              !snapshot.windows(at: Date()).isEmpty else { return nil }
        return snapshot
    }
}

// MARK: - 劉海常駐側翼視圖（Compact Notch Wings，參考 agent-island.dev/zh/#features）

struct NotchWingPill: View {
    private static let iconSize: CGFloat = 15.5
    private static let iconSpacing: CGFloat = 5.5
    private static let windowSpacing: CGFloat = 8
    private static let labelSpacing: CGFloat = 2
    private static let labelInset: CGFloat = 5
    private static let fontSize: CGFloat = 11

    let snap: ProviderSnapshot
    let isLeft: Bool
    let showText: Bool
    let showDoneBadge: Bool
    let warnThreshold: Double

    private var badge: SpinningAgentIcon.WingBadge {
        if showDoneBadge && snap.unreadDone != nil && !snap.isWorking { return .done }
        return .none
    }

    static func contentWidth(for snapshot: ProviderSnapshot?) -> CGFloat {
        guard let snapshot else { return 0 }
        let windows = snapshot.compactWindows
        guard !windows.isEmpty else { return iconSize }
        var width = iconSize + iconSpacing + 2 * labelInset + CGFloat(windows.count - 1) * windowSpacing
        for window in windows {
            width += textWidth(window.percentText, size: fontSize, weight: .semibold, rounded: true)
            let reset = window.resetCompact
            if !reset.isEmpty {
                width += textWidth(reset, size: fontSize, weight: .semibold, rounded: true)
                    + textWidth("·", size: fontSize, weight: .semibold, rounded: true) + 2 * labelSpacing
            }
        }
        return width
    }

    var body: some View {
        let windows = showText ? snap.compactWindows : []

        return HStack(spacing: Self.iconSpacing) {
            if isLeft { icon }
            if !windows.isEmpty {
                HStack(spacing: Self.windowSpacing) {
                    ForEach(isLeft ? windows : Array(windows.reversed())) { window in
                        wingLabel(window)
                            .opacity(window.isWeekly && windows.count > 1 ? 0.6 : 1)
                    }
                }
                .padding(.horizontal, Self.labelInset)
                .padding(.vertical, 2)
                .background(.white.opacity(0.07), in: Capsule())
                // 從靠圖示那一側長出來：縮放＋淡入＋去模糊
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.4, anchor: isLeft ? .leading : .trailing)
                        .combined(with: .opacity).combined(with: .blurOut(4)),
                    removal: .scale(scale: 0.6, anchor: isLeft ? .leading : .trailing)
                        .combined(with: .opacity)
                        .animation(.easeIn(duration: 0.12))))
            }
            if !isLeft { icon }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(snap.brand.name)
        .accessibilityValue(windows.map { "\($0.title) \($0.percentText), \($0.resetFull)" }.joined(separator: " · "))
    }

    private var icon: some View {
        SpinningAgentIcon(brand: snap.brand, size: Self.iconSize,
                          spinning: snap.isWorking, reverse: !isLeft,
                          phase: snap.activePhase, badge: badge)
    }

    private func wingLabel(_ window: UsageWindow) -> some View {
        let warning = snap.hasError || window.usedPercent >= warnThreshold
        let color = warning ? Color(.sRGB, red: 0.96, green: 0.65, blue: 0.14, opacity: 1) : snap.brand.color
        let percent = Text(window.percentText).foregroundColor(color)
        let reset = window.resetCompact
        return HStack(spacing: Self.labelSpacing) {
            if isLeft { percent }
            if !reset.isEmpty {
                if isLeft { Text("·").foregroundColor(.white.opacity(0.36)) }
                Text(reset).foregroundColor(.white.opacity(0.72))
                if !isLeft { Text("·").foregroundColor(.white.opacity(0.36)) }
            }
            if !isLeft { percent }
        }
        .font(.system(size: Self.fontSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
    }
}

// 劉海底邊細光條：任務執行中泛藍青光、待查看完成泛綠光、用量預警／錯誤泛橙紅光
struct NotchEdgeGlow: View {
    enum Mode: Equatable {
        case off, working, doneUnread, warning
    }
    let mode: Mode

    private var color: Color {
        switch mode {
        case .off: return .clear
        case .working: return Color(.sRGB, red: 0.26, green: 0.78, blue: 0.92, opacity: 1)
        case .doneUnread: return Color(.sRGB, red: 0.24, green: 0.84, blue: 0.55, opacity: 1)
        case .warning: return Color(.sRGB, red: 0.96, green: 0.42, blue: 0.28, opacity: 1)
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: mode == .off)) { ctx in
            let pulse = mode == .off ? 0 : 0.62 + 0.38 * (0.5 + 0.5 * sin(ctx.date.timeIntervalSinceReferenceDate * 2.4))
            Capsule()
                .fill(LinearGradient(colors: [.clear, color.opacity(0.95 * pulse), .clear],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 2.2)
                .blur(radius: 2.2)
                .opacity(mode == .off ? 0 : 1)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 展開態「額度與任務看板」（參考 agent-island.dev/zh/#features「額度」分頁梳狀刻度條）

struct CombMeterView: View {
    let percent: Double
    let color: Color
    var warnThreshold: Double = 75
    var ticks: Int = 28

    private var activeColor: Color {
        if percent >= 90 { return Color(.sRGB, red: 0.96, green: 0.36, blue: 0.36, opacity: 1) }
        if percent >= warnThreshold { return Color(.sRGB, red: 0.96, green: 0.65, blue: 0.14, opacity: 1) }
        return color
    }

    var body: some View {
        let lit = Int((min(100, max(0, percent)) / 100.0 * Double(ticks)).rounded())
        HStack(spacing: 2.2) {
            ForEach(0..<ticks, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.4, style: .continuous)
                    .fill(i < lit ? activeColor : Color.white.opacity(0.11))
                    .frame(maxWidth: 4.2, minHeight: 14, maxHeight: 14)
            }
        }
        .frame(height: 14)
    }
}

struct UsageDashboardView: View {
    let providers: [ProviderSnapshot]
    let unreadSummary: String?
    let isRefreshing: Bool
    let warnThreshold: Double
    let onRefresh: () -> Void
    let onOpenSettings: () -> Void

    private func syncLabel(at now: Date, lastSynced: Date?) -> String {
        guard let synced = lastSynced else {
            return isRefreshing ? L("正在同步…", "Syncing…") : L("等待同步", "Waiting for sync")
        }
        let sec = max(0, Int(now.timeIntervalSince(synced)))
        if sec < 60 { return L("剛剛同步", "Synced just now") }
        let mins = sec / 60
        if mins < 60 { return L("已同步 \(mins) 分鐘前", "Synced \(mins)m ago") }
        let hours = mins / 60
        return L("已同步 \(hours) 小時前", "Synced \(hours)h ago")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let unreadSummary {
                Label(L("已完成 · ", "Finished · ") + unreadSummary, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
            }

            if providers.isEmpty {
                Text(L("等待 Agent 連線", "Waiting for agents"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            } else {
                let anyGrouped = providers.contains { !$0.quotaGroups.isEmpty }
                HStack(alignment: .top, spacing: 16) {
                    ForEach(providers) { provider in
                        providerColumn(provider, alignFirstGroupHeader: anyGrouped)
                    }
                }
            }

            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)

            HStack(spacing: 7) {
                Button(action: onOpenSettings) {
                    Label(L("設定", "Settings"), systemImage: "gearshape.fill")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.60))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NotificationCenter.default.post(name: openWeeklyReportNotification, object: nil)
                } label: {
                    Label(L("周報", "Weekly Report"), systemImage: "square.and.arrow.up")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)

                let lastSynced = providers.compactMap(\.quotaUpdatedAt).max()
                TimelineView(.periodic(from: .now, by: 30)) { ctx in
                    Button(action: onRefresh) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(red: 0.24, green: 0.84, blue: 0.55)
                                    .opacity(isRefreshing && lastSynced == nil ? 0.5 : 1))
                                .frame(width: 5.5, height: 5.5)
                            Text(syncLabel(at: ctx.date, lastSynced: lastSynced))
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.55))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isRefreshing)
                    .help(L("點擊立即重新同步", "Click to sync now"))
                }
            }
            .transaction { $0.animation = nil }
        }
    }

    private func providerColumn(_ provider: ProviderSnapshot, alignFirstGroupHeader: Bool = false) -> some View {
        let windows = Array(provider.windows.prefix(2))
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                AgentMarkView(brand: provider.brand, size: 13)
                Text(provider.brand.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.94))
                    .lineLimit(1)
                if !provider.planTag.isEmpty {
                    Text(provider.planTag)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                        .lineLimit(1)
                }
            }
            .frame(height: 16)

            if let status = provider.quotaStatus {
                Text(status)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if !windows.isEmpty && provider.quotaGroups.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if alignFirstGroupHeader {
                        // 對齊另一欄（如 Antigravity「Gemini」）的分組小標高度，讓左右兩欄第一排刻度條完全水平對齊
                        Text(" ")
                            .font(.system(size: 10, weight: .semibold))
                            .hidden()
                            .accessibilityHidden(true)
                    }
                    quotaRow(windows, brand: provider.brand)
                }
            } else {
                ForEach(provider.quotaGroups, id: \.self) { group in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(group)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.70))
                        quotaRow(provider.windows.filter { $0.quotaGroup == group }, brand: provider.brand)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func quotaRow(_ windows: [UsageWindow], brand: AgentBrand) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(windows) { window in
                quotaWindow(window, brand: brand, ticks: windows.count == 1 ? 36 : 18)
            }
        }
    }

    private func quotaWindow(_ window: UsageWindow, brand: AgentBrand, ticks: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(window.title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                Spacer(minLength: 2)
                Text(L("已用 \(window.percentText)", "Used \(window.percentText)"))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.95))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.70)
            CombMeterView(percent: window.usedPercent, color: brand.color,
                          warnThreshold: warnThreshold, ticks: ticks)
            Text(window.resetFull)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
