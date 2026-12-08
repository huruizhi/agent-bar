# Changelog / 變更紀錄

## 1.2.1 — 2026-12-08

- **Daily totals in the weekly report.** Every bar shows its token count, including zero. The chart marks today separately, highlights the busiest day, and labels the total as usage over the last seven days.
  **周報顯示每日用量。** 每根柱子上方都標出當天的 Token 數量，沒有用量時顯示 0。圖表會標出今天並高亮用量最高的一天，總量標題也改為「近 7 天 Token 用量」。
- **Corrected Codex notification destinations.** Completion notifications from Orca and Codex Desktop now target the app where the task ran. Notifications with an invalid destination no longer try to reopen Agent Bar itself.
  **修正 Codex 完成通知的跳轉。** Orca 和 Codex 桌面版的任務通知會帶回任務所在的應用程式。目的地無效時，Agent Bar 會略過跳轉。

## 1.2.0 — 2026-12-01

- **Read quotas from Antigravity Desktop.** Agent Bar tries the running desktop app first and falls back to a signed-in `agy` CLI when desktop quotas are unavailable. If the desktop app supplies quota data, you can see your five-hour and weekly limits without installing the CLI.
  **支援從 Antigravity 桌面版讀取額度。** Agent Bar 會先讀取正在執行的桌面版，讀不到時再使用已登入的 `agy` CLI。桌面版有提供額度資料時，只裝桌面版就能查看 5 小時與每週額度。
- **See where quota data came from.** Open **Settings → Quota data** to see the source of the displayed Antigravity snapshot and when it was last updated.
  **查看額度來源。** 在「設定 → 額度資料」可查看目前顯示的 Antigravity 額度來自桌面版或 CLI，以及最後更新時間。

## 1.1.0 — 2026-11-30

- **Hourly and weekly quotas in one row.** When a tool reports both windows, Agent Bar displays them side by side in the compact bar and dims the weekly figures. The bar takes up less space at the top of the screen.
  **在同一行查看短週期與每週額度。** 工具提供兩種週期時，Agent Bar 會在頂端窄條並排顯示，並將每週用量調暗。收合時也縮減了窄條的寬度。
- **Center the bar with a right-click.** Choose **Center** from the context menu to return Agent Bar to the top center of the screen.
  **用右鍵選單把窄條移回中央。** 在 Agent Bar 上按右鍵並選擇「置中」，即可移回螢幕頂端中央。
- **Updated setup guides and demos.** The README now includes a Simplified Chinese edition and animated previews in all three languages. The **About** panel links to the Agent Bar repository.
  **更新安裝指南和操作示範。** README 新增簡體中文版，三種語言的版本都加入操作動畫。「關於」頁也更新了原始碼連結。
- **Release packaging.** The release script publishes to the repository configured as Git's `origin` and packages the app from a temporary directory.
  **更新發佈流程。** 發佈腳本會在暫存目錄打包，並將發行版上傳到 Git 的 `origin` 所指向的儲存庫。

## 1.0.0 — 2026-11-29

Initial release of **Agent Bar**. / **Agent Bar** 首個正式版本。

- **Top-edge bar & movable layout:** Pinned flush against the top edge of the display (or MacBook notch) with spring hover expansion and horizontal drag-to-move positioning.
  **貼頂靈動窄條與自由拖動：** 貼合螢幕最上緣（或 MacBook 瀏海），支援滑鼠懸停彈性展開額度摘要，並可按住左右自由拖動位置。
- **Unified multi-agent quota dashboard:** Side-by-side comb meters, subscription plan tags (`PRO`, `MAX`, `ULTRA`), and persistent local quota caching (`quota-cache.json`) for **Antigravity**, **Codex**, and **Claude Code** (up to two active tools simultaneously).
  **多工具並排額度看板：** 支援 **Antigravity**、**Codex** 與 **Claude Code**（最多同時開啟兩個已連接工具），提供對齊的梳狀刻度條、訂閱等級徽章與本機持久化額度快取。
- **Shareable 7-day token report:** Aggregates local usage across enabled agents—total tokens, estimated API cost in USD, provider split bar, 7-day histogram, deduplicated Top 3 base models, lifetime rank, and `2x` PNG copy/export.
  **七日 Token 周報與分享：** 統計本機真實日誌的近 7 天消耗量、折合公開 API 費用、工具佔比、每日柱狀圖、Top 3 基礎模型與累計段位，支援拷貝與匯出 `2x` PNG 圖片。
- **Clean native interaction:** Smooth upright icon deceleration (`0°`), right-click context menu on the bar, and native macOS `arm64` + `x86_64` Universal build for macOS 14+.
  **純淨原生體驗：** 圖示停止旋轉時自動順向回正、支援右鍵管理選單（周報／設定／關於／結束），提供 macOS 14+ 雙架構原生執行檔。
