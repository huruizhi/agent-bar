import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

let openWeeklyReportNotification = Notification.Name("AgentBarOpenWeeklyReport")

// MARK: - 用量與價格

private enum WeeklyProvider: String, Codable, CaseIterable {
    case claude, codex, antigravity

    var brand: AgentBrand {
        switch self {
        case .claude: return .claude
        case .codex: return .codex
        case .antigravity: return .antigravity
        }
    }

    static func from(_ brand: AgentBrand) -> Self {
        switch brand {
        case .claude: return .claude
        case .codex: return .codex
        case .antigravity: return .antigravity
        }
    }
}

private struct WeeklyTokens: Codable {
    var count: Int64 = 0
    var input: Int64 = 0
    var output: Int64 = 0
    var cacheWrite: Int64 = 0
    var longCacheWrite: Int64 = 0
    var cacheRead: Int64 = 0

    mutating func add(_ other: Self) {
        count += other.count
        input += other.input
        output += other.output
        cacheWrite += other.cacheWrite
        longCacheWrite += other.longCacheWrite
        cacheRead += other.cacheRead
    }

    // Claude 可能分多行寫同一則訊息，各欄保留最完整的用量。
    mutating func mergeClaude(_ other: Self) {
        input = max(input, other.input)
        output = max(output, other.output)
        cacheWrite = max(cacheWrite + longCacheWrite, other.cacheWrite + other.longCacheWrite)
        longCacheWrite = max(longCacheWrite, other.longCacheWrite)
        cacheWrite -= longCacheWrite
        cacheRead = max(cacheRead, other.cacheRead)
        count = input + output + cacheWrite + longCacheWrite + cacheRead
    }
}

private struct WeeklyRate {
    let input: Double
    let output: Double
    let cacheWrite: Double
    let cacheRead: Double
    var longCacheWrite: Double? = nil

    // 標準 API 美元／百萬 token，較具體的前綴放在前面。
    // https://platform.claude.com/docs/en/about-claude/pricing
    // https://developers.openai.com/api/docs/pricing
    private static let claude: [(String, Self)] = [
        ("claude-opus-5-5", .init(input: 4, output: 20, cacheWrite: 5, cacheRead: 0.20, longCacheWrite: 8)),
        ("claude-opus-5", .init(input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.50, longCacheWrite: 10)),
        ("claude-opus-4-8", .init(input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.50, longCacheWrite: 10)),
        ("claude-opus-4-7", .init(input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.50, longCacheWrite: 10)),
        ("claude-opus-4-6", .init(input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.50, longCacheWrite: 10)),
        ("claude-opus-4-5", .init(input: 5, output: 25, cacheWrite: 6.25, cacheRead: 0.50, longCacheWrite: 10)),
        ("claude-opus-4", .init(input: 15, output: 75, cacheWrite: 18.75, cacheRead: 1.50, longCacheWrite: 30)),
        ("claude-sonnet-5-5", .init(input: 2, output: 10, cacheWrite: 2.50, cacheRead: 0.10, longCacheWrite: 4)),
        ("claude-sonnet-5", .init(input: 2, output: 10, cacheWrite: 2.50, cacheRead: 0.20, longCacheWrite: 4)),
        ("claude-sonnet-", claudeDefault),
        ("claude-haiku-5-5", .init(input: 0.10, output: 0.50, cacheWrite: 0.125, cacheRead: 0.01, longCacheWrite: 0.20)),
        ("claude-haiku-", .init(input: 1, output: 5, cacheWrite: 1.25, cacheRead: 0.10, longCacheWrite: 2)),
        ("claude-3-7-sonnet", claudeDefault),
        ("claude-3-5-sonnet", claudeDefault),
        ("claude-3-5-haiku", .init(input: 0.80, output: 4, cacheWrite: 1, cacheRead: 0.08, longCacheWrite: 1.60)),
        ("claude-3-haiku", .init(input: 0.25, output: 1.25, cacheWrite: 0.30, cacheRead: 0.03, longCacheWrite: 0.50)),
        ("claude-3-opus", .init(input: 15, output: 75, cacheWrite: 18.75, cacheRead: 1.50, longCacheWrite: 30)),
    ]

    private static let codex: [(String, Self)] = [
        ("gpt-6.2-astra", .init(input: 8, output: 40, cacheWrite: 10, cacheRead: 0.40)),
        ("gpt-6.2-sol", .init(input: 2, output: 10, cacheWrite: 2.50, cacheRead: 0.10)),
        ("gpt-6.1-sol", .init(input: 2, output: 10, cacheWrite: 2.50, cacheRead: 0.10)),
        ("gpt-6.1-terra", .init(input: 1, output: 5, cacheWrite: 1.25, cacheRead: 0.05)),
        ("gpt-6-astra", .init(input: 10, output: 50, cacheWrite: 12.50, cacheRead: 1)),
        ("gpt-6-luna", .init(input: 0.10, output: 0.50, cacheWrite: 0.125, cacheRead: 0.01)),
        ("gpt-5.5", .init(input: 5, output: 30, cacheWrite: 5, cacheRead: 0.50)),
        ("gpt-5.4-mini", .init(input: 0.75, output: 4.50, cacheWrite: 0.75, cacheRead: 0.075)),
        ("gpt-5.4-nano", .init(input: 0.20, output: 1.25, cacheWrite: 0.20, cacheRead: 0.02)),
        ("gpt-5.4", .init(input: 2.50, output: 15, cacheWrite: 2.50, cacheRead: 0.25)),
        ("gpt-5.3-codex", .init(input: 1.75, output: 14, cacheWrite: 1.75, cacheRead: 0.175)),
        ("gpt-5.2", .init(input: 1.75, output: 14, cacheWrite: 1.75, cacheRead: 0.175)),
        ("gpt-5.1-codex-mini", .init(input: 0.25, output: 2, cacheWrite: 0.25, cacheRead: 0.025)),
        ("gpt-5-codex", codexDefault),
        ("gpt-5-mini", .init(input: 0.25, output: 2, cacheWrite: 0.25, cacheRead: 0.025)),
        ("gpt-5-nano", .init(input: 0.05, output: 0.40, cacheWrite: 0.05, cacheRead: 0.005)),
        ("gpt-5", codexDefault),
        ("o3-pro", .init(input: 20, output: 80, cacheWrite: 20, cacheRead: 20)),
        ("o3-mini", .init(input: 1.10, output: 4.40, cacheWrite: 1.10, cacheRead: 0.55)),
        ("o3", .init(input: 2, output: 8, cacheWrite: 2, cacheRead: 0.50)),
        ("o4-mini", .init(input: 1.10, output: 4.40, cacheWrite: 1.10, cacheRead: 0.275)),
    ]

    private static let gemini: [(String, Self)] = [
        ("gemini-4-carbon", .init(input: 2.50, output: 15, cacheWrite: 2.50, cacheRead: 0.25)),
        ("gemini-4-hydrogen", .init(input: 1.25, output: 10, cacheWrite: 1.25, cacheRead: 0.125)),
        ("gemini-4-neon", .init(input: 0.30, output: 2.50, cacheWrite: 0.30, cacheRead: 0.03)),
        ("gemini-3", .init(input: 1.25, output: 10, cacheWrite: 1.25, cacheRead: 0.125)),
        ("gemini-2.5-pro", .init(input: 1.25, output: 10, cacheWrite: 1.25, cacheRead: 0.125)),
        ("gemini-2.5-flash", .init(input: 0.30, output: 2.50, cacheWrite: 0.30, cacheRead: 0.03)),
        ("gemini-", geminiDefault),
    ]

    private static let claudeDefault = Self(input: 3, output: 15, cacheWrite: 3.75, cacheRead: 0.30, longCacheWrite: 6)
    private static let codexDefault = Self(input: 1.25, output: 10, cacheWrite: 1.25, cacheRead: 0.125)
    private static let geminiDefault = Self(input: 1.25, output: 10, cacheWrite: 1.25, cacheRead: 0.125)

    static func cost(_ tokens: WeeklyTokens, model: String, provider: WeeklyProvider) -> Double {
        let lower = model.lowercased()
        let normalized = lower.replacingOccurrences(of: ".", with: "-")
        let rate: Self
        switch provider {
        case .claude:
            rate = claude.first { normalized.hasPrefix($0.0) }?.1 ?? claudeDefault
        case .codex:
            rate = codex.first { lower.hasPrefix($0.0) }?.1 ?? codexDefault
        case .antigravity:
            if normalized.hasPrefix("claude-") {
                rate = claude.first { normalized.hasPrefix($0.0) }?.1 ?? claudeDefault
            } else if lower.hasPrefix("gpt-") || lower.hasPrefix("o3") || lower.hasPrefix("o4") {
                rate = codex.first { lower.hasPrefix($0.0) }?.1 ?? codexDefault
            } else {
                rate = gemini.first { lower.hasPrefix($0.0) }?.1 ?? geminiDefault
            }
        }
        return (Double(tokens.input) * rate.input + Double(tokens.output) * rate.output
                + Double(tokens.cacheWrite) * rate.cacheWrite + Double(tokens.cacheRead) * rate.cacheRead
                + Double(tokens.longCacheWrite) * (rate.longCacheWrite ?? rate.cacheWrite)) / 1_000_000
    }
}

private struct WeeklyDay: Identifiable {
    let date: Date
    var tokens: Int64 = 0
    var id: Date { date }
}

private struct WeeklyModelKey: Hashable {
    let provider: WeeklyProvider
    let name: String
}

private struct WeeklyModel: Identifiable {
    let id: WeeklyModelKey
    let tokens: Int64
    let cost: Double
}

private struct WeeklyReport {
    let calendar: Calendar
    let pair: (left: WeeklyProvider, right: WeeklyProvider)
    var days: [WeeklyDay]
    var providerTokens: [WeeklyProvider: Int64] = [:]
    var models: [WeeklyModel] = []
    var lifetimeTokens: Int64 = 0

    var tokens: Int64 { days.reduce(0) { $0 + $1.tokens } }
    var cost: Double { models.reduce(0) { $0 + $1.cost } }

    func share(_ count: Int64) -> Double {
        tokens > 0 ? Double(count) / Double(tokens) : 0
    }
}

// MARK: - 本機日誌

private struct WeeklyClaudeEntry: Codable {
    var messageID: String?
    var requestID: String?
    var date: Date?
    var model: String
    var tokens: WeeklyTokens

    mutating func merge(_ other: Self) {
        if let date = other.date { self.date = min(self.date ?? date, date) }
        if model.isEmpty { model = other.model }
        tokens.mergeClaude(other.tokens)
    }
}

private struct WeeklyCodexBucket: Codable {
    let day: Date?
    let model: String
    let tokens: WeeklyTokens
}

private struct WeeklyFileUsage: Codable {
    let modified: Date
    let size: Int
    var claude: [WeeklyClaudeEntry] = []
    var codex: [WeeklyCodexBucket] = []
    var antigravity: [WeeklyCodexBucket] = []
}

private struct WeeklyUsageCache: Codable {
    static let currentVersion = 2
    let version: Int
    let timeZone: String
    let files: [String: WeeklyFileUsage]
}

private enum WeeklyReportReader {
    private static let queue = DispatchQueue(label: "AgentBar.weekly-report", qos: .utility)
    private typealias JSONObject = [String: Any]

    // 去掉模型代號尾端的思考等級、日期快照與冗餘修飾詞（同一基礎模型的不同思考檔位合併計算）
    static func cleanModelName(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        // 若是 "Gemini 4 Neon (High)" 這類帶括號的顯示名，先去掉括號裡的思考等級
        if let paren = s.range(of: #"\s*\((?:minimal|low|medium|high|xhigh|max|thinking|fast)\)\s*$"#,
                               options: [.regularExpression, .caseInsensitive]) {
            s.removeSubrange(paren)
        }
        // 去掉尾端 8 位日期快照，如 claude-sonnet-4-5-20250929 → claude-sonnet-4-5
        if let dateRange = s.range(of: #"-\d{8}$"#, options: .regularExpression) {
            s.removeSubrange(dateRange)
        }
        // 去掉尾端思考等級與分檔後綴（可重複多段，如 -tiered-high / -thinking-medium）
        let suffixes = ["-minimal", "-low", "-medium", "-high", "-xhigh", "-max", "-tiered", "-thinking", "-latest"]
        var stripped = true
        while stripped {
            stripped = false
            let lower = s.lowercased()
            for suffix in suffixes where lower.hasSuffix(suffix) && s.count > suffix.count {
                s.removeLast(suffix.count)
                stripped = true
                break
            }
        }
        // 將 claude-opus-5-5 / claude-sonnet-4-5 這類次版本連字號轉成更易讀且更短的點號：claude-opus-5.5
        s = s.replacingOccurrences(of: #"^((?:claude|gemini)-[a-z]+-\d+)-(\d+)$"#,
                                   with: "$1.$2",
                                   options: [.regularExpression, .caseInsensitive])
        return s
    }

    private static func resolvePair(tuning: Tuning, displayed: (left: AgentBrand?, right: AgentBrand?),
                                    providerTokens: [WeeklyProvider: Int64] = [:])
        -> (allowed: Set<WeeklyProvider>, pair: (left: WeeklyProvider, right: WeeklyProvider))
    {
        // 與設定及目前小島顯示的雙工具完全對齊：
        // 1. 固定組合（如 Antigravity + Codex）→ 只統計並對比這兩個工具；
        // 2. 自動模式 → 優先採用小島兩翼目前展示的兩個工具；若尚未選好（如剛啟動或 CLI dump），挑有用量的前兩名。
        if tuning.toolSelection != .automatic {
            let fixed = tuning.toolSelection.tools.filter(tuning.shows).map(WeeklyProvider.from)
            let chosen = fixed.isEmpty ? WeeklyProvider.allCases.filter { tuning.shows($0.brand) } : fixed
            return makePair(from: chosen, tuning: tuning)
        }
        let enabled = WeeklyProvider.allCases.filter { tuning.shows($0.brand) }
        let live = [displayed.left, displayed.right].compactMap { $0 }.filter(tuning.shows).map(WeeklyProvider.from)
        if live.count >= 2 {
            return (Set(live), (live[0], live[1]))
        }
        let ranked = enabled.sorted { a, b in
            let ta = providerTokens[a, default: 0], tb = providerTokens[b, default: 0]
            if ta != tb { return ta > tb }
            if live.contains(a) != live.contains(b) { return live.contains(a) }
            return a.rawValue < b.rawValue
        }
        let topTwo = Array(ranked.prefix(2))
        let pairResult = makePair(from: topTwo, tuning: tuning)
        return (Set(pairResult.allowed), pairResult.pair)
    }

    private static func makePair(from chosen: [WeeklyProvider], tuning: Tuning)
        -> (allowed: Set<WeeklyProvider>, pair: (left: WeeklyProvider, right: WeeklyProvider))
    {
        let allowed = Set(chosen.isEmpty ? [.antigravity, .codex] : chosen)
        let left: WeeklyProvider
        let right: WeeklyProvider
        if chosen.count >= 2 {
            // 維持與小島兩翼一致的左右習慣：Claude / Antigravity 在左，Codex 在右
            if chosen[0] == .codex {
                left = chosen[1]
                right = .codex
            } else {
                left = chosen[0]
                right = chosen[1]
            }
        } else if let only = chosen.first {
            if only == .codex {
                left = tuning.shows(.antigravity) && !tuning.shows(.claude) ? .antigravity : .claude
                right = .codex
            } else {
                left = only
                right = .codex
            }
        } else {
            left = .antigravity
            right = .codex
        }
        return (allowed, (left, right))
    }

    static func loadInBackground(_ completion: @escaping (WeeklyReport) -> Void) {
        let tuning = appTuning.t
        let wing = UsageMonitor.shared.wingPair
        let displayed = (wing.left?.brand, wing.right?.brand)
        queue.async {
            let report = load(tuning: tuning, displayed: displayed)
            DispatchQueue.main.async { completion(report) }
        }
    }

    static func load(now: Date = Date(),
                     tuning: Tuning = appTuning.t,
                     displayed: (left: AgentBrand?, right: AgentBrand?) = (nil, nil),
                     home: URL = FileManager.default.homeDirectoryForCurrentUser,
                     cacheURL: URL = URL(fileURLWithPath: islandDataDir).appendingPathComponent("weekly-report-cache.json")) -> WeeklyReport {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let today = calendar.startOfDay(for: now)
        let dates = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let dayIndices = Dictionary(uniqueKeysWithValues: dates.enumerated().map { ($0.element, $0.offset) })
        let start = dates.first ?? today

        struct StagedRecord {
            let tokens: WeeklyTokens
            let provider: WeeklyProvider
            let model: String
            let day: Date?
        }
        var staged: [StagedRecord] = []
        var rawProviderWeekly: [WeeklyProvider: Int64] = [:]

        func add(_ tokens: WeeklyTokens, provider: WeeklyProvider, model: String, day: Date?) {
            guard tokens.count > 0, tuning.shows(provider.brand) else { return }
            staged.append(StagedRecord(tokens: tokens, provider: provider, model: model, day: day))
            if let day, dayIndices[day] != nil {
                rawProviderWeekly[provider, default: 0] += tokens.count
            }
        }

        let manager = FileManager.default
        let previous = (try? Data(contentsOf: cacheURL)).flatMap { try? JSONDecoder().decode(WeeklyUsageCache.self, from: $0) }
        let oldFiles = previous?.version == WeeklyUsageCache.currentVersion && previous?.timeZone == calendar.timeZone.identifier
            ? previous?.files ?? [:] : [:]
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plainParser = ISO8601DateFormatter()
        func date(_ value: Any?) -> Date? {
            guard let value = value as? String else { return nil }
            return parser.date(from: value) ?? plainParser.date(from: value)
        }

        let roots: [(String, WeeklyProvider, Bool)] = [
            (".claude/projects", .claude, true),
            (".codex/sessions", .codex, true),
            (".codex/archived_sessions", .codex, true),
            (".gemini/antigravity/brain", .antigravity, false),
            (".gemini/antigravity-cli/brain", .antigravity, false),
        ]
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
        var currentFiles: [String: WeeklyFileUsage] = [:]
        var claudeEntries: [WeeklyClaudeEntry] = []
        var changed = false
        for (path, provider, skipsHidden) in roots {
            let root = home.appendingPathComponent(path)
            let options: FileManager.DirectoryEnumerationOptions = skipsHidden ? [.skipsHiddenFiles] : []
            guard let files = manager.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                                 options: options) else { continue }
            for case let file as URL in files where file.pathExtension == "jsonl" {
                if provider == .antigravity {
                    guard file.lastPathComponent == "transcript.jsonl",
                          file.path.contains("/.system_generated/logs/") else { continue }
                }
                guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true,
                      let modified = values.contentModificationDate, let size = values.fileSize else { continue }
                let usage: WeeklyFileUsage
                if let cached = oldFiles[file.path], cached.modified == modified, cached.size == size {
                    usage = cached
                } else {
                    // 舊檔只有在累計快取失效時才需要再讀。
                    guard let scanned = try? scan(file, provider: provider, modified: modified, size: size,
                                                  calendar: calendar, date: date) else { continue }
                    usage = scanned
                    changed = true
                }
                currentFiles[file.path] = usage
                claudeEntries.append(contentsOf: usage.claude)
                for bucket in usage.codex {
                    add(bucket.tokens, provider: .codex, model: bucket.model, day: modified >= start ? bucket.day : nil)
                }
                for bucket in usage.antigravity {
                    add(bucket.tokens, provider: .antigravity, model: bucket.model, day: modified >= start ? bucket.day : nil)
                }
            }
        }

        // 有些行只有 message.id，有些同時記 requestId，用兩種 ID 對齊。
        var requestIDs: [String: String] = [:]
        for entry in claudeEntries {
            if let message = entry.messageID, let request = entry.requestID { requestIDs[message] = request }
        }
        var uniqueClaude: [String: WeeklyClaudeEntry] = [:]
        for entry in claudeEntries {
            let request = entry.messageID.flatMap { requestIDs[$0] } ?? entry.requestID
            let key = request.map { "request:" + $0 } ?? entry.messageID.map { "message:" + $0 }
            if let key {
                if uniqueClaude[key] == nil { uniqueClaude[key] = entry }
                else { uniqueClaude[key]?.merge(entry) }
            } else {
                add(entry.tokens, provider: .claude, model: entry.model, day: entry.date.map { calendar.startOfDay(for: $0) })
            }
        }
        for entry in uniqueClaude.values {
            add(entry.tokens, provider: .claude, model: entry.model, day: entry.date.map { calendar.startOfDay(for: $0) })
        }

        let resolved = resolvePair(tuning: tuning, displayed: displayed, providerTokens: rawProviderWeekly)
        var report = WeeklyReport(calendar: calendar, pair: resolved.pair, days: dates.map { WeeklyDay(date: $0) })
        var modelTokens: [WeeklyModelKey: Int64] = [:]
        var modelCosts: [WeeklyModelKey: Double] = [:]
        for item in staged where resolved.allowed.contains(item.provider) {
            report.lifetimeTokens += item.tokens.count
            guard let day = item.day, let index = dayIndices[day] else { continue }
            report.days[index].tokens += item.tokens.count
            report.providerTokens[item.provider, default: 0] += item.tokens.count
            let baseName = cleanModelName(item.model)
            let key = WeeklyModelKey(provider: item.provider, name: baseName)
            modelTokens[key, default: 0] += item.tokens.count
            modelCosts[key, default: 0] += WeeklyRate.cost(item.tokens, model: item.model, provider: item.provider)
        }

        report.models = modelTokens.map { key, count in
            WeeklyModel(id: key, tokens: count, cost: modelCosts[key, default: 0])
        }.sorted {
            if $0.tokens != $1.tokens { return $0.tokens > $1.tokens }
            if $0.id.name != $1.id.name { return $0.id.name < $1.id.name }
            return $0.id.provider.rawValue < $1.id.provider.rawValue
        }

        if changed || oldFiles.count != currentFiles.count {
            let cache = WeeklyUsageCache(version: WeeklyUsageCache.currentVersion, timeZone: calendar.timeZone.identifier, files: currentFiles)
            if let data = try? JSONEncoder().encode(cache) {
                try? manager.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: cacheURL, options: .atomic)
            }
        }
        return report
    }

    private struct CodexBucketKey: Hashable {
        let day: Date?
        let model: String
    }

    private static func scan(_ file: URL, provider: WeeklyProvider, modified: Date, size: Int, calendar: Calendar,
                             date: (Any?) -> Date?) throws -> WeeklyFileUsage {
        var result = WeeklyFileUsage(modified: modified, size: size)
        var buckets: [CodexBucketKey: WeeklyTokens] = [:]
        var sessionModel: String?
        var turnModel: String?
        var firstModel: String?
        var previousTotal: Int64?
        var seenSteps: Set<Int> = []

        try readLines(file, size: size) { line in
            // 大部分行是對話和工具輸出，先找事件標記再解 JSON。
            let markers: [Data]
            switch provider {
            case .claude: markers = claudeMarkers
            case .codex: markers = codexMarkers
            case .antigravity: markers = antigravityMarkers
            }
            guard markers.contains(where: { line.range(of: $0) != nil }),
                  let row = (try? JSONSerialization.jsonObject(with: line)) as? JSONObject else { return }

            if provider == .antigravity {
                if let step = row["step_index"] as? Int {
                    guard seenSteps.insert(step).inserted else { return }
                }
                let input = count(row, "input_tokens")
                let read = count(row, "cache_read_tokens")
                let write = count(row, "cache_write_tokens") + count(row, "cache_creation_input_tokens")
                let output = count(row, "output_tokens")
                let total = input + read + write + output
                guard total > 0 else { return }
                let tokens = WeeklyTokens(count: total, input: input, output: output, cacheWrite: write, cacheRead: read)
                let day = date(row["created_at"]).map { calendar.startOfDay(for: $0) }
                let key = CodexBucketKey(day: day, model: nonempty(row["model"]) ?? "")
                buckets[key, default: WeeklyTokens()].add(tokens)
                return
            }

            guard let type = row["type"] as? String else { return }
            if provider == .claude {
                guard type == "assistant", let message = row["message"] as? JSONObject,
                      let usage = message["usage"] as? JSONObject else { return }
                let creation = usage["cache_creation"] as? JSONObject ?? [:]
                let longWrite = count(creation, "ephemeral_1h_input_tokens")
                let allWrite = max(count(usage, "cache_creation_input_tokens"),
                                   longWrite + count(creation, "ephemeral_5m_input_tokens"))
                var tokens = WeeklyTokens(input: count(usage, "input_tokens"), output: count(usage, "output_tokens"),
                                          cacheWrite: allWrite - longWrite, longCacheWrite: longWrite,
                                          cacheRead: count(usage, "cache_read_input_tokens"))
                tokens.count = tokens.input + tokens.output + allWrite + tokens.cacheRead
                result.claude.append(WeeklyClaudeEntry(messageID: nonempty(message["id"]),
                                                       requestID: nonempty(row["requestId"]) ?? nonempty(message["requestId"]),
                                                       date: date(row["timestamp"]), model: nonempty(message["model"]) ?? "",
                                                       tokens: tokens))
                return
            }

            guard let payload = row["payload"] as? JSONObject else { return }
            if type == "session_meta" || type == "turn_context" {
                let model = nonempty(payload["model"]) ?? nonempty(payload["model_slug"])
                if let model {
                    if type == "turn_context" { turnModel = model }
                    else { sessionModel = model }
                    if firstModel == nil { firstModel = model }
                }
                return
            }
            guard type == "event_msg", payload["type"] as? String == "token_count",
                  let info = payload["info"] as? JSONObject,
                  let usage = info["last_token_usage"] as? JSONObject else { return }

            // 限額更新也會重送最近一次用量。Fork 的 running total 可能含父工作階段，只拿來去重。
            if let total = (info["total_token_usage"] as? JSONObject)?["total_tokens"] as? Int64 {
                guard total != previousTotal else { return }
                previousTotal = total
            }
            let tokens = codexTokens(usage, includesReasoning: info["last_usage_includes_reasoning"] as? Bool)
            guard tokens.count > 0 else { return }
            let day = (date(row["timestamp"]) ?? date(payload["timestamp"])).map { calendar.startOfDay(for: $0) }
            let key = CodexBucketKey(day: day, model: turnModel ?? sessionModel ?? "")
            buckets[key, default: WeeklyTokens()].add(tokens)
        }
        let mapped = buckets.map { key, tokens in
            WeeklyCodexBucket(day: key.day, model: key.model.isEmpty ? firstModel ?? "" : key.model, tokens: tokens)
        }
        if provider == .antigravity {
            result.antigravity = mapped
        } else {
            result.codex = mapped
        }
        return result
    }

    private static let claudeMarkers = [Data("\"assistant\"".utf8)]
    private static let codexMarkers = ["token_count", "turn_context", "session_meta"].map { Data(("\"" + $0 + "\"").utf8) }
    private static let antigravityMarkers = ["input_tokens", "output_tokens"].map { Data(("\"" + $0 + "\"").utf8) }

    private static func count(_ object: JSONObject, _ key: String) -> Int64 {
        max(0, object[key] as? Int64 ?? 0)
    }

    private static func nonempty(_ value: Any?) -> String? {
        guard let value = value as? String, !value.isEmpty else { return nil }
        return value
    }

    private static func codexTokens(_ usage: JSONObject, includesReasoning: Bool?) -> WeeklyTokens {
        let total = count(usage, "total_tokens")
        let read = count(usage, "cached_input_tokens")
        let write = count(usage, "cache_write_input_tokens")
        let input = max(count(usage, "input_tokens"), read + write)
        let output = count(usage, "output_tokens")
        let reasoning = count(usage, "reasoning_output_tokens")
        let includesReasoning = includesReasoning ?? (total != input + output + reasoning)
        let billedOutput = includesReasoning ? max(output, reasoning) : output + reasoning
        return WeeklyTokens(count: total > 0 ? total : input + billedOutput,
                            input: input - read - write, output: billedOutput, cacheWrite: write, cacheRead: read)
    }

    private static func readLines(_ file: URL, size: Int, _ visit: (Data) -> Void) throws {
        guard let stream = fopen(file.path, "r") else { throw CocoaError(.fileReadUnknown) }
        var buffer: UnsafeMutablePointer<CChar>?
        var capacity = 0
        defer {
            free(buffer)
            fclose(stream)
        }
        // 以檔案當時的大小為界，避免在活躍工作階段一直追著新資料讀。
        var remaining = size
        while remaining > 0 {
            let length = getline(&buffer, &capacity, stream)
            guard length > 0, let buffer else { break }
            let count = min(length, remaining)
            visit(Data(bytesNoCopy: buffer, count: count, deallocator: .none))
            remaining -= count
        }
        if ferror(stream) != 0 { throw CocoaError(.fileReadUnknown) }
    }
}

// MARK: - 周報卡片

private enum WeeklyFormat {
    static func tokenParts(_ count: Int64) -> (number: String, unit: String) {
        let billion = AppLanguage.current == .english ? 1_000_000_000 : 100_000_000
        let million = AppLanguage.current == .english ? 1_000_000 : 10_000
        let locale = Locale(identifier: "en_US")
        let decimal = FloatingPointFormatStyle<Double>.number.locale(locale).precision(.fractionLength(0...2))
        if count >= billion {
            return ((Double(count) / Double(billion)).formatted(decimal), L("億", "B"))
        }
        if count >= million {
            return ((Double(count) / Double(million)).formatted(decimal), L("萬", "M"))
        }
        return (count.formatted(.number.locale(locale)), "")
    }

    static func tokens(_ count: Int64) -> String {
        let parts = tokenParts(count)
        return parts.number + parts.unit
    }

    static func dollars(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").locale(Locale(identifier: "en_US"))
            .precision(.fractionLength(value >= 1 || value == 0 ? 0 : 2)))
    }

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.locale(Locale(identifier: "en_US")).precision(.fractionLength(0)))
    }

    static func dateRange(_ report: WeeklyReport) -> String {
        guard let start = report.days.first?.date, let end = report.days.last?.date else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = report.calendar
        formatter.timeZone = report.calendar.timeZone
        formatter.dateFormat = L("M月d日", "MMM d")
        return formatter.string(from: start) + " – " + formatter.string(from: end)
    }

    static func weekday(_ date: Date, calendar: Calendar) -> String {
        let labels = [L("日", "Sun"), L("一", "Mon"), L("二", "Tue"), L("三", "Wed"),
                      L("四", "Thu"), L("五", "Fri"), L("六", "Sat")]
        return labels[calendar.component(.weekday, from: date) - 1]
    }

    static func rank(_ count: Int64) -> String {
        switch count {
        case ..<100_000_000: return L("漂流者", "Castaway")
        case ..<1_000_000_000: return L("島民", "Islander")
        case ..<5_000_000_000: return L("漁夫", "Fisher")
        case ..<20_000_000_000: return L("船長", "Captain")
        case ..<100_000_000_000: return L("島主", "Island Lord")
        default: return L("群島之王", "Archipelago King")
        }
    }
}

private let weeklyMint = Color(red: 0.41, green: 0.93, blue: 0.77)

private struct WeeklyReportCard: View {
    let report: WeeklyReport
    static let width: CGFloat = 360
    static let height: CGFloat = 470
    private let muted = Color.white.opacity(0.62)
    private var modelColors: [Color] { [weeklyMint, report.pair.right.brand.color, report.pair.left.brand.color] }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            header
            divider
            headline
            providers
            divider
            dailyChart
            divider
            topModels
            divider
            footer
        }
        .padding(18)
        .frame(width: Self.width, height: Self.height)
        .foregroundStyle(.white)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [Color(red: 0.105, green: 0.126, blue: 0.152),
                                              Color(red: 0.058, green: 0.070, blue: 0.088)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.10))
        }
        .environment(\.colorScheme, .dark)
    }

    @MainActor
    func pngData() -> Data? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    private var header: some View {
        HStack(spacing: 7) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 21, height: 21)
                .accessibilityHidden(true)
            Text(L("AGENT BAR WEEKLY", "AGENT BAR WEEKLY"))
                .font(.system(size: 10, weight: .heavy))
                .tracking(1.5)
            Spacer(minLength: 6)
            Text(WeeklyFormat.dateRange(report))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(muted)
        }
        .lineLimit(1)
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.09)).frame(height: 1)
    }

    private var headline: some View {
        let parts = WeeklyFormat.tokenParts(report.tokens)
        let dollars = WeeklyFormat.dollars(report.cost)
        return VStack(alignment: .leading, spacing: 1) {
            Text(L("近 7 天 Token 用量", "Tokens in the last 7 days"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(muted)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(parts.number).font(.system(size: 43, weight: .heavy, design: .rounded))
                    if !parts.unit.isEmpty {
                        Text(parts.unit).font(.system(size: 22, weight: .heavy, design: .rounded))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Text(L("≈ 相當於 \(dollars) 的 API 費用", "≈ \(dollars) in API costs"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(weeklyMint)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private var providers: some View {
        let leftBrand = report.pair.left.brand
        let rightBrand = report.pair.right.brand
        let leftTokens = report.providerTokens[report.pair.left, default: 0]
        let rightTokens = report.providerTokens[report.pair.right, default: 0]
        let pairTotal = leftTokens + rightTokens
        let leftShare = pairTotal > 0 ? Double(leftTokens) / Double(pairTotal) : 0.5
        let rightShare = pairTotal > 0 ? Double(rightTokens) / Double(pairTotal) : 0.5
        let left = leftTokens > 0 ? leftBrand.color : rightBrand.color
        let right = rightTokens > 0 ? rightBrand.color : leftBrand.color
        let gradient = Gradient(stops: [
            .init(color: left, location: 0),
            .init(color: left, location: max(0, leftShare - 0.08)),
            .init(color: right, location: min(1, leftShare + 0.08)),
            .init(color: right, location: 1),
        ])
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                AgentMarkView(brand: leftBrand, size: 14)
                GeometryReader { geometry in
                    let width = geometry.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(LinearGradient(gradient: gradient, startPoint: .leading, endPoint: .trailing))
                        Circle()
                            .fill(.white)
                            .frame(width: 7, height: 7)
                            .shadow(color: .white.opacity(0.85), radius: 5)
                            .offset(x: (width - 7) * leftShare)
                    }
                }
                .frame(height: 7)
                AgentMarkView(brand: rightBrand, size: 14)
            }
            .accessibilityHidden(true)
            HStack {
                providerLabel(leftBrand.name, color: leftBrand.color, share: pairTotal > 0 ? leftShare : 0)
                Spacer()
                providerLabel(rightBrand.name, color: rightBrand.color, share: pairTotal > 0 ? rightShare : 0)
            }
        }
    }

    private func providerLabel(_ name: String, color: Color, share: Double) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(name + " " + WeeklyFormat.percent(share))
                .font(.system(size: 10, weight: .semibold))
        }
    }

    private var dailyChart: some View {
        let peak = report.days.max { $0.tokens < $1.tokens }
        let today = report.days.last?.id
        return HStack(alignment: .bottom, spacing: 5) {
            ForEach(report.days) { day in
                let isPeak = day.id == peak?.id
                let isToday = day.id == today
                let weekday = WeeklyFormat.weekday(day.date, calendar: report.calendar)
                let fraction = Double(day.tokens) / Double(max(peak?.tokens ?? 0, 1))
                VStack(spacing: 5) {
                    Text(WeeklyFormat.tokens(day.tokens))
                        .font(.system(size: 10, weight: isPeak ? .bold : .semibold))
                        .foregroundStyle(isPeak ? weeklyMint : muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isPeak ? weeklyMint : .white.opacity(0.21))
                        .frame(width: 22, height: max(2, 65 * fraction))
                    Text(isToday ? L("今天", "Today") : weekday)
                        .font(.system(size: 10, weight: isToday ? .bold : .medium))
                        .foregroundStyle(isToday ? .white : muted)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(isToday ? L("今天，星期\(weekday)", "Today, \(weekday)") : weekday)
                .accessibilityValue(WeeklyFormat.tokens(day.tokens))
            }
        }
        .frame(height: 99, alignment: .bottom)
        .accessibilityLabel(L("每日 Token 用量", "Daily token usage"))
    }

    private var topModels: some View {
        let models = Array(report.models.prefix(3))
        return HStack(spacing: 13) {
            ZStack {
                Circle().strokeBorder(.white.opacity(0.12), lineWidth: 8)
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    var angle = -90.0
                    for (index, model) in models.enumerated() {
                        let end = angle + 360 * report.share(model.tokens)
                        var arc = Path()
                        arc.addArc(center: center, radius: center.x - 4, startAngle: .degrees(angle),
                                   endAngle: .degrees(end), clockwise: false)
                        context.stroke(arc, with: .color(modelColors[index]), lineWidth: 8)
                        angle = end
                    }
                }
                Text(L("TOP 3", "TOP 3"))
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(0.7)
            }
            .frame(width: 64, height: 64)
            .accessibilityLabel(L("用量最高的三個模型", "Top three models by usage"))

            VStack(spacing: 7) {
                ForEach(Array(models.enumerated()), id: \.element.id) { index, model in
                    modelRow(model, color: modelColors[index])
                }
            }
        }
        .frame(height: 67)
    }

    private func modelRow(_ model: WeeklyModel, color: Color) -> some View {
        let name = model.id.name.isEmpty ? L("未知模型", "Unknown model") : model.id.name
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(name)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(name)
            Text(WeeklyFormat.tokens(model.tokens))
                .frame(width: 46, alignment: .trailing)
                .minimumScaleFactor(0.7)
            Text(WeeklyFormat.dollars(model.cost))
                .foregroundStyle(weeklyMint)
                .frame(width: 36, alignment: .trailing)
                .minimumScaleFactor(0.7)
            Text(WeeklyFormat.percent(report.share(model.tokens)))
                .foregroundStyle(muted)
                .frame(width: 26, alignment: .trailing)
        }
        .font(.system(size: 10, weight: .medium))
        .monospacedDigit()
        .lineLimit(1)
    }

    private var footer: some View {
        let tokens = WeeklyFormat.tokens(report.lifetimeTokens)
        let rank = WeeklyFormat.rank(report.lifetimeTokens)
        return VStack(alignment: .leading, spacing: 5) {
            Text(L("累計 \(tokens) Token", "\(tokens) lifetime tokens"))
                .font(.system(size: 14, weight: .bold))
            Text(L("🏝 恭喜你已獲得 \(rank) 段位", "🏝 You’ve earned the rank of \(rank)"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(weeklyMint)
        }
    }
}

// MARK: - 視窗與分享

final class WeeklyReportPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 392, height: 522),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = L("周報", "Weekly Report")
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(srgbRed: 0.11, green: 0.12, blue: 0.14, alpha: 1)
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: WeeklyReportView())
        center()
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

private struct WeeklyReportView: View {
    @ObservedObject private var tuning = appTuning
    @ObservedObject private var usage = UsageMonitor.shared
    @State private var report: WeeklyReport?
    @State private var copied = false
    @State private var exportFailed = false

    private var selectionKey: String {
        let wing = usage.wingPair
        return "\(tuning.t.toolSelection.rawValue)-\(tuning.t.claudeVisible)-\(tuning.t.codexEnabled)-\(tuning.t.antigravityVisible)-\(wing.left?.id ?? "")-\(wing.right?.id ?? "")"
    }

    var body: some View {
        VStack(spacing: 10) {
            if let report {
                if report.tokens > 0 {
                    WeeklyReportCard(report: report)
                    actions(report)
                } else {
                    empty(report)
                }
            } else {
                ProgressView(L("正在讀取本機用量…", "Reading local usage…"))
                    .controlSize(.small)
            }
        }
        .frame(width: 392, height: 522)
        .task(id: selectionKey) { WeeklyReportReader.loadInBackground { report = $0 } }
        .alert(L("無法匯出周報圖片", "Couldn’t export the weekly report"), isPresented: $exportFailed) {
            Button(L("好", "OK"), role: .cancel) {}
        }
    }

    private func empty(_ report: WeeklyReport) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar").font(.system(size: 27))
                .foregroundStyle(weeklyMint)
                .accessibilityHidden(true)
            Text(L("最近 7 天沒有用量記錄", "No usage in the last 7 days"))
                .font(.headline)
            Text(L("有 Claude Code、Codex 或 Antigravity 的本機工作階段記錄時，就能在這裡看到周報。",
                   "Your weekly report will appear here when Claude Code, Codex, or Antigravity records local usage."))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if report.lifetimeTokens > 0 {
                let tokens = WeeklyFormat.tokens(report.lifetimeTokens)
                Text(L("累計 \(tokens) Token", "\(tokens) lifetime tokens"))
                    .font(.callout)
            }
        }
        .padding(36)
    }

    private func actions(_ report: WeeklyReport) -> some View {
        HStack(spacing: 8) {
            if copied {
                Label(L("已拷貝", "Copied"), systemImage: "checkmark")
                    .font(.system(size: 11))
                    .foregroundStyle(weeklyMint)
            }
            Spacer()
            Button {
                guard let png = WeeklyReportCard(report: report).pngData() else { exportFailed = true; return }
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                copied = pasteboard.setData(png, forType: .png)
                exportFailed = !copied
            } label: {
                Label(L("拷貝圖片", "Copy Image"), systemImage: "document.on.document")
            }
            Button {
                save(report)
            } label: {
                Label(L("儲存圖片…", "Save Image…"), systemImage: "arrow.down.to.line")
            }
        }
        .controlSize(.small)
        .frame(width: WeeklyReportCard.width)
    }

    @MainActor
    private func save(_ report: WeeklyReport) {
        guard let window = NSApp.keyWindow else { exportFailed = true; return }
        let panel = NSSavePanel()
        panel.title = L("儲存周報圖片", "Save Weekly Report Image")
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = L("Agent Bar 周報.png", "Agent Bar Weekly.png")
        panel.beginSheetModal(for: window) { result in
            guard result == .OK, let url = panel.url else { return }
            guard let png = WeeklyReportCard(report: report).pngData() else { exportFailed = true; return }
            do {
                try png.write(to: url, options: .atomic)
            } catch {
                exportFailed = true
            }
        }
    }
}

#if DEV
func dumpWeeklyReport() {
    let report = WeeklyReportReader.load()
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = report.calendar
    formatter.timeZone = report.calendar.timeZone
    formatter.dateFormat = "yyyy-MM-dd"
    func twoDecimals(_ value: Double) -> NSDecimalNumber {
        NSDecimalNumber(mantissa: UInt64((value * 100).rounded()), exponent: -2, isNegative: false)
    }
    let providers = Dictionary(uniqueKeysWithValues: WeeklyProvider.allCases.map { provider in
        let tokens = report.providerTokens[provider, default: 0]
        return (provider.rawValue, ["tokens": tokens, "percent": twoDecimals(report.share(tokens) * 100)] as [String: Any])
    })
    let result: [String: Any] = [
        "time_zone": report.calendar.timeZone.identifier,
        "pair": [report.pair.left.rawValue, report.pair.right.rawValue],
        "days": report.days.map { ["date": formatter.string(from: $0.date), "tokens": $0.tokens] },
        "models": report.models.map {
            ["model": $0.id.name, "provider": $0.id.provider.rawValue, "tokens": $0.tokens, "estimated_usd": twoDecimals($0.cost)]
        },
        "providers": providers,
        "weekly_tokens": report.tokens,
        "estimated_usd": twoDecimals(report.cost),
        "lifetime_tokens": report.lifetimeTokens,
    ]
    if let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]) {
        print(String(decoding: data, as: UTF8.self))
    }
}
#endif
