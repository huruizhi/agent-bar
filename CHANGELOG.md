# Changelog / 變更紀錄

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
