"""Read Google Antigravity's quota fields through its CLI status-line interface."""

import errno
import fcntl
import json
import os
import pty
import select
import shlex
import signal
import struct
import sys
import tempfile
import termios
import time
from pathlib import Path


def normalize_plan(raw):
    if not isinstance(raw, str):
        return ""
    s = raw.strip()
    if not s:
        return ""
    upper = s.upper()
    for tag in ("ULTRA", "MAX", "PRO", "PLUS", "TEAM", "ENTERPRISE", "FREE"):
        if tag in upper:
            return tag
    return upper


def capture(path):
    payload = json.load(sys.stdin)
    if payload.get("product") != "antigravity":
        return
    buckets = {}
    for name, entry in (payload.get("quota") or {}).items():
        if not isinstance(entry, dict) or entry.get("disabled"):
            continue
        remaining = entry.get("remaining_fraction")
        if type(remaining) not in (int, float) or not 0 <= remaining <= 1:
            continue
        reset = entry.get("reset_time")
        buckets[name] = {"remaining_fraction": remaining,
                         "reset_time": reset if isinstance(reset, str) else None}
    if not buckets:
        return
    plan = normalize_plan(payload.get("plan_tier"))
    snapshot = {"buckets": buckets, "plan": plan}
    with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as pending:
        json.dump(snapshot, pending)
    os.replace(pending.name, path)


def stop_cli(pid):
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(pid, sig)
        except ProcessLookupError:
            pass
        deadline = time.monotonic() + 0.5
        while time.monotonic() < deadline:
            if os.waitpid(pid, os.WNOHANG)[0]:
                return
            time.sleep(0.025)


def fetch(executable):
    with tempfile.TemporaryDirectory(prefix="agent-island-quota-") as directory:
        snapshot = Path(directory) / "quota.json"
        capture_command = shlex.join(("/usr/bin/python3", str(Path(__file__).resolve()),
                                      "capture", str(snapshot)))
        settings = json.dumps({"statusLine": {"type": "command", "enabled": True,
                                               "stack_with_default": True, "command": capture_command}})

        # The supported status-line callback is available only in an interactive CLI session.
        pid, terminal = pty.fork()
        if pid == 0:
            os.chdir(directory)
            os.environ["TERM"] = "xterm-256color"
            os.execv(executable, [executable, "--settings", settings])

        try:
            fcntl.ioctl(terminal, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))
            deadline = time.monotonic() + 10
            quota_seen_at = None
            while time.monotonic() < deadline:
                if snapshot.is_file():
                    try:
                        data = json.loads(snapshot.read_text())
                    except Exception:
                        data = None
                    if isinstance(data, dict) and data.get("buckets"):
                        if quota_seen_at is None:
                            quota_seen_at = time.monotonic()
                        # plan_tier arrives ~3-4s after initial local cached quota; wait up to 5s so we get PRO/ULTRA too.
                        if data.get("plan") or (time.monotonic() - quota_seen_at) >= 5.0:
                            print(json.dumps(data))
                            return
                if select.select([terminal], [], [], 0.15)[0]:
                    try:
                        output = os.read(terminal, 8192)
                    except OSError as error:
                        if error.errno == errno.EIO:
                            break
                        raise
                    if not output:
                        break
        finally:
            stop_cli(pid)
            os.close(terminal)


if __name__ == "__main__":
    if sys.argv[1] == "capture":
        capture(Path(sys.argv[2]))
    elif sys.argv[1] == "fetch":
        fetch(sys.argv[2])
