# Agent Bar

**English** | [繁體中文](README.zh-TW.md)

<p align="center">
  <img src="./assets/readme/hero.svg" width="100%"
       alt="Agent Bar overview showing live Antigravity and Codex quota comb meters pinned to the top edge of a macOS display">
</p>

Agent Bar pins live task activity, rate-limit quotas, and 7-day token cost reports for **Antigravity**, **Codex**, and **Claude Code** to the top edge of your Mac display. It runs as a native Swift and AppKit overlay with zero background servers: session states, quota snapshots, and usage caches stay on disk under your home directory.

**Requirements:** macOS 14+ · Apple silicon or Intel · Xcode Command Line Tools (`swiftc` and system `python3`) · [MIT License](LICENSE)

## What you see

- **Collapsed strip:** Sits flush against the top edge (or MacBook notch) with icons for up to two active tools. Icons spin smoothly while a task runs and decelerate upright to `0°` when finished; a green badge and bottom-edge glow mark unread background completions, and an amber-red edge glow highlights quota warnings or errors.
- **Hover summary:** Resting the pointer on the strip expands it horizontally with a spring transition to reveal headline quota usage and reset countdowns (for Antigravity, the strip tracks Gemini window usage).
- **Quota panel:** Clicking the strip opens side-by-side comb meters, subscription plan tags (`PRO`, `MAX`, `ULTRA`), reset timers, sync status, and a one-click **Weekly Report** trigger.
- **Weekly token report:** Aggregates the last 7 local days across enabled tools—total tokens, estimated API cost in USD, provider split bar, daily histogram, deduplicated Top 3 base models, lifetime rank, and `2x` PNG copy/export.

Example local verification output from a development build (`--weekly-report-dump`):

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

Agent Bar combines three local telemetry paths without intercepting network traffic or requiring API keys:

| Agent | Activity source | Quota & token source | Setup required |
| --- | --- | --- | --- |
| **Antigravity** | Lifecycle hooks in `~/.gemini/config/hooks.json` | Signed-in `agy` CLI `statusLine` payload + `~/.gemini/antigravity*/brain/**/transcript.jsonl` | Click **Connect** in Settings |
| **Codex** | Read-only file watcher on `~/.codex/sessions/**/*.jsonl` | Official `rate_limits` events & `token_count` deltas in session logs | Automatic when `~/.codex/sessions` exists |
| **Claude Code** | Lifecycle hooks in `~/.claude/settings.json` | Local 5h / 7d token estimates from `~/.claude/projects/**/*.jsonl` | Click **Connect** in Settings |

Quota snapshots are persisted in `~/.claude/tools/island/quota-cache.json` so opening the panel renders immediately without spawning a blocking CLI probe; background refreshes run silently every 15 minutes (or on demand when clicking the sync status). Weekly token totals are cached incrementally by file modification time and byte size in `weekly-report-cache.json`.

## Install and first run

Build from source and install `/Applications/Agent Bar.app`:

```sh
git clone git@github.com:huruizhi/agent-island.git
cd agent-island
./build.sh
```

First-use checklist:

1. **Connect your agents:** Right-click the top-edge bar → **Settings…** (`⌘,`) → **Tools & Quota**. Click **Connect** under **Antigravity** or **Claude Code** (existing config files are backed up before hook entries are written). **Codex** is detected automatically.
2. **Choose up to two active tools:** Toggle on up to two connected tools. Unconnected tools and any third tool remain disabled until an active slot is freed.
3. **Position the bar:** Drag the bar left or right along the top edge of your screen to clear menu bar items; use **Settings → General → Center** to reset its offset.
4. **Manage or quit:** Right-click the bar at any time for **Weekly Report…**, **Settings…**, **About**, or **Quit Agent Bar** (`⌘Q` also works from Settings or Weekly Report).

## Settings and controls

| Interaction | Behavior |
| --- | --- |
| **Left-click bar** | Toggle the expanded quota panel (clicking outside closes it) |
| **Drag bar horizontally** | Reposition along the top edge; persisted in `tuning.json` |
| **Two-finger horizontal swipe** | Flip between active task cards and the quota page |
| **Right-click bar** | Open context menu (dismiss current task, Weekly Report, Settings, About, Quit) |
| **Click sync timestamp** | Trigger an immediate background quota refresh |

## Compatibility and known limits

- **macOS 14 Sonoma or later** is required (`arm64` and `x86_64`). Building from source requires `swiftc` from Xcode or the Command Line Tools.
- **Two-provider display:** Both the collapsed bar and the quota panel show at most two connected providers simultaneously; the weekly report follows the active pair.
- **Quota accuracy:** Codex and Antigravity report account-level percentages and reset timestamps from their official local payloads. Claude Code does not write official remaining-quota percentages to local logs, so its 5-hour and weekly bars reflect weighted local token budgets, while its weekly report reflects exact transcript token counts and standard API list pricing.
- **API cost estimates:** Weekly USD figures price input, output, cache-write, and cache-read tokens against standard public API rates for comparison; subscription billing and long-context surcharges are not modeled.

## Uninstall

1. Open **Settings → Tools & Quota** and click **Disconnect** on Antigravity and Claude Code to remove hook entries cleanly.
2. Open **Settings → General**, turn off **Launch at login**, then right-click the bar → **Quit Agent Bar**.
3. Move `/Applications/Agent Bar.app` to the Trash.
4. Optional: remove `~/.claude/tools/island/` to delete cached state and preferences.

## Development

```sh
./build.sh                           # DEV build: compile, verify signature, install to /Applications, relaunch
./scripts/bundle.sh build/"Agent Bar.app"   # Release-mode bundle without installing
./release.sh 1.1.0 "Release notes"   # Universal binary, zip archive, git tag, and GitHub Release
```

## License

Released under the [MIT License](LICENSE). Third-party notices are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
