# Agent Bar

[English](README.md) | [简体中文](README.zh-CN.md) | **繁體中文**

<p align="center">
  <img src="./assets/readme/hero.zh-TW.svg" width="100%"
       alt="Agent Bar v1.0.0 四幕動態展示：呈現於 macOS 螢幕頂端懸停速覽、展開雙欄梳狀額度看板、彈出七日 Token 周報卡與任務完成提醒">
</p>

Agent Bar 將 **Antigravity**、**Codex** 與 **Claude Code** 的即時任務狀態、限額進度與最近 7 天的 Token 費用周報固定在 Mac 螢幕最頂端。採用原生 Swift 與 AppKit 開發，不依賴任何外部伺服器或 API Key，所有工作階段狀態、額度快照與統計快取皆儲存在本機目錄下。

**版本 1.2.1** · macOS 14+ · 雙架構原生（`arm64` & `x86_64`） · [Releases 下載](https://github.com/huruizhi/agent-bar/releases) · [變更紀錄](CHANGELOG.md) · [MIT 授權](LICENSE)

## 介面與核心呈現

- **頂端收合窄條：** 緊貼螢幕最上緣（或 MacBook 瀏海），同時展示最多兩個已連接工具。任務執行時圖示平滑旋轉，結束後順向減速回正至 `0°` 豎直角度；背景任務完成未讀時亮起綠點提醒，底邊細光條提示未讀完成或限額異常。
- **滑鼠懸停摘要：** 指標停在窄條上時以彈簧動畫向兩側伸展，顯示各工具當前額度百分比與重置倒數（Antigravity 在窄條固定展示 Gemini 模型額度）。
- **雙欄額度看板：** 點擊窄條展開水平對齊的並排梳狀刻度條、訂閱等級標籤（`PRO`、`MAX`、`ULTRA`）、重置時間、同步狀態與「**周報**」入口。
- **七日 Token 周報：** 彙整最近 7 天本機日誌的總 Token 消耗、折合公開 API 美元費用、雙工具佔比條、每日長條圖、去除思考檔位後綴並合併計數的 Top 3 基礎模型與累計段位，支援一鍵拷貝或儲存 `2x` 高解析度 PNG（`720×940`）。

開發版（`AgentBar --weekly-report-dump`）本機驗證輸出範例：

```json
{
  "pair": ["antigravity", "codex"],
  "weekly_tokens": 1462328992,
  "estimated_usd": 235.05,
  "lifetime_tokens": 2497005810,
  "models": [
    { "model": "gpt-6.2-sol", "provider": "codex", "tokens": 1399212733, "estimated_usd": 212.67 },
    { "model": "gpt-6.1-sol", "provider": "codex", "tokens": 40172929, "estimated_usd": 7.94 },
    { "model": "gemini-4-carbon", "provider": "antigravity", "tokens": 16651089, "estimated_usd": 10.89 }
  ]
}
```

## 運作機制

<p align="center">
  <img src="./assets/readme/architecture.svg" width="100%"
       alt="資料流架構圖：Antigravity、Codex 與 Claude Code 本機檔案經由 ~/.claude/tools/island/ 快取交由 Agent Bar.app 呈現">
</p>

Agent Bar 透過三條純本機路徑收集狀態與用量，不攔截網路流量：

| 工具 | 任務狀態來源 | 額度與 Token 統計來源 | 連接方式 |
| --- | --- | --- | --- |
| **Antigravity** | `~/.gemini/config/hooks.json` 官方生命週期 hook | 額度優先從正在執行的桌面版讀取，讀不到時使用已登入的 `agy` CLI。Token 用量來自 `~/.gemini/antigravity*/brain/**/transcript.jsonl`。 | 於設定頁點擊「連接」 |
| **Codex** | 唯讀監聽 `~/.codex/sessions/**/*.jsonl` | 日誌內官方 `rate_limits` 百分比與 `token_count` 增量 | 偵測到目錄即自動啟用 |
| **Claude Code** | `~/.claude/settings.json` 生命週期 hook | `~/.claude/projects/**/*.jsonl` 逐字稿本機估算與明細 | 於設定頁點擊「連接」 |

額度快照持久化於 `~/.claude/tools/island/quota-cache.json`，展開看板時直接秒讀本機快取渲染，不阻塞等待 CLI；背景每 15 分鐘靜默更新（任一視窗跨過重置時間點時自動提前刷新）。周報統計按檔案修改時間與大小增量快取於 `weekly-report-cache.json`。

## 安裝與首次設定

### 方式一：直接下載安裝包

1. 從 [GitHub Releases](https://github.com/huruizhi/agent-bar/releases/latest) 下載 [`Agent-Bar-1.2.1.zip`](https://github.com/huruizhi/agent-bar/releases/download/v1.2.1/Agent-Bar-1.2.1.zip)，解壓後將 **Agent Bar.app** 移至 `/Applications`。
2. 應用程式採用本機自簽名（未綁定付費 Apple Developer ID 憑證），首次啟動前清除一次隔離屬性即可正常打開：

```sh
xattr -cr "/Applications/Agent Bar.app"
open -a "/Applications/Agent Bar.app"
```

### 方式二：從原始碼編譯安裝

需安裝 Xcode 或命令列開發工具（提供 `swiftc` 與 `/usr/bin/python3`）：

```sh
git clone https://github.com/huruizhi/agent-bar.git
cd agent-bar
./build.sh
```

### 首次使用步驟

1. **連接工具：** 在螢幕頂端小島按右鍵 →「**設定…**」（`⌘,`）→「**工具與額度**」，為 **Antigravity** 或 **Claude Code** 點擊「連接」（寫入前會自動備份原設定檔）；**Codex** 會自動偵測本機紀錄。
2. **開啟最多兩個顯示工具：** 開啟最多兩個已連接的工具開關；未連接的工具與第三個工具會自動置灰停用。
3. **調整水平位置：** 按住頂端小島左右拖動即可避開選單列圖示；在小島按右鍵選擇「**置中**」（或前往「設定 → 一般 → 置中」）可一鍵恢復正中央。

## 互動一覽

| 操作 | 行為 |
| --- | --- |
| **左鍵點擊小島** | 展開／收合額度看板（點擊外部區域自動收合） |
| **按住頂部左右拖動** | 沿螢幕最頂端水平移動並自動儲存偏移量 |
| **雙指左右滑動** | 在執行中的任務卡片與額度看板之間切換 |
| **右鍵點擊小島** | 彈出管理選單（置中、收起目前任務、周報、設定、關於、結束） |
| **點擊右下角同步時間** | 立即觸發一次背景額度同步 |

## 相容性與已知限制

- **系統環境：** 支援 macOS 14 Sonoma 以上（原生支援 Apple Silicon `arm64` 與 Intel `x86_64`）；Hook 腳本使用系統內建 `/usr/bin/python3`。
- **雙工具並排上限：** 收合窄條、額度看板與周報對比條最多同時展示兩個已連接工具。
- **額度計算差異：** Codex 與 Antigravity 顯示官方介面回傳的帳戶級額度百分比與重置時間；Claude Code 因本機日誌不含官方剩餘額度百分比，看板刻度條為本機加權預算估算，而周報則精確統計逐字稿中的實際 Token 明細。
- **API 費用估算：** 周報美元金額依各模型公開標準 API 單價（Input / Output / Cache Write / Cache Read）折算供對照參考，不包含訂閱月費與超長上下文加價。

## 專案結構

```text
.
├── Sources/              # Swift & SwiftUI 主程式、額度監控、設定面板與周報統計
├── hook/                 # 隨 app 打包的 Claude Code / Antigravity / 通知 Python 腳本
├── app/                  # Info.plist 與多解析度 AppIcon.icns
├── scripts/bundle.sh     # 單架構開發版與雙架構正式版 .app 打包腳本
├── build.sh              # 本機編譯、簽名驗證與 /Applications 原子替換安裝
└── release.sh            # 版本號更新、雙架構打包壓縮、Git 打標與 GitHub Release 發佈
```

## 移除方式

1. 打開「設定 → 工具與額度」，對已連接的 Antigravity 與 Claude Code 點擊「**中斷連接**」移除 hook。
2. 打開「設定 → 一般」關閉「登入時自動啟動」，接著在小島按右鍵選擇「**結束 Agent Bar**」。
3. 將 `/Applications/Agent Bar.app` 移至廢紙簍；如需徹底清理快取可一併刪除 `~/.claude/tools/island/`。

## 授權

採用 [MIT 授權](LICENSE) 發佈。第三方音效授權聲明列於 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
