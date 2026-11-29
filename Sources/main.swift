import AppKit
import SwiftUI
import UserNotifications

// 貼齊螢幕頂端的狀態小島。讀 state.json（由 Claude Code 的 hook 寫入）。
// 沒事的時候縮成和實體瀏海一樣大小（等於看不見），有任務才長開。

// MARK: - 狀態

struct IslandState: Equatable {
    var phase: String = "idle"
    var detail: String = ""
    var label: String = ""
    var task: String = ""
    var transcript: String = ""
    var tsize: Int = 0
    var tstart: Int = 0
    var since: Double = 0
    var project: String = ""
    var title: String = ""
    var pid: Int32 = 0
    var ts: Double = 0

    static func == (lhs: IslandState, rhs: IslandState) -> Bool {
        lhs.phase == rhs.phase && lhs.detail == rhs.detail && lhs.label == rhs.label
            && lhs.task == rhs.task && lhs.project == rhs.project
            && lhs.title == rhs.title
    }
}

// 目前顯示中的任務有多忙（0～1），由 StateModel 每次更新時寫入，驅動旋轉圖示微加速。
var orbEnergy: Double = 0

// 小島有沒有展開、而且在這個螢幕上顯示：收起來或在別的螢幕時所有動畫停掉，不再每格重畫（省電）。
struct IslandLiveKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var islandLive: Bool {
        get { self[IslandLiveKey.self] }
        set { self[IslandLiveKey.self] = newValue }
    }
}
let frameInterval = 1.0 / 24

// hook 每個 session 各寫一份 <session_id>.json。
// 小島和 hook 共用的資料夾（在使用者自己的家目錄底下，換一台電腦也一樣）
let islandDataDir = NSHomeDirectory() + "/.claude/tools/island"
let sessionsDir = islandDataDir + "/sessions"

func loadState(_ path: String) -> IslandState? {
    guard let data = FileManager.default.contents(atPath: path),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return nil
    }
    return IslandState(
        phase: obj["phase"] as? String ?? "idle",
        detail: obj["detail"] as? String ?? "",
        label: obj["label"] as? String ?? "",
        task: obj["task"] as? String ?? "",
        transcript: obj["transcript"] as? String ?? "",
        tsize: obj["tsize"] as? Int ?? 0,
        tstart: obj["tstart"] as? Int ?? 0,
        since: obj["since"] as? Double ?? 0,
        project: obj["project"] as? String ?? "",
        title: obj["title"] as? String ?? "",
        pid: Int32(obj["pid"] as? Int ?? 0),
        ts: obj["ts"] as? Double ?? 0
    )
}

// 看逐字稿最新一筆對話，判斷這輪是不是被中斷、或額度用完。只認這輪提問之後發生的。
// 不能只看某個位置之後的新內容：被中斷的工具之後還會觸發 hook、把檢查起點推到中斷紀錄後面。
let isoFrac: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()

enum TailEvent {
    case none
    case interrupted
    case limit(String)      // 帶著「Session limit · resets 1:50pm」這類說明
    case error(label: String, detail: String)   // 登入失效、連不上、其他 API 錯誤：任務停住了，不會再有 hook
}

// API 錯誤訊息 → 小島上的兩行字。label 講發生什麼，detail 講要做什麼。
func apiErrorDisplay(_ kind: String, _ text: String) -> (String, String) {
    let t = text.lowercased()
    if kind == "authentication_failed" || kind == "oauth_org_not_allowed" || t.contains("/login") {
        return ("Login required", L("登入已失效 · 在終端機執行 /login", "Signed out · run /login in the terminal"))
    }
    if t.contains("enotfound") || t.contains("connect") || t.contains("socket") || t.contains("econnreset")
        || t.contains("went to sleep") || t.contains("timed out") {
        return ("Connection lost", L("連不上 API · 檢查網路後重送", "Can't reach the API · check your connection and resend"))
    }
    if kind == "model_not_found" { return ("Model unavailable", L("選的模型無法使用 · 用 /model 換一個", "Selected model unavailable · pick another with /model")) }
    if t.contains("overloaded") || t.contains("temporarily limiting") {
        return ("Server busy", L("伺服器暫時忙碌 · 稍後重送", "Server busy · resend in a moment"))
    }
    let first = text.replacingOccurrences(of: "API Error: ", with: "")
    return ("API error", String(first.prefix(48)))
}

// 「You've hit your session limit · resets 1:50pm (Asia/Taipei)」→「Session limit · resets 1:50pm」
func limitDetail(_ text: String) -> String {
    var kind = "Usage limit"
    if let r = text.range(of: "hit your "), let e = text.range(of: " limit", range: r.upperBound..<text.endIndex) {
        let k = String(text[r.upperBound..<e.lowerBound])
        kind = k.prefix(1).uppercased() + k.dropFirst() + " limit"
    }
    guard let r = text.range(of: "resets ") else { return kind }
    var when = String(text[r.upperBound...])
    if let p = when.range(of: " (") { when = String(when[..<p.lowerBound]) }
    return "\(kind) · resets \(when)"
}

// 每 0.15 秒會問一次；逐字稿沒變大（也還是同一輪）就直接用上次的答案，不重讀、不重新解析。
private var tailCache: [String: (size: UInt64, since: Double, result: TailEvent)] = [:]

func tailEvent(_ s: IslandState) -> TailEvent {
    let size = (try? FileManager.default.attributesOfItem(atPath: s.transcript)[.size] as? UInt64) ?? 0
    if let c = tailCache[s.transcript], c.size == size, c.since == s.since { return c.result }
    let r = readTailEvent(s)
    tailCache[s.transcript] = (size, s.since, r)
    return r
}

private func readTailEvent(_ s: IslandState) -> TailEvent {
    guard !s.transcript.isEmpty,
          let fh = FileHandle(forReadingAtPath: s.transcript) else { return .none }
    defer { try? fh.close() }
    guard let size = try? fh.seekToEnd() else { return .none }
    try? fh.seek(toOffset: size > 64_000 ? size - 64_000 : 0)
    guard let data = try? fh.readToEnd() else { return .none }

    for line in String(decoding: data, as: UTF8.self).split(separator: "\n").reversed() {
        guard line.hasPrefix("{"),
              let d = line.data(using: .utf8),
              let rec = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let type = rec["type"] as? String, type == "user" || type == "assistant" else { continue }
        let when = isoFrac.date(from: rec["timestamp"] as? String ?? "")?.timeIntervalSince1970 ?? 0
        guard when >= s.since - 1 else { return .none }

        let content = (rec["message"] as? [String: Any])?["content"]
        var texts: [String] = []
        if let str = content as? String { texts = [str] }
        if let blocks = content as? [[String: Any]] {
            texts = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
        }
        let text = texts.joined(separator: " ")

        if type == "assistant" {
            // 伺服器暫時限流（not your usage limit）不算額度用完。
            if rec["isApiErrorMessage"] as? Bool == true, rec["error"] as? String == "rate_limit",
               text.contains("hit your") {
                return .limit(limitDetail(text))
            }
            // 其他 API 錯誤（登入失效、斷線…）：回覆就停在這裡，不處理的話小島會一直顯示 Thinking。
            if rec["isApiErrorMessage"] as? Bool == true {
                let (label, detail) = apiErrorDisplay(rec["error"] as? String ?? "", text)
                return .error(label: label, detail: detail)
            }
            return .none
        }
        return text.contains("Request interrupted by user") ? .interrupted : .none
    }
    return .none
}

// 單一 session 的狀態：何時展開、何時收、活躍度平滑變化。
final class SessionTracker {
    let id: String
    var state = IslandState()
    var expanded = false

    init(id: String) { self.id = id }

    private var lastTs: Double = 0
    private var doneAt: Date? = nil
    private var pausedAt: Date? = nil
    private var limitAt: Date? = nil
    private var ticks = 0
    private var lastSize = -1
    private var lastGrow = Date()
    private var idlePaused = false

    func tick(_ s: IslandState) {
        ticks += 1
        if s.ts != lastTs {
            lastTs = s.ts
            idlePaused = false
            events.append(Date())
            state = s
            expanded = s.phase != "idle"
            doneAt = (s.phase == "done") ? Date() : nil
            pausedAt = (s.phase == "paused") ? Date() : nil
            limitAt = (s.phase == "limit" || s.phase == "error") ? Date() : nil
        }

        // session 突然被關掉（關終端機、強制結束）：不會再有任何 hook，程序不見了就立刻停下。
        if expanded, pausedAt == nil, !finishPhases.contains(state.phase), s.pid > 0,
           kill(s.pid, 0) != 0, errno == ESRCH {
            pausedAt = Date()
            state.phase = "stopped"
            state.label = "Stopped"
            state.detail = L("Session 已關閉", "Session closed")
        }

        // 送出後馬上取消（Claude 還沒回任何東西）：逐字稿和 hook 都不會留下紀錄，小島無從得知。
        // 這輪送出後 hook 沒再寫過、逐字稿也好幾秒（設定裡調，預設 10 秒）沒變大，就當作已經停了，自己暫停收起。
        // 只是想得比較久的話，之後逐字稿一變大（或有新的 hook）就恢復顯示。
        if ticks % 2 == 0, !s.transcript.isEmpty {
            let size = (try? FileManager.default.attributesOfItem(atPath: s.transcript)[.size] as? Int) ?? 0
            if size != lastSize {
                lastSize = size
                lastGrow = Date()
                if idlePaused {
                    idlePaused = false
                    pausedAt = nil
                    state = s
                    expanded = true
                }
            }
        }
        if expanded, pausedAt == nil, state.phase == "thinking", !s.transcript.isEmpty,
           s.since > 0, s.ts - s.since < 1,
           idlePauseSeconds > 0, Date().timeIntervalSince(lastGrow) > idlePauseSeconds,
           Date().timeIntervalSince1970 - s.ts > idlePauseSeconds {
            pausedAt = Date()
            idlePaused = true
            state.phase = "paused"
            state.label = "Paused"
            state.detail = ""
        }

        // 中斷 → Paused；額度用完 → Usage limit。明白顯示一陣子再收起來。
        if expanded, pausedAt == nil, limitAt == nil {
            switch tailEvent(s) {
            case .interrupted:
                pausedAt = Date()
                state.phase = "paused"
                state.label = "Paused"
                state.detail = ""
            case .limit(let detail):
                limitAt = Date()
                state.phase = "limit"
                state.label = "Usage limit reached"
                state.detail = detail
            case .error(let label, let detail):
                limitAt = Date()
                state.phase = "error"
                state.label = label
                state.detail = detail
            case .none:
                break
            }
        }
        // hook 寫進來的只是「有錯誤」；從逐字稿讀出是哪一種，換成具體說明。
        if state.phase == "error", state.label == "Error", case .error(let label, let detail) = tailEvent(s) {
            state.label = label
            state.detail = detail
        }

        // 收起來：done / paused / limit 顯示幾秒後，或久久沒有任何更新。
        // 完成時會顯示「完成了什麼」，留久一點讓人看得完。
        if let d = doneAt, Date().timeIntervalSince(d) > 5.0 { expanded = false }
        if let p = pausedAt, Date().timeIntervalSince(p) > 2.5 { expanded = false }
        if s.phase == "stopped", Date().timeIntervalSince1970 - s.ts > 2.5 { expanded = false }
        if let l = limitAt, Date().timeIntervalSince(l) > 15 { expanded = false }
        if Date().timeIntervalSince1970 - s.ts > 120 { expanded = false }

        updateEnergy()
    }

    // 手動收起（在小島上按右鍵）：送出後馬上取消、Claude 還沒回任何東西時，逐字稿不會留下中斷紀錄、
    // 也沒有 hook，小島無從得知，就讓使用者自己收。還在跑的顯示 Paused 一下再收；已經在顯示結果的直接收。
    func dismiss() {
        guard expanded else { return }
        if finishPhases.contains(state.phase) { expanded = false; return }
        pausedAt = Date()
        state.phase = "paused"
        state.label = "Paused"
        state.detail = ""
    }

    // 活躍度 0～1：最近 5 秒的動作密度（每個 hook 事件＝一個動作），平滑追過去控制旋轉圖示速度。
    private(set) var energy: Double = 0
    private var events: [Date] = []

    private func updateEnergy() {
        let now = Date()
        events.removeAll { now.timeIntervalSince($0) > 5 }
        let actionRate = Double(events.count) / 5
        let target = finishPhases.contains(state.phase) || !expanded
            ? 0 : min(1, 0.25 + actionRate / 0.8 * 0.75)
        energy += (target - energy) * 0.08
    }
}

let finishPhases: Set<String> = ["done", "paused", "limit", "error", "stopped"]

// 所有 session 的看板：決定顯示哪一個，並提供左右切換。
// 目前那個還在跑就一直顯示它（不會因為別的任務有動作就被搶走）；它結束了才換到最近有動作的。
final class StateModel: ObservableObject {
    @Published var state = IslandState()
    @Published var expanded = false            // 有任何任務在跑
    @Published var pages = 0
    @Published var page = 0
    @Published var slide = 1                   // 最近一次換頁的方向，給轉場用
    @Published var currentID = ""
    @Published var viewingQuotaPage = false    // 多任務滑到最後一頁可看額度看板
    var islandIsOpen = false

    private var trackers: [String: SessionTracker] = [:]
    private var fileCache: [String: (mod: Date, size: Int, state: IslandState)] = [:]
    var currentBrand: AgentBrand {
        AgentBrand.detect(id: currentID, title: state.title)
    }

    private var active: [SessionTracker] {
        trackers.values.filter { $0.expanded }
            .sorted { ($0.state.since, $0.id) < ($1.state.since, $1.id) }
    }

    func tick(keepQuotaPage: Bool = false) {
        let fm = FileManager.default
        let now = Date().timeIntervalSince1970
        var seen = Set<String>()
        var nextFileCache: [String: (mod: Date, size: Int, state: IslandState)] = [:]
        var activeTranscripts = Set<String>()
        let sessionsURL = URL(fileURLWithPath: sessionsDir)
        let resourceKeys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let urls = (try? fm.contentsOfDirectory(at: sessionsURL, includingPropertiesForKeys: Array(resourceKeys),
                                                options: [.skipsHiddenFiles])) ?? []
        for url in urls where url.pathExtension == "json" {
            let id = url.deletingPathExtension().lastPathComponent
            let path = url.path
            let vals = try? url.resourceValues(forKeys: resourceKeys)
            let mod = vals?.contentModificationDate ?? .distantPast
            let size = vals?.fileSize ?? -1
            let s: IslandState
            if let cached = fileCache[path], cached.mod == mod, cached.size == size {
                s = cached.state
            } else {
                guard let loaded = loadState(path) else { continue }
                s = loaded
            }
            if now - s.ts > 6 * 3600 { try? fm.removeItem(atPath: path); continue }
            nextFileCache[path] = (mod, size, s)
            if now - s.ts > 120, trackers[id] == nil { continue }   // 早就結束的不用追
            guard appTuning.t.shows(AgentBrand.detect(id: id, title: s.title)) else { continue }
            seen.insert(id)
            if !s.transcript.isEmpty { activeTranscripts.insert(s.transcript) }
            let t = trackers[id] ?? SessionTracker(id: id)
            trackers[id] = t
            t.tick(s)
        }
        fileCache = nextFileCache
        trackers = trackers.filter { seen.contains($0.key) }
        if tailCache.count > activeTranscripts.count {
            tailCache = tailCache.filter { activeTranscripts.contains($0.key) }
        }
        UsageMonitor.shared.syncLiveSessions(trackers: trackers, hoveredOrExpanded: islandIsOpen)

        let act = active
        if act.isEmpty, viewingQuotaPage, !keepQuotaPage { viewingQuotaPage = false }
        if !act.contains(where: { $0.id == currentID }),
           let next = act.max(by: { $0.state.ts < $1.state.ts }) {
            if !keepQuotaPage { viewingQuotaPage = false }
            select(next.id, in: act)
        }
        publish(act)
    }

    func dismissCurrent() {
        if viewingQuotaPage {
            viewingQuotaPage = false
            publish(active)
            return
        }
        trackers[currentID]?.dismiss()
        publish(active)
    }

    func showQuota() {
        viewingQuotaPage = true
        slide = 1
        publish(active)
    }

    // dir：1 往下一個、-1 往上一個。最後一頁之後多一頁「額度看板」，隨時能滑過去看用量。
    func flip(_ dir: Int) {
        let act = active
        guard !act.isEmpty else { return }
        if viewingQuotaPage {
            if dir < 0 {
                slide = -1
                viewingQuotaPage = false
                if let last = act.last { currentID = last.id }
                publish(act)
            }
            return
        }
        guard let i = act.firstIndex(where: { $0.id == currentID }) else { return }
        let j = i + dir
        if j == act.count {
            slide = 1
            viewingQuotaPage = true
            publish(act)
            return
        }
        guard act.indices.contains(j) else { return }
        select(act[j].id, in: act)
        publish(act)
    }

    private func select(_ id: String, in act: [SessionTracker]) {
        let old = act.firstIndex(where: { $0.id == currentID }) ?? -1
        let new = act.firstIndex(where: { $0.id == id }) ?? 0
        slide = new >= old ? 1 : -1
        currentID = id
    }

    private func publish(_ act: [SessionTracker]) {
        orbEnergy = trackers[currentID]?.energy ?? 0
        if let current = trackers[currentID], state != current.state {
            state = current.state
        }
        let e = !act.isEmpty
        if expanded != e { expanded = e }
        let totalPages = act.isEmpty ? 0 : act.count + 1   // 任務頁＋最後一頁額度看板
        if pages != totalPages { pages = totalPages }
        let p = viewingQuotaPage ? act.count : (act.firstIndex(where: { $0.id == currentID }) ?? 0)
        if page != p { page = p }
    }
}

// MARK: - 外框：上緣貼齊螢幕、兩側內凹、下緣圓角

struct IslandShape: Shape {
    var wing: CGFloat
    var radius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(wing, radius) }
        set { wing = newValue.first; radius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let x0 = rect.minX + wing
        let x1 = rect.maxX - wing
        let top = rect.minY
        let bottom = rect.maxY
        let r = min(radius, (x1 - x0) / 2, rect.height)

        p.move(to: CGPoint(x: rect.minX, y: top))
        if wing > 0.5 {
            p.addCurve(to: CGPoint(x: x0, y: top + wing),
                       control1: CGPoint(x: rect.minX + wing * 0.5, y: top),
                       control2: CGPoint(x: x0, y: top + wing * 0.5))
        }
        p.addLine(to: CGPoint(x: x0, y: bottom - r))
        p.addArc(center: CGPoint(x: x0 + r, y: bottom - r),
                 radius: r, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: x1 - r, y: bottom))
        p.addArc(center: CGPoint(x: x1 - r, y: bottom - r),
                 radius: r, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        p.addLine(to: CGPoint(x: x1, y: top + wing))
        if wing > 0.5 {
            p.addCurve(to: CGPoint(x: rect.maxX, y: top),
                       control1: CGPoint(x: x1, y: top + wing * 0.5),
                       control2: CGPoint(x: rect.maxX - wing * 0.5, y: top))
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - 工作狀態與設定視窗事件

// 設定裡的「送出後沒動靜自動暫停」秒數，SessionTracker 讀它（計時器每次更新時從設定同步過來）
var idlePauseSeconds: Double = 10
let openSettingsNotification = Notification.Name("AgentBarOpenSettings")

// MARK: - 顯示內容與尺寸

struct Display: Equatable {
    enum Kind { case task, dashboard }
    var kind: Kind
    var brand: AgentBrand = .claude
    var phase = "idle"
    var label = ""
    var topLine = ""
    var title = ""
    var key = ""
    var pages = 0
    var page = 0
    var slide = 1
}

private enum IslandLayout {
    static let wing: CGFloat = 28
    static let compactWing: CGFloat = 13
    static let headerInset: CGFloat = 9
    static let radius: CGFloat = 24
    static let taskInset: CGFloat = 52
    static let lineGap: CGFloat = 8
    static let titleSize: CGFloat = 11
    static let detailSize: CGFloat = 14
    static let labelSize: CGFloat = 17
    static let glyphSize: CGFloat = 22
    static let quotaWarning: Double = 75
}

private func compactNotchHeight(_ collapsed: CGSize) -> CGFloat {
    collapsed.height > 0 ? max(collapsed.height, 32) : 30
}

private func compactNotchSize(_ tuning: Tuning, collapsed: CGSize, hover: Bool, expanded: Bool) -> CGSize {
    let center = collapsed.height > 0 ? collapsed.width : (expanded ? 140 : 88)
    let showText = tuning.showCompactQuota || hover
    var side: CGFloat = expanded && showText ? 100 : 40
    if showText && !expanded {
        let pair = UsageMonitor.shared.selectedPair(using: tuning)
        let contentWidth = max(NotchWingPill.contentWidth(for: pair.left), NotchWingPill.contentWidth(for: pair.right))
        // 保留實體瀏海的中央空間，並讓點擊範圍跟著同一個寬度調整。
        side = max(side, contentWidth + IslandLayout.compactWing + IslandLayout.headerInset + 5)
    }
    return CGSize(width: center + 2 * side, height: compactNotchHeight(collapsed))
}

// 量字寬很慢，而滑鼠追蹤每 0.05 秒就要算一次小島大小：量過的字記起來，不重量。
private var widthCache: [String: CGFloat] = [:]

func textWidth(_ s: String, size: CGFloat, weight: NSFont.Weight, rounded: Bool = false) -> CGFloat {
    guard !s.isEmpty else { return 0 }
    let key = "\(size)|\(weight.rawValue)|\(rounded)|\(s)"
    if let w = widthCache[key] { return w }
    var f = NSFont.systemFont(ofSize: size, weight: weight)
    if rounded, let d = f.fontDescriptor.withDesign(.rounded) {
        f = NSFont(descriptor: d, size: size) ?? f
    }
    let w = ceil((s as NSString).size(withAttributes: [.font: f]).width)
    if widthCache.count > 400 { widthCache.removeAll() }
    widthCache[key] = w
    return w
}

func dashboardWidth(collapsed: CGSize) -> CGFloat { max(560, collapsed.width + 300) }

func clampedIslandOffset(_ raw: Double, collapsed: CGSize, screenWidth: CGFloat) -> CGFloat {
    let limit = max(0, (screenWidth - dashboardWidth(collapsed: collapsed)) / 2 - 6)
    return min(limit, max(-limit, CGFloat(raw)))
}

func islandSize(_ display: Display, _ tuning: Tuning, collapsed: CGSize, expanded: Bool, hover: Bool = false) -> CGSize {
    let compact = compactNotchSize(tuning, collapsed: collapsed, hover: hover, expanded: expanded)
    guard expanded else { return compact }
    let header = compact.height
    if display.kind == .dashboard {
        let usage = UsageMonitor.shared
        let hasBanner = tuning.unreadBadge && usage.anyUnreadDone != nil
        let providers = usage.displayedProviders
        let groupRows = providers.map { $0.quotaGroups.count }.max() ?? 0
        let hasStatus = providers.contains { $0.quotaStatus != nil }
        let extraRows: CGFloat = groupRows == 0 ? 0 : 18 + CGFloat(groupRows - 1) * 76
        return CGSize(width: dashboardWidth(collapsed: collapsed),
                      height: header + 144 + extraRows + (hasStatus ? 18 : 0) + (hasBanner ? 32 : 0))
    }

    let titleWidth = textWidth(display.title, size: IslandLayout.titleSize, weight: .semibold)
    let detailWidth = textWidth(display.topLine, size: IslandLayout.detailSize, weight: .regular)
    let statusWidth = IslandLayout.glyphSize + 10 + textWidth(display.label, size: IslandLayout.labelSize, weight: .medium)
    let contentWidth = max(titleWidth, detailWidth, statusWidth) + 2 * IslandLayout.taskInset + 8
    let width = min(dashboardWidth(collapsed: collapsed), max(320, compact.width, min(480, contentWidth)))
    let titleHeight: CGFloat = display.title.isEmpty ? 0 : 23
    let detailHeight: CGFloat = display.topLine.isEmpty ? 0 : 26
    return CGSize(width: width, height: header + 15 + titleHeight + detailHeight + 22 + 16)
}

// MARK: - 動態：狀態字逐字替換、完成慶祝

// 狀態字換掉時：舊字整段往上飄走、變模糊；新字一個字一個字從下方浮上來，由模糊變清楚。
struct RollingLabel: View {
    let text: String
    let size: CGFloat

    var body: some View {
        ZStack {
            StaggeredWord(text: text, size: size)
                .id(text)
                .transition(.asymmetric(
                    insertion: .identity,
                    removal: .offset(y: -size * 0.8).combined(with: .blurOut(6))
                        .animation(.easeIn(duration: 0.18))))
        }
        .animation(.easeOut(duration: 0.2), value: text)
    }
}

// 工作中的狀態字：字本身暗一點，一道亮光由左往右掃過（掃 0.9 秒、停 0.6 秒）。
// 只動遮罩、不重畫文字；換到完成／閒置等狀態時亮光停掉，字回到全白。
struct Shimmer: ViewModifier {
    let on: Bool
    private let sweep = 0.9, pause = 0.6
    @Environment(\.islandLive) private var live

    func body(content: Content) -> some View {
        content.mask(
            GeometryReader { geo in
                TimelineView(.animation(minimumInterval: frameInterval, paused: !on || !live)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: sweep + pause)
                    let p = min(1, t / sweep)
                    let w = geo.size.width, band = max(36, w * 0.4)
                    ZStack(alignment: .leading) {
                        Color.white.opacity(on ? 0.45 : 1)
                        LinearGradient(colors: [.white.opacity(0), .white, .white.opacity(0)],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: band)
                            .offset(x: -band + (w + band) * p)
                            .opacity(on ? 1 : 0)
                    }
                    .animation(.easeOut(duration: 0.3), value: on)
                }
            }
        )
    }
}

// 內容換掉時先模糊淡出，新內容再從模糊變清楚。舊的完全淡掉之前新的就開始浮現，交疊一點比較順。
struct BlurFade: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        content.blur(radius: radius).opacity(radius == 0 ? 1 : 0)
    }
}

extension AnyTransition {
    static func blurOut(_ r: CGFloat) -> AnyTransition {
        .modifier(active: BlurFade(radius: r), identity: BlurFade(radius: 0))
    }
}

struct StaggeredWord: View {
    let text: String
    let size: CGFloat
    @State private var shown = false

    var body: some View {
        let chars = Array(text)
        HStack(spacing: 0) {
            ForEach(chars.indices, id: \.self) { i in
                Text(String(chars[i]))
                    .font(.system(size: size, weight: .medium))
                    .foregroundColor(.white)
                    .opacity(shown ? 1 : 0)
                    .blur(radius: shown ? 0 : 5)
                    .offset(y: shown ? 0 : size * 0.7)
                    .scaleEffect(shown ? 1 : 0.8, anchor: .bottom)
                    // 字越多、每個字的間隔越短，整段大約 0.35 秒內跑完。
                    .animation(.spring(response: 0.42, dampingFraction: 0.72)
                                .delay(Double(i) * min(0.03, 0.35 / Double(max(chars.count, 1)))),
                               value: shown)
            }
        }
        .lineLimit(1)
        .fixedSize()
        .onAppear { shown = true }
    }
}

// 完成時：圖示彈一下，兩圈綠色光環往外擴散，一圈小光點向外噴散後淡掉。
let dotSize: CGFloat = 5

struct PageDots: View {
    let pages: Int
    let page: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<pages, id: \.self) { i in
                Capsule()
                    .fill(Color.white.opacity(i == page ? 0.85 : 0.25))
                    .frame(width: i == page ? dotSize * 2.4 : dotSize, height: dotSize)
            }
        }
    }
}

struct IslandBody: View {
    let d: Display
    let t: Tuning
    let collapsed: CGSize
    let expanded: Bool
    var hover: Bool = false
    let offsetX: CGFloat
    @ObservedObject private var usage = UsageMonitor.shared

    private var edgeGlowMode: NotchEdgeGlow.Mode {
        if usage.displayedProviders.contains(where: \.hasError) { return .warning }
        if t.unreadBadge && usage.anyUnreadDone != nil { return .doneUnread }
        if usage.anyWarning(threshold: IslandLayout.quotaWarning) { return .warning }
        return .off
    }

    var body: some View {
        let dashboard = d.kind == .dashboard
        let size = islandSize(d, t, collapsed: collapsed, expanded: expanded, hover: hover)
        let header = compactNotchHeight(collapsed)
        let wing = expanded ? IslandLayout.wing : IslandLayout.compactWing
        let shape = IslandShape(wing: wing, radius: expanded ? IslandLayout.radius : 11)
        let pair = usage.wingPair
        let providers = [pair.left, pair.right].compactMap { $0 }

        ZStack(alignment: .top) {
            shape.fill(.black)
                .overlay(alignment: .bottom) {
                    if !expanded {
                        NotchEdgeGlow(mode: edgeGlowMode).padding(.horizontal, wing + 8)
                    }
                }

            if !expanded || dashboard || providers.contains(where: { $0.brand == d.brand }) {
                HStack(spacing: 0) {
                    if let left = pair.left { wingPill(left, isLeft: true) }
                    Spacer(minLength: 0)
                    if let right = pair.right { wingPill(right, isLeft: false) }
                }
                .padding(.horizontal, wing + IslandLayout.headerInset)
                .frame(height: header)
                .allowsHitTesting(false)
            }
            if expanded {
                VStack(spacing: IslandLayout.lineGap) {
                    Group {
                        if dashboard {
                            UsageDashboardView(
                                providers: providers, unreadSummary: t.unreadBadge ? usage.anyUnreadDone : nil,
                                isRefreshing: usage.isRefreshingQuota, warnThreshold: IslandLayout.quotaWarning,
                                onRefresh: { usage.refreshFromDisk(force: true) },
                                onOpenSettings: {
                                    NotificationCenter.default.post(name: openSettingsNotification, object: nil)
                                })
                        } else {
                            taskContent
                        }
                    }
                    .id(dashboard ? "dashboard" : d.key)
                    .transition(.asymmetric(
                        insertion: .offset(x: d.slide > 0 ? 60 : -60).combined(with: .opacity),
                        removal: .offset(x: d.slide > 0 ? -60 : 60).combined(with: .opacity)))
                }
                .padding(.horizontal, dashboard ? 46 : IslandLayout.taskInset)
                .padding(.top, header + 12)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipShape(shape)
        .offset(x: offsetX)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.islandLive, expanded)
    }

    private func wingPill(_ snapshot: ProviderSnapshot, isLeft: Bool) -> some View {
        NotchWingPill(snap: snapshot, isLeft: isLeft, showText: !expanded && (t.showCompactQuota || hover),
                      showDoneBadge: t.unreadBadge, warnThreshold: IslandLayout.quotaWarning)
    }

    private var taskContent: some View {
        let working = !finishPhases.contains(d.phase) && d.phase != "idle"
        return VStack(spacing: IslandLayout.lineGap) {
            if !d.title.isEmpty {
                Text(d.title)
                    .font(.system(size: IslandLayout.titleSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
            }
            if !d.topLine.isEmpty {
                Text(d.topLine)
                    .font(.system(size: IslandLayout.detailSize))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
            HStack(spacing: 10) {
                SpinningAgentIcon(brand: d.brand, size: IslandLayout.glyphSize, spinning: working,
                                  phase: d.phase, usePhaseColor: true)
                RollingLabel(text: d.label, size: IslandLayout.labelSize)
                    .modifier(Shimmer(on: working))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 每個螢幕各一個小島

final class ScreenState: ObservableObject {
    @Published var hover = false
    @Published var clickedOpen = false
}

// 目前由哪個螢幕的小島負責顯示。滑鼠移到哪個螢幕就切過去，之後一直留在那邊。
final class Presence: ObservableObject {
    @Published var active = 0      // 螢幕的 displayID
}

func displayID(_ s: NSScreen) -> Int {
    s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? Int ?? 0
}

struct PillView: View {
    @ObservedObject var model: StateModel
    @ObservedObject var tuning: TuningStore
    @ObservedObject var screen: ScreenState
    @ObservedObject var presence: Presence
    let id: Int
    let collapsed: CGSize
    let screenWidth: CGFloat

    var body: some View {
        let active = presence.active == id
        let expanded = active && screen.clickedOpen
        let display = currentDisplay(model: model)
        IslandBody(d: display, t: tuning.t, collapsed: collapsed, expanded: expanded,
                   hover: screen.hover,
                   offsetX: clampedIslandOffset(tuning.islandOffset, collapsed: collapsed, screenWidth: screenWidth))
            .opacity(active ? 1 : 0)
            .animation(.spring(response: 0.42, dampingFraction: 0.82), value: expanded)
            .animation(.spring(response: 0.42, dampingFraction: 0.76), value: screen.hover)
            .animation(.spring(response: 0.36, dampingFraction: 0.80), value: tuning.t.showCompactQuota)
            .animation(.spring(response: 0.36, dampingFraction: 0.82), value: tuning.t.islandOffset)
            .animation(.spring(response: 0.34, dampingFraction: 0.85), value: display.key)
    }
}

func currentDisplay(model: StateModel) -> Display {
    if !model.expanded || model.viewingQuotaPage {
        return Display(kind: .dashboard, key: "dashboard", pages: model.pages, page: model.page, slide: model.slide)
    }
    let topLine = model.state.detail.isEmpty ? model.state.task : model.state.detail
    let name = model.state.title.isEmpty ? model.state.project : model.state.title
    return Display(kind: .task, brand: model.currentBrand, phase: model.state.phase,
                   label: model.state.label.isEmpty ? L("處理中", "Working") : model.state.label,
                   topLine: topLine, title: model.pages > 2 ? name : "",
                   key: model.currentID, pages: model.pages, page: model.page, slide: model.slide)
}

final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct IslandPress {
    let island: IslandController
    let start: NSPoint
    let offset: Double
    var moved = false
}

final class IslandController {
    let screen: NSScreen
    let primary: Bool
    let id: Int
    let panel: IslandPanel
    let state = ScreenState()
    let islandTop: CGFloat
    let collapsed: CGSize
    static let panelHeight: CGFloat = 400

    init(screen: NSScreen, primary: Bool, menuBarHeight: CGFloat,
         model: StateModel, tuning: TuningStore, presence: Presence) {
        self.screen = screen
        self.primary = primary
        self.id = displayID(screen)
        // 小島貼在螢幕最頂端（蓋在選單列／瀏海之上），可按住左右拖動
        islandTop = screen.frame.maxY
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            collapsed = CGSize(width: screen.frame.width - left.width - right.width, height: left.height)
        } else {
            collapsed = .zero
        }

        let f = NSRect(x: screen.frame.minX, y: islandTop - Self.panelHeight,
                       width: screen.frame.width, height: Self.panelHeight)
        panel = IslandPanel(contentRect: f, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView: PillView(
            model: model, tuning: tuning, screen: state, presence: presence,
            id: id, collapsed: collapsed, screenWidth: screen.frame.width))
        panel.setFrame(f, display: true)
        panel.orderFrontRegardless()
    }

    func close() { panel.orderOut(nil) }

    // 小島目前的水平中心（螢幕座標）
    func centerX(_ tuning: TuningStore) -> CGFloat {
        screen.frame.midX + clampedIslandOffset(tuning.islandOffset, collapsed: collapsed,
                                                screenWidth: screen.frame.width)
    }

    func clampOffset(_ raw: Double, _ tuning: TuningStore) -> Double {
        Double(clampedIslandOffset(raw, collapsed: collapsed, screenWidth: screen.frame.width))
    }

    private func topZone(_ size: CGSize, _ tuning: TuningStore) -> NSRect {
        NSRect(x: centerX(tuning) - size.width / 2, y: islandTop - size.height,
               width: size.width, height: size.height)
    }

    func headerContains(_ point: NSPoint, model: StateModel, tuning: TuningStore) -> Bool {
        var header = compactNotchSize(tuning.t, collapsed: collapsed, hover: state.hover, expanded: state.clickedOpen)
        if state.clickedOpen {
            header.width = islandSize(currentDisplay(model: model), tuning.t,
                                      collapsed: collapsed, expanded: true, hover: state.hover).width
        }
        return topZone(header, tuning).contains(point)
    }

    func toggle(model: StateModel) {
        state.clickedOpen.toggle()
        if state.clickedOpen {
            model.showQuota()
            UsageMonitor.shared.acknowledgeReminders()
        }
    }

    func trackMouse(_ point: NSPoint, model: StateModel, tuning: TuningStore, presence: Presence) {
        let active = presence.active == id
        if !active && state.clickedOpen { state.clickedOpen = false }
        let size = islandSize(currentDisplay(model: model), tuning.t,
                              collapsed: collapsed, expanded: state.clickedOpen, hover: state.hover)
        let inside = active && topZone(size, tuning).contains(point)
        if state.hover != inside { state.hover = inside }
        let ignoresMouse = !inside
        if panel.ignoresMouseEvents != ignoresMouse { panel.ignoresMouseEvents = ignoresMouse }
    }
}

// 完成音效：repo 的 sounds/ 加上 macOS 內建音效。選了就先播一次，旁邊的按鈕可以再聽。
// 音效打包在 app 裡（Contents/Resources/sounds）
let repoSoundsDir = Bundle.main.resourceURL?.appendingPathComponent("sounds").path ?? ""
let systemSoundsDir = "/System/Library/Sounds"

func soundURL(_ name: String) -> URL? {
    for p in ["\(repoSoundsDir)/\(name).mp3", "\(systemSoundsDir)/\(name).aiff"]
    where FileManager.default.fileExists(atPath: p) {
        return URL(fileURLWithPath: p)
    }
    return nil
}

func listDirs(_ dir: String) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []).filter {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: dir + "/" + $0, isDirectory: &isDir) && isDir.boolValue
    }.sorted()
}

func listSounds(_ dir: String, ext: String) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [])
        .filter { $0.hasSuffix("." + ext) }
        .map { String($0.dropLast(ext.count + 1)) }
        .sorted()
}

final class SoundPreview {
    static var current: NSSound?
    static func play(_ name: String) {
        current?.stop()
        guard let url = soundURL(name) else { return }
        current = NSSound(contentsOf: url, byReference: true)
        current?.play()
    }
}

// MARK: - App

let appTuning = TuningStore()

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    var islands: [IslandController] = []
    var press: IslandPress?            // 在小島上按下滑鼠：用來分辨「點一下」和「拖動」
    var stateTimer: Timer?
    var stateInterval: TimeInterval = 0
    var sessionsWatcher: DispatchSourceFileSystemObject?
    var mouseFallbackTimer: Timer?
    var lastMouseTrackTime: TimeInterval = 0
    var tuningWindow: NSWindow?
    var weeklyReportWindow: WeeklyReportPanel?
    let model = StateModel()
    let tuning = appTuning
    let presence = Presence()

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        NotificationCenter.default.addObserver(forName: openSettingsNotification, object: nil, queue: .main) { [weak self] _ in
            self?.openTuning()
        }
        NotificationCenter.default.addObserver(forName: openWeeklyReportNotification, object: nil, queue: .main) { [weak self] _ in
            self?.openWeeklyReport()
        }
        buildIslands()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.buildIslands()
        }
        LoginItem.setUpOnFirstLaunch()

        UNUserNotificationCenter.current().delegate = self
        DoneNotifier.start()

        // 若先前已連接 Antigravity 但打包的 hook 有更新，啟動時自動同步安裝本，確保新功能（如完成通知）立即生效
        if AntigravityLink.fastStatus(force: true) == .outdated {
            DispatchQueue.global(qos: .utility).async { _ = try? AntigravityLink.run(.install) }
        }

        // Codex：讀它的工作紀錄，任務也顯示在小島上；同時啟動用量與提醒監控
        CodexWatcher.shared.enabled = { [weak self] in self?.tuning.t.codexEnabled ?? false }
        CodexWatcher.shared.start()
        UsageMonitor.shared.start()

        // 第一次打開、還沒連接 Claude Code：直接帶到連接那一頁
        if ClaudeCodeLink.status() == .disconnected, !UserDefaults.standard.bool(forKey: "didOfferConnect") {
            UserDefaults.standard.set(true, forKey: "didOfferConnect")
            openSettings(.connections)
        }

        startSessionsWatcher()
        runStateTick()
        trackMouseNow(throttled: false)

        // 滑鼠事件驅動追蹤（靜止時 0 喚醒），搭配低頻備援計時器處理全螢幕切換等邊界情境
        NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            self?.trackMouseNow(throttled: true)
        }
        NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .mouseEntered, .mouseExited]) { [weak self] event in
            self?.trackMouseNow(throttled: true)
            return event
        }
        let fallback = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            self?.trackMouseNow(throttled: false)
        }
        fallback.tolerance = 0.2
        mouseFallbackTimer = fallback

        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self else { return event }
            guard let window = event.window as? IslandPanel,
                  let island = self.islands.first(where: { $0.panel === window }) else {
                self.closeIslands()
                return event
            }
            let point = window.convertPoint(toScreen: event.locationInWindow)
            guard island.id == self.presence.active,
                  island.headerContains(point, model: self.model, tuning: self.tuning) else { return event }
            self.press = IslandPress(island: island, start: point, offset: self.tuning.islandOffset)
            return nil
        }
        // 按住小島左右拖：移動小島的水平位置（一直貼在螢幕頂端）
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDragged) { [weak self] event in
            guard let self, var press = self.press else { return event }
            let p = NSEvent.mouseLocation
            let dx = p.x - press.start.x
            if !press.moved {
                guard abs(dx) >= 4 else { return event }
                press.moved = true
                self.press = press
            }
            self.tuning.dragOffset = press.island.clampOffset(press.offset + Double(dx), self.tuning)
            return nil
        }
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            guard let self, let press = self.press else { return event }
            self.press = nil
            if press.moved {
                if let o = self.tuning.dragOffset { self.tuning.t.islandOffset = o }
                self.tuning.dragOffset = nil
            } else {
                press.island.toggle(model: self.model)
            }
            return nil
        }
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.closeIslands()
        }

        // 在小島上按右鍵：彈出管理選單（設定、周報、關於、結束；若有任務卡片也提供收起目前任務）
        NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { [weak self] e in
            guard let self, let panel = e.window as? IslandPanel,
                  let island = self.islands.first(where: { $0.panel === panel && $0.id == self.presence.active }) else {
                return e
            }
            self.showIslandContextMenu(event: e, on: island)
            return nil
        }

        // 只攔小島自己的捲動；設定視窗等其他視窗照常捲動。
        NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            guard let self, self.isInteractiveIsland(e.window) else { return e }
            self.handleSwipe(e)
            return nil
        }
    }

    private func startSessionsWatcher() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: sessionsDir) {
            try? fm.createDirectory(atPath: sessionsDir, withIntermediateDirectories: true)
            sessionsWatcher?.cancel()
            sessionsWatcher = nil
        }
        guard sessionsWatcher == nil else { return }
        let fd = open(sessionsDir, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: .main
        )
        source.setEventHandler { [weak self, weak source] in
            guard let self else { return }
            if let flags = source?.data, flags.contains(.delete) || flags.contains(.rename) {
                self.sessionsWatcher?.cancel()
                self.sessionsWatcher = nil
                self.startSessionsWatcher()
            }
            self.runStateTick()
        }
        source.setCancelHandler {
            close(fd)
        }
        source.resume()
        sessionsWatcher = source
    }

    private func runStateTick() {
        startSessionsWatcher()
        idlePauseSeconds = tuning.t.idlePause
        model.islandIsOpen = islands.contains { $0.state.clickedOpen }
        model.tick(keepQuotaPage: model.islandIsOpen)
        updateStateTimerSchedule()
    }

    // 有任務活躍時每 0.25s 更新倒數與逐字稿狀態；完全閒置時降頻至 2.5s（新任務寫入 sessions/ 時由檔案事件即時喚醒）
    private func updateStateTimerSchedule() {
        let desired: TimeInterval = model.expanded ? 0.25 : 2.5
        guard stateInterval != desired else { return }
        stateInterval = desired
        stateTimer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: desired, repeats: true) { [weak self] _ in
            self?.runStateTick()
        }
        t.tolerance = model.expanded ? 0.05 : 0.6
        stateTimer = t
    }

    private func trackMouseNow(throttled: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if throttled && (now - lastMouseTrackTime) < 0.03 { return }
        lastMouseTrackTime = now
        let p = NSEvent.mouseLocation
        for c in islands where !(press?.moved == true && press?.island === c) {
            c.trackMouse(p, model: model, tuning: tuning, presence: presence)
        }
        followMouse(p)
    }

    private func isInteractiveIsland(_ window: NSWindow?) -> Bool {
        guard let panel = window as? IslandPanel else { return false }
        return islands.contains { $0.panel === panel && $0.state.clickedOpen }
    }

    private func closeIslands() {
        for island in islands where island.state.clickedOpen { island.state.clickedOpen = false }
    }

    // 雙指左右滑：一次滑動只換一頁。放手後觸控板還會送一段慣性捲動，那段不算。
    private var swipeAcc: CGFloat = 0
    private var swipeFired = false
    private var lastFlip = Date.distantPast

    func handleSwipe(_ e: NSEvent) {
        guard e.momentumPhase.isEmpty else { return }
        if e.phase.contains(.began) { swipeAcc = 0; swipeFired = false }
        if e.phase.contains(.ended) || e.phase.contains(.cancelled) {
            swipeAcc = 0; swipeFired = false; return
        }
        guard abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) else { return }
        // 換算成手指實際移動的方向（「自然捲動」開或關都一樣）。
        let finger = e.isDirectionInvertedFromDevice ? e.scrollingDeltaX : -e.scrollingDeltaX
        swipeAcc += finger
        let threshold: CGFloat = e.hasPreciseScrollingDeltas ? 40 : 1
        guard !swipeFired, abs(swipeAcc) >= threshold,
              Date().timeIntervalSince(lastFlip) > 0.3 else { return }
        swipeFired = !e.phase.isEmpty          // 滑鼠滾輪沒有 phase，靠 0.3 秒冷卻避免連跳
        if e.phase.isEmpty { swipeAcc = 0 }
        lastFlip = Date()
        model.flip(swipeAcc < 0 || finger < 0 ? 1 : -1)   // 手指往左 → 下一個
    }

    func buildIslands() {
        islands.forEach { $0.close() }
        let screens = NSScreen.screens
        let main = screens.first(where: { $0.frame.origin == .zero }) ?? screens.first
        // 背景螢幕的 visibleFrame 可能沒有排除選單列，沿用外接螢幕量到的高度。
        let menuBarHeight = screens.filter { $0.safeAreaInsets.top == 0 }.reduce(NSStatusBar.system.thickness) {
            max($0, $1.frame.maxY - $1.visibleFrame.maxY)
        }
        islands = screens.map {
            IslandController(screen: $0, primary: $0 == main, menuBarHeight: menuBarHeight,
                             model: model, tuning: tuning, presence: presence)
        }
        if !islands.contains(where: { $0.id == presence.active }) {
            presence.active = islands.first(where: { $0.primary })?.id ?? 0
        }
    }

    // 多螢幕時決定小島在哪個螢幕：
    // "top"：滑鼠碰到某個螢幕的頂端，就把小島丟到那個螢幕，之後滑鼠在哪都不動，直到碰到另一個螢幕的頂端才丟回去。
    // "follow"：滑鼠進到哪個螢幕就跟過去。"fixed"：一直在主螢幕。
    func followMouse(_ p: NSPoint) {
        let main = islands.first(where: { $0.primary })?.id ?? 0
        var target = presence.active
        switch tuning.t.screenSwitch {
        case "fixed":
            target = main
        case "follow":
            if let c = islands.first(where: { $0.screen.frame.insetBy(dx: 0, dy: -2).contains(p) }) { target = c.id }
        default:
            if let c = islands.first(where: {
                let f = $0.screen.frame
                return p.y >= f.maxY - 3 && p.y <= f.maxY + 1 && p.x >= f.minX && p.x < f.maxX
            }) { target = c.id }
        }
        if presence.active != target { presence.active = target }
    }

    // App 已經在跑、又從「應用程式」或 Spotlight 打開一次：打開設定（選單列 app 的慣例）
    // 再打開一次 app（Spotlight、Finder）就跳出設定。點通知時 macOS 也會送這個事件，
    // 所以稍等一下：如果接著收到的是通知點擊，就取消，不跳設定。
    private var pendingReopen: DispatchWorkItem?

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        pendingReopen?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.openTuning() }
        pendingReopen = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        return true
    }

    @objc func openAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let credits = NSAttributedString(string: L("你的 AI Agent 任務狀態與額度，螢幕頂端一眼掌握。\nMIT 授權，詳見 設定 → 關於。", "Track your AI agents' live status and quotas right at the top of your screen.\nMIT License. Details: Settings → About."),
                                         attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    @objc func dismissCurrentTask() {
        model.dismissCurrent()
    }

    @objc func centerIsland() {
        tuning.dragOffset = nil
        tuning.t.islandOffset = 0
        trackMouseNow(throttled: false)
    }

    @objc func openWeeklyReportAction() {
        openWeeklyReport()
    }

    private func installMainMenu() {
        // 讓設定／周報視窗支援 macOS 標準快捷鍵：⌘Q 結束、⌘W 關閉視窗、⌘, 設定、⌘C/V 編輯
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L("設定…", "Settings…"), action: #selector(openTuning), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("結束 Agent Bar", "Quit Agent Bar"),
                        action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: L("視窗", "Window"))
        windowMenu.addItem(withTitle: L("關閉視窗", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: L("編輯", "Edit"))
        editMenu.addItem(withTitle: L("拷貝", "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L("貼上", "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L("全選", "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        NSApp.mainMenu = main
    }

    private func showIslandContextMenu(event: NSEvent, on island: IslandController) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if island.state.clickedOpen && model.expanded && !model.viewingQuotaPage {
            let dismiss = NSMenuItem(title: L("收起目前任務", "Dismiss Current Task"),
                                     action: #selector(dismissCurrentTask), keyEquivalent: "")
            dismiss.target = self
            menu.addItem(dismiss)
        }
        let center = NSMenuItem(title: L("置中", "Center"),
                                action: #selector(centerIsland), keyEquivalent: "")
        center.target = self
        center.isEnabled = abs(tuning.islandOffset) > 0.5
        menu.addItem(center)
        menu.addItem(.separator())

        let weekly = NSMenuItem(title: L("周報…", "Weekly Report…"),
                                action: #selector(openWeeklyReportAction), keyEquivalent: "")
        weekly.target = self
        menu.addItem(weekly)

        let settings = NSMenuItem(title: L("設定…", "Settings…"),
                                  action: #selector(openTuning), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())

        let about = NSMenuItem(title: L("關於 Agent Bar", "About Agent Bar"),
                               action: #selector(openAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(title: L("結束 Agent Bar", "Quit Agent Bar"),
                              action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        if let view = island.panel.contentView {
            NSMenu.popUpContextMenu(menu, with: event, for: view)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        pendingReopen?.cancel()                         // 點通知不是「再打開一次 app」，不要跳設定視窗
        pendingReopen = nil
        let content = response.notification.request.content
        if content.threadIdentifier == "done" {
            DoneNotifier.returnToTask(tty: content.userInfo["tty"] as? String,
                                      app: content.userInfo["app"] as? String)   // 完成通知：回到任務所在的終端機
        }
        completionHandler()
    }

    // 小島自己在最前面時（例如開著設定）也照樣跳出通知
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    func openSettings(_ page: SettingsPage) {
        SettingsNav.shared.page = page
        openTuning()
    }

    @objc func openTuning() {
        if tuningWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 640),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = L("Agent Bar 設定", "Agent Bar Settings")
            // 跟 Claude 桌面版的設定一樣：沒有標題列、深色、內容直接頂到上緣
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.appearance = NSAppearance(named: .darkAqua)
            w.backgroundColor = NSColor(white: 0.118, alpha: 1)
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(store: tuning))
            w.delegate = self
            w.center()
            tuningWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        tuningWindow?.makeKeyAndOrderFront(nil)
    }

    func openWeeklyReport() {
        if weeklyReportWindow == nil {
            let window = WeeklyReportPanel()
            window.delegate = self
            weeklyReportWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        weeklyReportWindow?.makeKeyAndOrderFront(nil)
    }

    // 關閉後釋放視窗及其內容。
    func windowWillClose(_ notification: Notification) {
        let w = notification.object as? NSWindow
        if let weeklyReportWindow, w === weeklyReportWindow {
            self.weeklyReportWindow = nil
            return
        }
        DispatchQueue.main.async { [weak self] in
            w?.contentView = nil
            if w === self?.tuningWindow { self?.tuningWindow = nil }
        }
    }
}

#if DEV
if CommandLine.arguments.contains("--weekly-report-dump") {
    dumpWeeklyReport()
    exit(EXIT_SUCCESS)
}
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
