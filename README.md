# Agent Bar

**English** | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

<p align="center">
  <img src="./assets/readme/hero.svg" width="100%"
       alt="Agent Bar v1.0.0 four-scene animated preview: hover monitor, dual-column Antigravity and Codex quota comb meters, 7-day token report card, and completion alert">
</p>

Agent Bar pins live task activity, rate-limit quotas, and 7-day token cost reports for **Antigravity**, **Codex**, and **Claude Code** to the top edge of your Mac display. Built with Swift and AppKit, it runs locally without background servers or API keys: session states, quota snapshots, and token caches stay under your home directory.

**Version 1.2.0** · macOS 14+ · Universal (`arm64` & `x86_64`) · [Releases](https://github.com/huruizhi/agent-bar/releases) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)

## What you see

- **Collapsed strip:** Sits flush against the top edge (or MacBook notch) with icons for up to two connected tools. Icons spin smoothly while a task runs and decelerate upright to `0°` when finished; a green badge marks unread background completions, and an edge glow signals unread completions or quota warnings.
- **Hover summary:** Resting the pointer on the strip expands it horizontally with a spring transition to reveal headline quota usage and reset countdowns (for Antigravity, the strip tracks Gemini window usage).
- **Quota panel:** Clicking the strip opens aligned side-by-side comb meters, subscription plan tags (`PRO`, `MAX`, `ULTRA`), reset timers, sync status, and a **Weekly Report** trigger.
- **Weekly token report:** Aggregates the last 7 local days across enabled tools—total tokens, estimated API cost in USD, provider split bar, 7-day histogram, deduplicated Top 3 base models, lifetime rank, and `2x` PNG copy/export.

Verified local output from `AgentBar --weekly-report-dump`:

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

## How it works

<p align="center">
  <img src="./assets/readme/architecture.svg" width="100%"
       alt="Architecture diagram from Antigravity, Codex, and Claude Code local files through ~/.claude/tools/island/ caches to Agent Bar.app">
</p>

Agent Bar combines three local telemetry paths without intercepting network traffic:

| Agent | Activity source | Quota & token source | Setup |
| --- | --- | --- | --- |
| **Antigravity** | Lifecycle hooks in `~/.gemini/config/hooks.json` | Quotas from the running desktop app, with signed-in `agy` CLI as a fallback. Token usage from `~/.gemini/antigravity*/brain/**/transcript.jsonl`. | Click **Connect** in Settings |
| **Codex** | Read-only file watcher on `~/.codex/sessions/**/*.jsonl` | Official `rate_limits` events & `token_count` deltas in session logs | Automatic when `~/.codex/sessions` exists |
| **Claude Code** | Lifecycle hooks in `~/.claude/settings.json` | Local 5h / 7d token estimates & transcripts in `~/.claude/projects/**/*.jsonl` | Click **Connect** in Settings |

Quota snapshots are cached in `~/.claude/tools/island/quota-cache.json` so opening the panel renders immediately without blocking on a CLI probe; background refreshes run silently every 15 minutes (or immediately when a bucket crosses its reset timestamp). Weekly token totals are cached incrementally by file `mtime` and byte size in `weekly-report-cache.json`.

## Install and first run

### Option A: Download release archive

1. Download [`Agent-Bar-1.2.0.zip`](https://github.com/huruizhi/agent-bar/releases/download/v1.2.0/Agent-Bar-1.2.0.zip) from [GitHub Releases](https://github.com/huruizhi/agent-bar/releases/latest) and move **Agent Bar.app** to `/Applications`.
2. Because the binary uses ad-hoc code signing rather than an Apple Developer ID certificate, clear the quarantine attribute once before opening:

```sh
xattr -cr "/Applications/Agent Bar.app"
open -a "/Applications/Agent Bar.app"
```

### Option B: Build from source

Requires Xcode or the Command Line Tools (`swiftc` and `/usr/bin/python3`):

```sh
git clone https://github.com/huruizhi/agent-bar.git
cd agent-bar
./build.sh
```

### First-use checklist

1. **Connect your agents:** Right-click the top-edge bar → **Settings…** (`⌘,`) → **Tools & Quota**. Click **Connect** under **Antigravity** or **Claude Code** (existing config files are backed up before hook entries are written). **Codex** is detected automatically.
2. **Enable up to two active tools:** Toggle on up to two connected tools. Unconnected tools and any third tool remain disabled until a slot is freed.
3. **Position the bar:** Drag the bar left or right along the top edge to avoid menu bar items; right-click the bar → **Center** (or **Settings → General → Center**) to reset.

## Controls

| Interaction | Behavior |
| --- | --- |
| **Left-click bar** | Toggle the expanded quota panel (clicking outside closes it) |
| **Drag bar horizontally** | Move along the top edge; offset is saved in `tuning.json` |
| **Two-finger horizontal swipe** | Switch between active task cards and the quota page |
| **Right-click bar** | Open context menu (Center, dismiss current task, Weekly Report, Settings, About, Quit) |
| **Click sync timestamp** | Trigger an immediate background quota refresh |

## Compatibility and known limits

- **System requirements:** macOS 14 Sonoma or later (`arm64` and `x86_64`). Hooks run with `/usr/bin/python3`.
- **Two-provider display:** Both the collapsed bar and the quota panel show at most two connected providers simultaneously; the weekly report compares the active pair.
- **Quota accuracy:** Codex and Antigravity report account-level percentages and reset timestamps from official local payloads. Claude Code does not write official remaining-quota percentages to local logs, so its 5-hour and weekly comb meters reflect weighted local token budgets, while its weekly report counts exact transcript tokens.
- **API cost estimates:** Weekly USD figures price input, output, cache-write, and cache-read tokens against public standard API rates for comparison; subscription fees and long-context surcharges are excluded.

## Repository layout

```text
.
├── Sources/              # Swift & SwiftUI app, quota monitor, settings, weekly report
├── hook/                 # Bundled Python hooks for Claude Code, Antigravity, and notifications
├── app/                  # Info.plist and multi-resolution AppIcon.icns
├── scripts/bundle.sh     # Single-arch DEV or Universal release .app packager
├── build.sh              # Local build, signature check, atomic /Applications install
└── release.sh            # Version bump, Universal zip archive, git tag, GitHub Release
```

## Uninstall

1. Open **Settings → Tools & Quota** and click **Disconnect** on Antigravity and Claude Code to remove hook entries cleanly.
2. Open **Settings → General**, turn off **Launch at login**, then right-click the bar → **Quit Agent Bar**.
3. Move `/Applications/Agent Bar.app` to the Trash, and optionally remove `~/.claude/tools/island/`.

## License

Released under the [MIT License](LICENSE). Third-party audio notices are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
