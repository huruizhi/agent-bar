"""Send Antigravity lifecycle events to Agent Island's local session reader."""

import fcntl
import json
import os
import shlex
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path
from uuid import UUID


ISLAND_DIR = Path.home() / ".claude/tools/island"
HOOKS_CONFIG = Path.home() / ".gemini/config/hooks.json"
BRAIN_DIR = Path.home() / ".gemini/antigravity/brain"
INSTALLED_HOOK = ISLAND_DIR / "antigravity_hook.py"
HOOK_GROUP = "agent-island"
TOOL_EVENTS = {"PreToolUse", "PostToolUse"}
EVENTS = ("PreInvocation", "PreToolUse", "PostToolUse", "Stop")
FINISHED_PHASES = {"done", "error", "paused"}

TOOLS = {
    "run_command": ("running", "Running command"),
    "read_file": ("reading", "Reading file"),
    "view_file": ("reading", "Reading file"),
    "list_dir": ("reading", "Listing files"),
    "find_by_name": ("reading", "Searching files"),
    "grep_search": ("reading", "Searching code"),
    "search_web": ("reading", "Searching web"),
    "read_url_content": ("reading", "Reading page"),
    "write_file": ("working", "Writing file"),
    "write_to_file": ("working", "Writing file"),
    "edit_file": ("working", "Editing file"),
    "replace_file_content": ("working", "Editing file"),
    "multi_replace_file_content": ("working", "Editing file"),
    "invoke_subagent": ("working", "Delegating"),
    "run_workflow": ("working", "Running workflow"),
    "search_marketplace": ("reading", "Searching plugins"),
    "ask_question": ("thinking", "Waiting for answer"),
}


def atomic_write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        temporary = Path(file.name)
        try:
            file.write(content)
            file.close()
            os.replace(temporary, path)
        finally:
            temporary.unlink(missing_ok=True)


def read_object(path):
    try:
        value = json.loads(path.read_bytes())
    except FileNotFoundError:
        return {}
    if not isinstance(value, dict):
        raise ValueError(f"Expected a JSON object in {path}")
    return value


def write_object(path, value):
    atomic_write(path, (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode())


def hook_group():
    entry = {}
    for event in EVENTS:
        command = shlex.join(("/usr/bin/python3", str(INSTALLED_HOOK), event))
        handler = {"type": "command", "command": command, "timeout": 5}
        entry[event] = [{"matcher": "", "hooks": [handler]}] if event in TOOL_EVENTS else [handler]
    return entry


def save_hooks(hooks):
    if HOOKS_CONFIG.is_file():
        backup = HOOKS_CONFIG.with_name(HOOKS_CONFIG.name + ".agent-island-backup")
        atomic_write(backup, HOOKS_CONFIG.read_bytes())
    write_object(HOOKS_CONFIG, hooks)


def configure(action):
    hooks = read_object(HOOKS_CONFIG)
    expected = hook_group()
    if HOOK_GROUP in hooks:
        group = hooks[HOOK_GROUP]
        if not isinstance(group, dict) or {k: v for k, v in group.items() if k != "enabled"} != expected:
            raise ValueError(f"Found an independently configured '{HOOK_GROUP}' group in {HOOKS_CONFIG}")
    else:
        group = None

    source = Path(__file__).read_bytes()
    if action == "status":
        if group is None:
            return "disconnected"
        if group.get("enabled") is False:
            return "disabled"
        if not INSTALLED_HOOK.is_file() or INSTALLED_HOOK.read_bytes() != source:
            return "outdated"
        return "connected"

    if action == "install":
        atomic_write(INSTALLED_HOOK, source)
        if group is None or group.get("enabled") is False:
            hooks[HOOK_GROUP] = expected
            save_hooks(hooks)
        return "connected"

    if group is not None:
        del hooks[HOOK_GROUP]
        save_hooks(hooks)
    return "disconnected"


def extract_detail(tool, args):
    if not isinstance(args, dict):
        return ""
    if tool in {"read_file", "view_file", "write_file", "write_to_file", "edit_file", "replace_file_content", "multi_replace_file_content"}:
        p = args.get("Path") or args.get("TargetFile") or args.get("file_path") or ""
        return Path(str(p)).name if p else ""
    if tool == "run_command":
        return str(args.get("toolSummary") or args.get("CommandLine") or "")[:56]
    if tool in {"grep_search", "find_by_name"}:
        return str(args.get("Query") or args.get("Pattern") or "")[:48]
    if tool == "search_web":
        return str(args.get("query") or "")[:48]
    if tool == "invoke_subagent":
        return str(args.get("Role") or args.get("TypeName") or "")[:48]
    return ""


def turn_output_tokens(session_id, since):
    transcript = BRAIN_DIR / str(session_id) / ".system_generated/logs/transcript.jsonl"
    try:
        size = transcript.stat().st_size
        with transcript.open("rb") as fh:
            fh.seek(max(0, size - 250_000))
            tail = fh.read().decode("utf-8", "ignore")
    except OSError:
        return 0

    total = 0
    for line in tail.splitlines():
        if '"output_tokens"' not in line:
            continue
        try:
            rec = json.loads(line)
            ts = datetime.fromisoformat(str(rec.get("created_at", "")).replace("Z", "+00:00")).timestamp()
            if ts >= since - 2:
                total += int(rec.get("output_tokens") or 0)
        except (ValueError, TypeError):
            continue
    return total


def describe(event, payload, previous):
    if event == "PreToolUse":
        tc = payload.get("toolCall") or {}
        tool = tc.get("name", "")
        if tool in {"update_focus", "update_steps"}:
            args = tc.get("arguments") or tc.get("args") or {}
            focus = args.get("focus", "") if isinstance(args, dict) else ""
            return previous.get("phase", "thinking"), previous.get("label", "Thinking"), str(focus)[:56]
        phase, label = TOOLS.get(tool, ("working", "Calling tool"))
        args = tc.get("arguments") or tc.get("args") or tc.get("input") or {}
        if isinstance(args, str):
            try:
                args = json.loads(args)
            except ValueError:
                args = {}
        return phase, label, extract_detail(tool, args)
    if event == "PostToolUse" and previous.get("phase") in FINISHED_PHASES:
        return None
    if event != "Stop":
        return "thinking", "Thinking", ""

    reason = str(payload.get("terminationReason", "")).lower()
    if reason == "error" or payload.get("error"):
        return "error", "Error", ""
    if reason in {"cancelled", "canceled", "user_cancelled", "user_canceled", "aborted"}:
        return "paused", "Paused", ""
    if payload.get("fullyIdle") is False:
        return "working", "Background tasks", ""
    if reason in {"model_stop", "no_tool_call"}:
        return "done", "Done", ""
    return "paused", "Stopped", ""


def record_event(event, payload):
    session_id = UUID(payload["conversationId"])
    path = ISLAND_DIR / "sessions" / f"antigravity-{session_id}.json"
    ISLAND_DIR.mkdir(parents=True, exist_ok=True)
    with (ISLAND_DIR / "antigravity.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        previous = read_object(path)
        current = describe(event, payload, previous)
        if current is None:
            return

        phase, label, detail = current
        now = time.time()
        workspaces = payload.get("workspacePaths") or []
        project = Path(workspaces[0]).name if workspaces else previous.get("project", "")
        since = previous.get("since", now)
        if event == "PreInvocation" or (event == "PreToolUse" and previous.get("phase") in FINISHED_PHASES):
            since = now
        out_tokens = turn_output_tokens(session_id, since)
        write_object(path, {
            "phase": phase,
            "label": label,
            "detail": detail or ("" if event != "PostToolUse" else previous.get("detail", "")),
            "title": f"Antigravity · {project}" if project else "Antigravity",
            "project": project,
            "since": since,
            "outTokens": out_tokens,
            "ts": now,
        })


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: antigravity_hook.py status | install | uninstall | EVENT")
    action = sys.argv[1]
    if action in {"status", "install", "uninstall"}:
        try:
            print(configure(action))
        except (OSError, ValueError) as error:
            raise SystemExit(str(error)) from error
        return
    if action not in EVENTS:
        raise SystemExit(f"Unknown Antigravity hook event: {action}")

    try:
        record_event(action, json.load(sys.stdin))
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        pass
    # The display observes tool activity while delegating to Antigravity's own permission policy.
    print('{"decision":"allow"}' if action == "PreToolUse" else "{}")


if __name__ == "__main__":
    main()
