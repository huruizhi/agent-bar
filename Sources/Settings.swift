import AppKit
import ServiceManagement
import SwiftUI

// 設定視窗：參考 Claude 桌面版設定的質感 —— 深色、扁平、沒有卡片底；
// 左邊側欄最上面是 app 圖示和名稱，底下分組列出分頁；右邊每一列左邊是名稱（下面灰色說明）、右邊是控制項，列和列之間一條細線。

let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? L("開發版", "Development build")
let appBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""

// 測試版（./build.sh 裝在自己電腦的，編譯時加 -D DEV）才有示範模式、測試用的啟動參數；發佈給別人的正式版沒有。
#if DEV
let isDevBuild = true
#else
let isDevBuild = false
#endif

// 登入時自動啟動：用 macOS 的「登入項目」（系統設定 → 一般 → 登入項目 裡看得到、也能關）
enum LoginItem {
    static var status: SMAppService.Status { SMAppService.mainApp.status }
    static var isOn: Bool { status == .enabled }
    static var needsApproval: Bool { status == .requiresApproval }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Agent Bar 登入項目設定失敗：\(error.localizedDescription)")
        }
        NSLog("Agent Bar 登入項目狀態：\(status.rawValue)（0 未登記、1 已開啟、2 等待允許、3 找不到）")
    }

    // 第一次打開 app：預設幫忙打開（跟以前的常駐服務一樣開機就有）
    static func setUpOnFirstLaunch() {
        let key = "loginItemSetUp"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        if status != .enabled { set(true) }
    }
}

// MARK: - 顏色與字（整個設定視窗共用）

private enum SettingsStyle {
    static let bg = Color(white: 0.118)                 // 內容區
    static let sidebar = Color(white: 0.105)            // 側欄
    static let line = Color.white.opacity(0.08)         // 分隔線
    static let text = Color.white.opacity(0.92)
    static let secondary = Color.white.opacity(0.5)
    static let selected = Color.white.opacity(0.09)
    static let accent = Color(red: 0.23, green: 0.47, blue: 0.93)
}

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, connections, notifications, about
    var id: String { rawValue }
    func title(in language: AppLanguage) -> String {
        switch self {
        case .general: return language.text("一般", "General")
        case .connections: return language.text("工具與額度", "Tools & Quota")
        case .notifications: return language.text("通知", "Notifications")
        case .about: return language.text("關於", "About")
        }
    }
    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .connections: return "chart.bar"
        case .notifications: return "bell"
        case .about: return "info.circle"
        }
    }
}

final class SettingsNav: ObservableObject {
    static let shared = SettingsNav()
    @Published var page: SettingsPage = .general
}

struct SettingsView: View {
    @ObservedObject var store: TuningStore
    @ObservedObject private var nav = SettingsNav.shared
    private var page: SettingsPage { nav.page }

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $nav.page, language: AppLanguage.current)
                .frame(width: 184)
                .background(SettingsStyle.sidebar)
            Rectangle().fill(SettingsStyle.line).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    switch page {
                    case .general: GeneralPage(store: store)
                    case .connections: ConnectionsPage(store: store)
                    case .notifications: NotificationsPage(store: store)
                    case .about: AboutPage()
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 36)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
                .buttonStyle(SettingsButtonStyle())
            }
            .background(SettingsStyle.bg)
            .id(page)                                    // 換分頁時從最上面開始
        }
        .tint(SettingsStyle.accent)
        .environment(\.colorScheme, .dark)
        .frame(minWidth: 760, idealWidth: 820, minHeight: 540, idealHeight: 640)
        .ignoresSafeArea()
    }
}

// 側欄：最上面是 app 圖示＋名稱，底下分組
private struct Sidebar: View {
    @Binding var page: SettingsPage
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 22, height: 22)
                Text("Agent Bar").font(.system(size: 14, weight: .semibold)).foregroundStyle(SettingsStyle.text)
            }
            .padding(.horizontal, 10)
            .padding(.top, 42)                           // 讓出左上角的紅黃綠按鈕
            .padding(.bottom, 18)

            group(language.text("設定", "Settings"), [.general, .connections, .notifications])
            Spacer().frame(height: 14)
            group(language.text("其他", "Other"), [.about])
            Spacer()

            Rectangle().fill(SettingsStyle.line).frame(height: 1)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 16)
                    Text(language.text("結束 Agent Bar", "Quit Agent Bar"))
                        .font(.system(size: 13))
                    Spacer()
                    Text("⌘Q")
                        .font(.system(size: 11))
                        .foregroundStyle(SettingsStyle.secondary.opacity(0.75))
                }
                .foregroundStyle(SettingsStyle.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 8)
    }

    private func group(_ title: String, _ pages: [SettingsPage]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(SettingsStyle.secondary)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)
            ForEach(pages) { p in
                SidebarItem(item: p, title: p.title(in: language), selected: page == p) { page = p }
            }
        }
    }
}

// 側欄的一項：選中的底色亮一點，滑鼠經過時淡淡的底色
private struct SidebarItem: View {
    let item: SettingsPage
    let title: String
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: item.icon)
                    .font(.system(size: 12.5))
                    .frame(width: 16)
                    .foregroundStyle(SettingsStyle.text.opacity(selected || hover ? 1 : 0.75))
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsStyle.text.opacity(selected || hover ? 1 : 0.8))
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 7)
                .fill(selected ? SettingsStyle.selected : (hover ? Color.white.opacity(0.05) : .clear)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

// MARK: - 共用的區塊和列

// 一個區塊：粗體標題，底下一列一列
struct SettingSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(SettingsStyle.text)
                .padding(.bottom, 10)
            content
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(SettingsStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
        }
    }
}

// 一列：左邊名稱＋灰色說明，右邊控制項；下面一條細線（最後一列不畫）
struct SettingRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    var last = false
    @ViewBuilder let control: Control

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14)).foregroundStyle(SettingsStyle.text)
                if let detail {
                    Text(detail)
                        .font(.system(size: 12.5))
                        .foregroundStyle(SettingsStyle.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(SettingsStyle.line).frame(height: 1) }
        }
    }
}

// 設定裡的一般按鈕：灰色圓角小膠囊（像參考圖），不是藍色文字
struct SettingsButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(SettingsStyle.text)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 7)
                .fill(Color.white.opacity(configuration.isPressed ? 0.16 : 0.09)))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.08)))
            .contentShape(Rectangle())
    }
}

// 開關列（自帶平滑彈簧動畫的小膠囊 Switch，停用時自動呈現半透明灰態）
struct ToggleRow: View {
    let title: String
    var detail: String? = nil
    var last = false
    var disabled = false
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, detail: detail, last: last) {
            AnimatedSwitch(isOn: $isOn, disabled: disabled)
        }
        .opacity(disabled ? 0.42 : 1)
        .allowsHitTesting(!disabled)
    }
}

struct AnimatedSwitch: View {
    @Binding var isOn: Bool
    var disabled = false

    var body: some View {
        let active = isOn && !disabled
        Button {
            guard !disabled else { return }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: active ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(active ? SettingsStyle.accent : Color.white.opacity(0.16))
                    .overlay(Capsule(style: .continuous).strokeBorder(Color.white.opacity(active ? 0 : 0.08)))
                Circle()
                    .fill(Color.white.opacity(disabled ? 0.75 : 1))
                    .frame(width: 16, height: 16)
                    .shadow(color: .black.opacity(0.28), radius: 1.5, y: 0.8)
                    .padding(2)
            }
            .frame(width: 36, height: 20)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: active)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

// 小膠囊分段選擇（像參考圖的 System | Reduced）
struct PillPicker<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let (v, label) = options[i]
                Button { selection = v } label: {
                    Text(label)
                        .font(.system(size: 13))
                        .foregroundStyle(selection == v ? SettingsStyle.text : SettingsStyle.secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 7)
                            .fill(selection == v ? Color.white.opacity(0.12) : .clear)
                            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(selection == v ? Color.white.opacity(0.1) : .clear)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.05)))
    }
}

// 下拉選單（文字＋小箭頭，沒有框）
struct MenuPicker<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { i in
                Button(options[i].1) { selection = options[i].0 }
            }
        } label: {
            HStack(spacing: 6) {
                Text(options.first(where: { $0.0 == selection })?.1 ?? "")
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
            }
            .font(.system(size: 14))
            .foregroundStyle(SettingsStyle.text)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

// 滑桿＋可以直接打數字（Enter 或點別的地方就套用，超出範圍自動拉回）
struct SliderControl: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var unit = "pt"
    @State private var text = ""
    @FocusState private var focused: Bool

    private func show(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v) }
    private func commit() {
        if let v = Double(text.trimmingCharacters(in: .whitespaces)) {
            value = min(range.upperBound, max(range.lowerBound, v))
        }
        text = show(value)
    }

    var body: some View {
        HStack(spacing: 10) {
            Slider(value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range)
                .frame(width: 170).controlSize(.small)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 13).monospacedDigit())
                .foregroundStyle(SettingsStyle.text)
                .padding(.horizontal, 8)
                .frame(width: 52, height: 26)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(focused ? SettingsStyle.accent : Color.white.opacity(0.08)))
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, now in if !now { commit() } }
            Text(unit).font(.system(size: 12)).foregroundStyle(SettingsStyle.secondary).frame(width: 20, alignment: .leading)
        }
        .onAppear { text = show(value) }
        .onChange(of: value) { _, v in if !focused { text = show(v) } }
    }
}

struct SliderSettingRow: View {
    let title: String
    var detail: String? = nil
    var last = false
    @Binding var value: Double
    let range: ClosedRange<Double>
    var unit = "pt"

    var body: some View {
        SettingRow(title: title, detail: detail, last: last) {
            SliderControl(value: $value, range: range, unit: unit)
        }
    }
}

// 完成音效：下拉選單＋試聽
struct SoundControl: View {
    @Binding var selection: String
    private let mine = listSounds(repoSoundsDir, ext: "mp3")
    private let system = listSounds(systemSoundsDir, ext: "aiff")
    private let uisfx: [(feel: String, names: [String])] = {
        let base = repoSoundsDir + "/uisfx"
        return listDirs(base).map { feel in (feel, listSounds(base + "/" + feel, ext: "mp3").map { "uisfx/\(feel)/\($0)" }) }
    }()

    var body: some View {
        HStack(spacing: 8) {
            Menu {
                Section(L("自訂", "Custom")) { ForEach(mine, id: \.self) { n in Button(n) { pick(n) } } }
                ForEach(uisfx, id: \.feel) { g in
                    Section("UI SFX · \(g.feel.capitalized)") {
                        ForEach(g.names, id: \.self) { n in Button(n.split(separator: "/").last.map(String.init) ?? n) { pick(n) } }
                    }
                }
                Section(L("macOS 內建", "macOS built-in")) { ForEach(system, id: \.self) { n in Button(n) { pick(n) } } }
            } label: {
                HStack(spacing: 6) {
                    Text(selection.split(separator: "/").last.map(String.init) ?? selection)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .font(.system(size: 14))
                .foregroundStyle(SettingsStyle.text)
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            Button { SoundPreview.play(selection) } label: {
                Image(systemName: "play.circle.fill").font(.system(size: 18)).foregroundStyle(SettingsStyle.secondary)
            }
            .buttonStyle(.plain)
            .help(L("試聽", "Preview"))
        }
    }

    private func pick(_ n: String) {
        selection = n
        SoundPreview.play(n)
    }
}

// 預覽卡片外面加一點邊距
// MARK: - 一般

struct GeneralPage: View {
    @ObservedObject var store: TuningStore
    @State private var login = LoginItem.isOn
    @State private var approval = LoginItem.needsApproval

    var body: some View {
        SettingSection(title: L("語言", "Language")) {
            SettingRow(title: L("介面語言", "Interface language"),
                       detail: L("自動會跟著系統的語言。", "Auto follows your system language."), last: true) {
                PillPicker(selection: $store.t.language, options: [
                    ("auto", L("自動", "Auto")), ("zh-Hans", "中文(简)"),
                    ("zh-Hant", "中文(繁)"), ("en", "English"),
                ])
            }
        }

        SettingSection(title: L("啟動", "Startup")) {
            SettingRow(title: L("登入時自動啟動", "Launch at login"), detail: L("每次登入 Mac 都自動開好小島。也可以在「系統設定 → 一般 → 登入項目」管理。", "Opens the island every time you log in. You can also manage this in System Settings → General → Login Items."),
                       last: !approval) {
                Toggle("", isOn: Binding(get: { login }, set: { on in
                    LoginItem.set(on)
                    login = LoginItem.isOn
                    approval = LoginItem.needsApproval
                }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
            }
            if approval {
                SettingRow(title: L("需要在系統設定允許", "Needs approval in System Settings"), detail: L("macOS 要你確認一次，才會在登入時打開。", "macOS asks you to confirm once before it opens at login."), last: true) {
                    Button(L("打開登入項目設定…", "Open Login Items…")) { SMAppService.openSystemSettingsLoginItems() }
                }
            }
        }
        .onAppear { login = LoginItem.isOn; approval = LoginItem.needsApproval }

        SettingSection(title: L("小島", "Island")) {
            SettingRow(title: L("多螢幕", "Multiple displays")) {
                MenuPicker(selection: $store.t.screenSwitch,
                           options: [("top", L("碰到頂端時移過去", "Move on top-edge touch")),
                                     ("follow", L("跟著滑鼠", "Follow the pointer")),
                                     ("fixed", L("固定在主螢幕", "Main display only"))])
            }
            SettingRow(title: L("水平位置", "Horizontal position"),
                       detail: L("按住小島頂部左右拖動。", "Drag the top of the island to move it left or right."),
                       last: true) {
                Button(L("置中", "Center")) { store.t.islandOffset = 0 }
                    .disabled(abs(store.t.islandOffset) <= 0.5)
            }
        }
    }
}

// MARK: - 通知

struct NotificationsPage: View {
    @ObservedObject var store: TuningStore

    var body: some View {
        SettingSection(title: L("小島提醒", "Island reminders")) {
            ToggleRow(title: L("標記背景完成的任務", "Mark completed background tasks"),
                      detail: L("綠點會保留到你查看小島。", "A green dot stays visible until you check the island."),
                      last: true, isOn: $store.t.unreadBadge)
        }
        SettingSection(title: L("完成時", "When done")) {
            ToggleRow(title: L("系統通知", "System notification"), isOn: $store.t.systemNotify)
            ToggleRow(title: L("播放音效", "Play a sound"), last: !store.t.completionSound, isOn: $store.t.completionSound)
            if store.t.completionSound {
                SettingRow(title: L("完成音效", "Completion sound"), last: true) {
                    SoundControl(selection: $store.t.sound)
                }
            }
        }
    }
}

// MARK: - 關於

struct AboutPage: View {
    @State private var showLicenses = false

    var body: some View {
        HStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80)
            VStack(alignment: .leading, spacing: 5) {
                Text("Agent Bar").font(.system(size: 22, weight: .bold)).foregroundStyle(SettingsStyle.text)
                Text(L("版本 ", "Version ") + appVersion + (appBuild.isEmpty ? "" : " (\(appBuild))") + (isDevBuild ? L(" · 測試版", " · Test build") : ""))
                    .font(.system(size: 13)).foregroundStyle(SettingsStyle.secondary)
                Text(L("你的 AI Agent 任務狀態與額度，螢幕頂端一眼掌握。", "Track your AI agents' live status and quotas right at the top of your screen."))
                    .font(.system(size: 13)).foregroundStyle(SettingsStyle.secondary)
            }
        }
        SettingSection(title: L("資訊", "Info")) {
            SettingRow(title: L("原始碼", "Source code")) {
                Link("github.com/huruizhi/agent-bar", destination: URL(string: "https://github.com/huruizhi/agent-bar")!)
                    .font(.system(size: 13))
            }
            SettingRow(title: L("授權", "License"), detail: L("Agent Bar 採用 MIT 授權：可以免費使用、修改、分享，也可以用在商業用途，只要保留版權和授權聲明。", "Agent Bar is MIT licensed: you can use it for free, modify it, share it and use it commercially, as long as you keep the copyright and license notice."), last: true) {
                Button(L("查看授權…", "View licenses…")) { showLicenses = true }
            }
        }
        .sheet(isPresented: $showLicenses) { LicensesView() }
    }
}

// MARK: - Connections

struct ConnectionsPage: View {
    @ObservedObject var store: TuningStore
    @ObservedObject private var usage = UsageMonitor.shared
    @State private var advanced = false
    @State private var status = ClaudeCodeLink.status()
    @State private var antigravityStatus: AntigravityLink.Status? = AntigravityLink.fastStatus()
    @State private var confirm = false
    @State private var error: String?

    private var claudeConnected: Bool { status == .connected || status == .outdated }
    private var antigravityConnected: Bool { antigravityStatus == .connected || antigravityStatus == .outdated }
    private var codexConnected: Bool { CodexWatcher.available }

    private func isConnected(_ brand: AgentBrand) -> Bool {
        switch brand {
        case .claude: return claudeConnected
        case .antigravity: return antigravityConnected
        case .codex: return codexConnected
        }
    }

    private var enabledConnectedCount: Int {
        AgentBrand.allCases.filter { isConnected($0) && store.t.shows($0) }.count
    }

    // 限制：未連接的工具強制灰態不可選（且視為關閉）；已連接的工具最多只能同時開啟 2 個（已滿 2 個時第 3 個灰掉不可開，除非先關掉其中一個）
    private func isToggleDisabled(_ brand: AgentBrand) -> Bool {
        if !isConnected(brand) { return true }
        if !store.t.shows(brand) && enabledConnectedCount >= 2 { return true }
        return false
    }

    private func toolBinding(_ brand: AgentBrand) -> Binding<Bool> {
        Binding(
            get: { isConnected(brand) && store.t.shows(brand) },
            set: { newValue in
                guard isConnected(brand) else { return }
                withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                    if newValue && enabledConnectedCount >= 2 { return }
                    store.t.setVisible(newValue, for: brand)
                }
            }
        )
    }

    private func normalizeToolSelection() {
        var next = store.t
        for brand in AgentBrand.allCases {
            // 若 Antigravity 狀態仍在載入中（nil），不要誤關使用者的開關
            if brand == .antigravity && antigravityStatus == nil { continue }
            if !isConnected(brand) && next.shows(brand) {
                next.setVisible(false, for: brand)
            }
        }
        // 若同時有 3 個已連接且都開著，保留優先的 2 個（Antigravity + Codex 或前兩個），自動關掉第 3 個
        let active = [AgentBrand.antigravity, .codex, .claude].filter { isConnected($0) && next.shows($0) }
        if active.count > 2 {
            for extra in active.dropFirst(2) {
                next.setVisible(false, for: extra)
            }
        }
        if next.toolSelection != .automatic {
            next.toolSelection = .automatic
        }
        if next != store.t {
            store.t = next
        }
    }

    var body: some View {
        SettingSection(title: L("小島顯示", "Island display")) {
            ToggleRow(title: L("收合時常駐顯示額度摘要", "Always show quota when collapsed"),
                      detail: L("關閉時平時只顯示圖示，滑鼠移上去才彈性展開額度摘要。下方最多可同時開啟兩個已連接的工具。",
                                "When off, only icons show until you hover. Up to two connected tools below can be shown at once."),
                      last: true, isOn: $store.t.showCompactQuota)
        }

        SettingSection(title: L("額度資料", "Quota data")) {
            ForEach(usage.displayedProviders) { provider in
                SettingRow(title: provider.brand.name,
                           detail: [provider.quotaSource, provider.quotaUpdatedText, provider.quotaStatus]
                            .compactMap { $0 }.joined(separator: " · ")) {
                    EmptyView()
                }
            }
            SettingRow(title: L("刷新額度", "Refresh quota"), last: true) {
                Button {
                    usage.refreshFromDisk(force: true)
                } label: {
                    ZStack {
                        Text(L("正在刷新…", "Refreshing…")).hidden().accessibilityHidden(true)
                        Text(L("立即刷新", "Refresh now")).hidden().accessibilityHidden(true)
                        Text(usage.isRefreshingQuota ? L("正在刷新…", "Refreshing…") : L("立即刷新", "Refresh now"))
                    }
                }
                .disabled(usage.isRefreshingQuota)
                .transaction { $0.animation = nil }
            }
        }

        SettingSection(title: "Claude Code",
                       footer: L("已經開著的 Claude Code 要重新開，才會開始通知小島。hook 用 macOS 內建的 python3 執行；第一次用時，系統可能會請你安裝「命令列開發工具」。", "Restart any Claude Code session that's already open before it starts reporting to the island. The hook runs with macOS's built-in python3; the first time, macOS may ask you to install the Command Line Developer Tools.")) {
            let hasClaudeHooks = claudeConnected
            SettingRow(title: title, detail: detail) {
                switch status {
                case .connected: Button(L("中斷連接", "Disconnect")) { run(ClaudeCodeLink.disconnect) }
                case .disconnected: Button(L("連接…", "Connect…")) { confirm = true }
                case .outdated: Button(L("更新連接", "Update connection")) { run(ClaudeCodeLink.connect) }
                case .noClaudeCode: Button(L("重新檢查", "Check again")) { status = ClaudeCodeLink.status(force: true) }
                }
            }
            ToggleRow(title: L("在小島顯示 Claude Code", "Show Claude Code on the island"),
                      detail: !hasClaudeHooks
                          ? L("連接後才能開啟顯示。", "Connect first to enable on the island.")
                          : (isToggleDisabled(.claude) ? L("最多同時顯示兩個工具，請先關閉另一個工具。", "Up to two tools can be shown at once.") : nil),
                      last: !hasClaudeHooks,
                      disabled: isToggleDisabled(.claude),
                      isOn: toolBinding(.claude))
            if hasClaudeHooks {
                DisclosureGroup(L("進階", "Advanced"), isExpanded: $advanced) {
                    SliderSettingRow(title: L("閒置後判定為暫停", "Mark as paused after inactivity"),
                                     detail: L("設為 0 會停用這項判定。", "Set to 0 to turn this detection off."),
                                     last: true, value: $store.t.idlePause, range: 0...60, unit: L("秒", "s"))
                }
                .font(.system(size: 13))
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
        }
        .alert(L("連接 Claude Code", "Connect Claude Code"), isPresented: $confirm) {
            Button(L("連接", "Connect")) { run(ClaudeCodeLink.connect) }
            Button(L("取消", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("會在 ~/.claude/settings.json 加上小島的 hook（UserPromptSubmit、PreToolUse、PostToolUse、Stop、SessionEnd、Notification 各一條），其他設定都不會動。寫入前會先把原檔備份成 settings.json.agent-bar-backup。", "This adds Agent Bar's hooks to ~/.claude/settings.json (one each for UserPromptSubmit, PreToolUse, PostToolUse, Stop, SessionEnd and Notification) and leaves your other settings alone. The original file is backed up to settings.json.agent-bar-backup first."))
        }
        .alert(L("沒辦法完成", "Couldn't finish"), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(L("好", "OK")) {}
        } message: { Text(error ?? "") }
        .onAppear {
            status = ClaudeCodeLink.status(force: true)
            normalizeToolSelection()
        }
        .onChange(of: status) { _, _ in normalizeToolSelection() }
        .onChange(of: antigravityStatus) { _, _ in normalizeToolSelection() }

        AntigravityConnection(
            status: $antigravityStatus,
            disabled: isToggleDisabled(.antigravity),
            limitHint: antigravityConnected && isToggleDisabled(.antigravity),
            visible: toolBinding(.antigravity)
        )

        SettingSection(title: "Codex",
                       footer: L("讀 Codex 自己寫的工作紀錄（~/.codex/sessions），不用另外設定、不花 token。紀錄格式不是公開規格，Codex 改版時可能要更新小島。",
                                 "Reads the work log Codex writes itself (~/.codex/sessions): no setup, no tokens. The log format isn't a public spec, so a Codex update may need an island update.")) {
            ToggleRow(title: L("在小島顯示 Codex", "Show Codex on the island"),
                      detail: !codexConnected
                          ? L("這台 Mac 還沒有 Codex 的紀錄，有紀錄後才能開啟。", "No Codex logs on this Mac yet.")
                          : (isToggleDisabled(.codex)
                              ? L("最多同時顯示兩個工具，請先關閉另一個工具。", "Up to two tools can be shown at once.")
                              : L("有找到 Codex。", "Codex found on this Mac.")),
                      last: true,
                      disabled: isToggleDisabled(.codex),
                      isOn: toolBinding(.codex))
        }

    }

    private var title: String {
        switch status {
        case .connected: return L("已連接 Claude Code", "Connected to Claude Code")
        case .disconnected: return L("還沒連接", "Not connected")
        case .outdated: return L("連接需要更新", "Connection needs an update")
        case .noClaudeCode: return L("找不到 Claude Code", "Claude Code not found")
        }
    }

    private var detail: String {
        switch status {
        case .connected: return L("Claude Code 做的每一步都會即時顯示在小島上。", "Every step Claude Code takes shows up on the island in real time.")
        case .disconnected: return L("按「連接」後，小島才看得到 Claude Code 正在做什麼。", "Connect so the island can see what Claude Code is doing.")
        case .outdated: return L("之前的連接指向別的位置（可能是舊版或 app 搬過家），更新後才會用這個 app 內建的 hook。", "The existing connection points somewhere else (an older version, or the app was moved). Update it to use this app's built-in hook.")
        case .noClaudeCode: return L("這台 Mac 還沒有 ~/.claude。先安裝並打開過一次 Claude Code，再回來按「重新檢查」。", "This Mac has no ~/.claude yet. Install Claude Code and open it once, then come back and click Check again.")
        }
    }

    private func run(_ f: () throws -> Void) {
        do { try f() } catch { self.error = error.localizedDescription }
        status = ClaudeCodeLink.status()
        if status == .connected && enabledConnectedCount < 2 {
            store.t.claudeVisible = true
        }
        normalizeToolSelection()
        UsageMonitor.shared.refreshFromDisk()
    }
}

private struct AntigravityConnection: View {
    @Binding var status: AntigravityLink.Status?
    let disabled: Bool
    let limitHint: Bool
    @Binding var visible: Bool
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        SettingSection(title: "Antigravity",
                       footer: L("桌面版與 CLI 共用 ~/.gemini/config/hooks.json。連接後開一個新會話，任務狀態就會顯示在小島上。", "The desktop app and CLI share ~/.gemini/config/hooks.json. Start a new conversation after connecting to show its task on the island.")) {
            SettingRow(title: title, detail: error) {
                switch status {
                case .connected:
                    Button(L("中斷連接", "Disconnect")) { Task { await update(.uninstall) } }
                        .disabled(busy)
                case .outdated:
                    Button(L("更新連接", "Update connection")) { Task { await update(.install) } }
                        .disabled(busy)
                case .disconnected, .disabled:
                    Button(L("連接", "Connect")) { Task { await update(.install) } }
                        .disabled(busy)
                default:
                    Button(L("重新檢查", "Check again")) { Task { await update(.status) } }
                        .disabled(busy)
                }
            }
            ToggleRow(title: L("在小島顯示 Antigravity", "Show Antigravity on the island"),
                      detail: (status != .connected && status != .outdated)
                          ? L("連接後才能開啟顯示。", "Connect first to enable on the island.")
                          : (limitHint ? L("最多同時顯示兩個工具，請先關閉另一個工具。", "Up to two tools can be shown at once.") : nil),
                      last: true,
                      disabled: disabled,
                      isOn: $visible)
        }
        .task { await update(.status) }
    }

    private var title: String {
        if busy { return L("正在檢查連接…", "Checking connection…") }
        switch status {
        case .connected: return L("已連接", "Connected")
        case .disconnected: return L("尚未連接", "Not connected")
        case .disabled: return L("已停用", "Disabled")
        case .outdated: return L("連接需要更新", "Connection needs an update")
        case nil: return L("連接狀態未知", "Connection status unavailable")
        }
    }

    @MainActor
    private func update(_ action: AntigravityLink.Action) async {
        busy = true
        defer { busy = false }
        do {
            let newStatus = try await Task.detached { try AntigravityLink.run(action) }.value
            status = newStatus
            if action == .install && newStatus == .connected {
                visible = true
            }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// 第三方授權：打包在 app 裡的 THIRD_PARTY_NOTICES.md（MIT 要求散布時附上原作者的版權聲明）
struct LicensesView: View {
    @Environment(\.dismiss) private var dismiss
    // 先放 Agent Bar 自己的 MIT 授權，再接用到的第三方元件授權
    private let text: String = {
        let own = Bundle.main.url(forResource: "LICENSE", withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        let third = Bundle.main.url(forResource: "THIRD_PARTY_NOTICES", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        let parts = [own.map { "# Agent Bar\n\n" + $0 }, third].compactMap { $0 }
        return parts.isEmpty ? L("找不到授權檔案。", "License file not found.") : parts.joined(separator: "\n\n")
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("授權", "Licenses")).font(.title3.bold())
            ScrollView {
                Text(text)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack { Spacer(); Button(L("完成", "Done")) { dismiss() }.keyboardShortcut(.defaultAction) }
        }
        .padding(20)
        .frame(width: 560, height: 460)
    }
}
