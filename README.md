# Agent Bar

**English** ｜ [繁體中文](README.zh-TW.md)

**Version 1.0.4** · macOS 14+ · Apple silicon & Intel · [MIT License](LICENSE) · [Changelog](CHANGELOG.md)

Agent Bar shows activity and quota for Claude Code, Codex, and Antigravity near the top of your Mac's display. The strip stays narrow while tools work. Their icons spin in place, and a green dot marks finished background work.

## Install this fork

Run \`./build.sh\` from the checkout to build and install to \`/Applications\`. Agent Bar requires macOS 14 or later. The hooks use the system's \`python3\`, which may need the Command Line Tools.

## Using the island

- Click the strip to open your quota panel. Click its top again or click outside to close it.
- Swipe left or right on the open island to switch between quota and active tasks. Right-click to dismiss the current task.
- Drag the top of the island left or right to move it. On multiple displays, the default is to switch when your pointer touches the top edge of another display.
- Click **Weekly Report** in the quota panel to view and share local Claude Code and Codex token usage.
- Completion notifications and sounds can be configured in Settings. Clicking a completion notification returns to that task's terminal or app when available.

## Settings

Menu bar cat icon → **Settings…** (⌘,):

| Page | What's there |
| --- | --- |
| General | Language, launch at login, display switching and horizontal position |
| Tools & Quota | Show up to two tools automatically or choose a fixed pair. Manage connections, collapsed quota summaries, sources, update times, and manual refresh |
| Notifications | Completion badges, system notifications and sounds |
| About | Version, source code and licenses |

To connect the Antigravity desktop app and CLI, choose **Tools & Quota → Antigravity → Connect**, then start a new Antigravity conversation. Both clients load the same [official hooks](https://antigravity.google/docs/hooks) from `~/.gemini/config/hooks.json`. Agent Bar displays model activity, tool activity, and the final status for each conversation.

The Antigravity quota panel reads the signed-in `agy` CLI's [official quota data](https://antigravity.google/docs/cli/statusline/). It shows usage and reset times by model group when the CLI returns them.

Menu bar icon → **Quit** (⌘Q) closes it; open it again from Applications or Spotlight. Opening the app again while it's running brings up Settings.

## How it works

```
Claude Code hook ──> island_hook.py (bundled in the app) ──> ~/.claude/tools/island/sessions/<session_id>.json
                                                                              │
                                        Agent Bar (reads every 0.15 s) <──┘
```

- **Connect** adds one hook each to `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `Stop`, `SessionEnd` and `Notification` (`idle_prompt`) in `~/.claude/settings.json`, touching only its own entries. It backs the file up to `settings.json.agent-island-backup` before writing.
- Interruptions, usage limits, API errors and token counts are read by the app straight from Claude Code's transcript.
- Settings are stored in `~/.claude/tools/island/tuning.json`.

## Privacy

- Task states and usage logs are processed on your Mac. The signed-in Antigravity CLI handles the official quota request.
- The island stores its settings and task states in `~/.claude/tools/island/`. Connecting Claude Code or Antigravity adds the island's hooks to that client's settings and backs up any existing settings file before changing it.

## Update, uninstall and report issues

**Update:** Run \`./build.sh\` from the updated checkout. See the [Changelog](CHANGELOG.md) for previous releases.

**Uninstall:**

1. Settings → **Connections** → **Disconnect** (removes the island's hooks from `~/.claude/settings.json`; your other settings stay).
2. Settings → General → turn off **Launch at login**, then menu bar icon → **Quit**.
3. Drag **Agent Bar.app** to the Trash.
4. Optional: delete `~/.claude/tools/island/` (the island's own settings and status files).

**Report issues:** open an [Issue](https://github.com/1413jean/agent-island/issues) with your Agent Bar version (Settings → About), macOS version, Apple silicon or Intel, whether it's Claude Code or Codex, what you did, and what you expected vs. what happened. Please don't paste private conversations, code or file paths in a public issue.

## Development

```sh
./build.sh                           # test build: build, install to /Applications, relaunch
./release.sh 1.1.0 "What's new"      # bump version, zip, sign, write appcast.xml, tag, upload to GitHub Releases
```

`build.sh` makes a **test build** (demo mode for screen recordings, no auto-update); `release.sh` makes the **release build** everyone downloads. Releases are signed with a Sparkle EdDSA key stored in the publisher's Keychain (account `agent-island`); `scripts/fetch-sparkle.sh` downloads a pinned Sparkle into `vendor/`. `scripts/bundle.sh` packs the binary, hook and sounds into the `.app`; both scripts above use it.

## License

Agent Bar is released under the [MIT License](LICENSE): you can use it for free, modify it, share it and use it commercially, as long as you keep the copyright and license notice.

Open-source components it uses, and their notices, are listed in `THIRD_PARTY_NOTICES.md` (in the app: Settings → About → View licenses…).
