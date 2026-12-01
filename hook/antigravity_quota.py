"""Read quota from Antigravity Desktop or the CLI status line."""

import errno
import fcntl
import http.client
import json
import os
import pty
import re
import select
import shlex
import signal
import ssl
import stat
import struct
import subprocess
import sys
import tempfile
import termios
import time
from pathlib import Path


DESKTOP_SERVICE = "/exa.language_server_pb.LanguageServerService/"
DESKTOP_BUCKETS = {"gemini-5h", "gemini-weekly", "3p-5h", "3p-weekly"}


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


def desktop_connection(registry):
    # The desktop app registers its own local connection details. Only send the
    # session token to the verified desktop language server on IPv4 loopback.
    fd = os.open(registry, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as file:
        info = os.fstat(file.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            return None
        data = json.loads(file.read(4096))
    if not isinstance(data, dict):
        return None
    pid, port, token = (data.get(key) for key in ("pid", "httpsPort", "csrfToken"))
    if (type(pid) is not int or pid <= 0 or type(port) is not int or not 0 < port < 65536
            or not isinstance(token, str) or not re.fullmatch(r"[!-~]{1,512}", token)):
        return None
    process = subprocess.check_output(["/bin/ps", "-ww", "-p", str(pid), "-o", "uid=,comm="],
                                      text=True, timeout=2).strip().split(None, 1)
    if len(process) != 2 or process[0] != str(os.getuid()) or not re.search(
            r"/Antigravity\.app/Contents/Resources/bin/language[_-]server(?:[_-][\w-]+)?$", process[1]):
        return None
    listeners = subprocess.check_output(["/usr/sbin/lsof", "-nP", "-a", "-p", str(pid),
                                         "-iTCP", "-sTCP:LISTEN", "-Fn"],
                                        text=True, stderr=subprocess.DEVNULL, timeout=2)
    return (port, token) if f"n127.0.0.1:{port}" in listeners.splitlines() else None


def desktop_request(port, token, method, body):
    # Antigravity uses a self-signed certificate on the loopback listener.
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    tls.check_hostname = False
    tls.verify_mode = ssl.CERT_NONE
    connection = http.client.HTTPSConnection("127.0.0.1", port, context=tls, timeout=3)
    try:
        connection.request("POST", DESKTOP_SERVICE + method, json.dumps(body), {
            "Content-Type": "application/json",
            "Connect-Protocol-Version": "1",
            "X-Codeium-Csrf-Token": token,
        })
        response = connection.getresponse()
        if response.status == 200:
            data = json.loads(response.read(512 * 1024))
            if isinstance(data, dict):
                return data
    except (OSError, http.client.HTTPException, ValueError):
        pass
    finally:
        connection.close()
    return {}


def desktop_buckets(payload):
    summary = payload.get("response", {})
    groups = summary.get("groups") if isinstance(summary, dict) else None
    buckets = {}
    for group in groups if isinstance(groups, list) else []:
        entries = group.get("buckets") if isinstance(group, dict) else None
        for entry in entries if isinstance(entries, list) else []:
            if not isinstance(entry, dict) or entry.get("disabled"):
                continue
            name = entry.get("bucketId")
            remaining = entry.get("remainingFraction")
            if not isinstance(name, str) or name not in DESKTOP_BUCKETS:
                continue
            if type(remaining) not in (int, float) or not 0 <= remaining <= 1:
                continue
            reset = entry.get("resetTime")
            buckets[name] = {"remaining_fraction": remaining,
                             "reset_time": reset if isinstance(reset, str) else None}
    return buckets


def fetch_desktop():
    daemon_dir = Path.home() / ".gemini/antigravity/daemon"
    for registry in daemon_dir.glob("hub_*.json"):
        try:
            endpoint = desktop_connection(registry)
        except (OSError, ValueError, subprocess.SubprocessError):
            continue
        if endpoint is None:
            continue
        buckets = desktop_buckets(desktop_request(*endpoint, "RetrieveUserQuotaSummary", {"forceRefresh": True}))
        if not buckets:
            continue
        status = desktop_request(*endpoint, "GetUserStatus", {
            "metadata": {"ideName": "antigravity", "extensionName": "antigravity", "locale": "en"},
        })
        for key in ("userStatus", "planStatus", "planInfo", "planName"):
            status = status.get(key) if isinstance(status, dict) else None
        print(json.dumps({"buckets": buckets, "plan": normalize_plan(status)}))
        return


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
    elif sys.argv[1] == "desktop":
        fetch_desktop()
    elif sys.argv[1] == "fetch":
        fetch(sys.argv[2])
