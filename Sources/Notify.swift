import AppKit
import UserNotifications

// 完成通知：hook/notify.py 在 notify/ 放一個小檔案（標題、內文、Terminal 分頁的 tty），這裡讀到就用系統通知發出去。
// 通知由小島自己發，顯示的是 Agent Bar 的名字和圖示；macOS 14 以上、M 系列和 Intel 都能用。
// 點通知：回到任務所在的 app——Terminal 有 tty 就切到那個分頁；其他 app（Cursor 等）就把它叫到前面。

let notifyDir = islandDataDir + "/notify"

enum DoneNotifier {
    private static var watcher: DispatchSourceFileSystemObject?
    private static var watchedFD: Int32 = -1
    private static var fallbackTimer: Timer?

    static func start() {
        ensureWatcher()
        drain()
        let t = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in
            ensureWatcher()
            drain()
        }
        t.tolerance = 5
        fallbackTimer = t
    }

    private static func ensureWatcher() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: notifyDir) {
            try? fm.createDirectory(atPath: notifyDir, withIntermediateDirectories: true)
            watcher?.cancel()
            watcher = nil
        }
        guard watcher == nil else { return }
        let fd = open(notifyDir, O_EVTONLY)
        guard fd >= 0 else { return }
        watchedFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: .main
        )
        source.setEventHandler { [weak source] in
            if let flags = source?.data, flags.contains(.delete) || flags.contains(.rename) {
                watcher?.cancel()
                watcher = nil
                ensureWatcher()
            }
            drain()
        }
        source.setCancelHandler {
            close(fd)
        }
        source.resume()
        watcher = source
    }

    private static func drain() {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: notifyDir), !files.isEmpty else { return }
        for f in files.sorted() where f.hasSuffix(".json") {
            let path = notifyDir + "/" + f
            let data = fm.contents(atPath: path)
            try? fm.removeItem(atPath: path)
            guard let data, let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            // 太舊的（小島沒開的時候留下的）就不發了
            if let ts = obj["ts"] as? Double, Date().timeIntervalSince1970 - ts > 60 { continue }
            post(title: obj["title"] as? String ?? "Claude Code",
                 body: obj["body"] as? String ?? L("完成了", "Done"),
                 tty: obj["tty"] as? String, app: obj["app"] as? String)
        }
    }

    private static func post(title: String, body: String, tty: String?, app: String?) {
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert]) { ok, _ in
            guard ok else { return }
            let n = UNMutableNotificationContent()
            n.title = title
            n.body = body
            n.threadIdentifier = "done"
            var info: [String: String] = [:]
            if let tty { info["tty"] = tty }
            if let app, !app.isEmpty { info["app"] = app }
            n.userInfo = info
            c.add(UNNotificationRequest(identifier: UUID().uuidString, content: n, trigger: nil))
        }
    }

    // 舊通知可能誤把 Agent Bar 當成來源，避免重新開啟自己。
    static func returnToTask(tty: String?, app: String?) {
        let bundle = app.flatMap { $0.isEmpty ? nil : $0 } ?? (tty == nil ? nil : "com.apple.Terminal")
        guard let bundle, bundle != Bundle.main.bundleIdentifier,
              bundle != "com.rayhu.agentbar", bundle != "com.jean.claudeisland" else { return }
        if bundle == "com.apple.Terminal", let tty {
            focusTerminalTab(tty)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    // 切到 Terminal 裡 tty 相符的分頁
    private static func focusTerminalTab(_ tty: String) {
        guard tty.range(of: "^ttys?[0-9]+$", options: .regularExpression) != nil else { return }
        let script = """
        tell application "Terminal"
            activate
            repeat with w in windows
                repeat with t in tabs of w
                    if tty of t is "/dev/\(tty)" then
                        set selected tab of w to t
                        set index of w to 1
                    end if
                end repeat
            end repeat
        end tell
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script]
        try? p.run()
    }
}
