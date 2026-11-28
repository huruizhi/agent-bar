# Agent Bar

[English](README.md) ｜ **繁體中文**

**版本 1.0.4** · macOS 14 以上 · M 系列與 Intel · [MIT 授權](LICENSE) · [變更紀錄](CHANGELOG.md)

Agent Bar 在螢幕上方顯示 Claude Code、Codex 和 Antigravity 的任務與額度。執行任務時，小島保持窄條，工具圖示會原地旋轉。背景任務完成後，圖示旁會出現綠點。

## 安裝此分支

在專案目錄執行 \`./build.sh\`，即可編譯並裝到 \`/Applications\`。Agent Bar 支援 macOS 14 以上。Hook 使用系統的 \`python3\`，首次使用可能需要安裝命令列開發工具。

## 使用小島

- 點窄條即可展開額度面板，再點頂部或小島外的區域即可收合。
- 展開後左右滑動可切換額度和執行中的任務。按右鍵可收起目前的任務。
- 按住小島頂部左右拖動可移動位置。多螢幕環境下，預設在指標碰到另一個螢幕的頂端時切換。
- 點額度面板中的「周報」，可查看和分享 Claude Code 與 Codex 的本機 token 用量。
- 在設定中可調整完成通知和音效。若能找到對應的終端機或 app，點通知即可回到任務。

## 設定

選單列的貓臉圖示 →「設定…」（⌘,）：

| 分頁 | 內容 |
| --- | --- |
| 一般 | 介面語言、登入時啟動、多螢幕切換和水平位置 |
| 工具與額度 | 自動或手動選擇最多兩個工具，管理連接、收合額度摘要、額度來源、更新時間與立即刷新 |
| 通知 | 完成標記、系統通知和音效 |
| 關於 | 版本、原始碼和授權 |

要接入 Antigravity 桌面版與 CLI，請在「工具與額度 → Antigravity」按「連接」，再開一個新的 Antigravity 會話。兩者共用 `~/.gemini/config/hooks.json` 中的[官方 hooks](https://antigravity.google/docs/hooks)。小島會顯示各會話的思考、工具執行和結束狀態。

Antigravity 額度面板會讀取已登入的 `agy` CLI 的[官方額度資料](https://antigravity.google/docs/cli/statusline/)，依模型群組顯示用量與重置時間。

選單列圖示 →「結束」（⌘Q）可以關掉；要再打開就從「應用程式」或 Spotlight 開。app 在跑的時候再打開一次，會直接跳出設定。

## 運作方式

```
Claude Code hook ──> island_hook.py（打包在 app 裡）──> ~/.claude/tools/island/sessions/<session_id>.json
                                                                        │
                                    Agent Bar（每 0.15 秒讀一次）<──┘
```

- 「連接」會在 `~/.claude/settings.json` 的 `UserPromptSubmit`、`PreToolUse`、`PostToolUse`、`Stop`、`SessionEnd`、`Notification`（`idle_prompt`）各加一條 hook，只動自己的那幾條；寫入前會備份成 `settings.json.agent-island-backup`。
- 中斷、額度用完、API 錯誤、token 數由 app 直接讀 Claude Code 的逐字稿判斷。
- 設定存在 `~/.claude/tools/island/tuning.json`。

## 隱私

- 任務狀態與使用紀錄在本機處理。Antigravity 的官方額度查詢由已登入的 CLI 處理。
- 小島將設定和任務狀態存在 `~/.claude/tools/island/`。連接 Claude Code 或 Antigravity 時，會先備份既有的設定檔，再加入小島的 hook。

## 更新、移除與回報問題

**更新：** 更新專案原始碼後，重新執行 \`./build.sh\`。過去的版本記錄見[變更紀錄](CHANGELOG.md)。

**移除：**

1. 設定 →「**連接**」→「**中斷連接**」（從 `~/.claude/settings.json` 拿掉小島的 hook，你其他的設定不會動）。
2. 設定 →「一般」→ 關掉「**登入時自動啟動**」，再從選單列圖示 →「**結束**」。
3. 把 **Agent Bar.app** 丟到垃圾桶。
4. 想清乾淨的話，再刪掉 `~/.claude/tools/island/`（小島自己的設定和狀態檔）。

**回報問題：** 到 [Issues](https://github.com/1413jean/agent-island/issues) 開一則，附上 Agent Bar 版本（設定 →「關於」）、macOS 版本、M 系列或 Intel、用的是 Claude Code 還是 Codex、你做了什麼，以及預期和實際看到的差別。公開的 issue 請不要貼私人對話、程式碼或檔案路徑。

## 開發

```sh
./build.sh                       # 測試版：編譯、裝到 /Applications、重新打開
./release.sh 1.1.0 "這版的說明"   # 改版本號、打包 zip、簽名、產生 appcast.xml、打 tag、上傳到 GitHub Releases
```

`build.sh` 裝的是**測試版**（有錄影用的示範模式、不自動更新）；`release.sh` 發佈的是大家下載的**正式版**。發佈的更新檔用 Sparkle 的 EdDSA 金鑰簽名，私鑰在發佈者的鑰匙圈（帳號 `agent-island`）；`scripts/fetch-sparkle.sh` 會把固定版本的 Sparkle 下載到 `vendor/`。`scripts/bundle.sh` 負責把程式、hook、音效包成 `.app`，上面兩個腳本都用它。

## 授權

Agent Bar 採用 [MIT 授權](LICENSE)：可以免費使用、修改、分享，也可以用在商業用途，只要保留版權和授權聲明。

用到的開源元件和它們的授權聲明見 `THIRD_PARTY_NOTICES.md`（app 內：設定 →「關於」→「查看授權…」）。
