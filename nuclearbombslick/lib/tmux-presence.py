import json
import os
import select
import socket
import struct
import subprocess
import sys
import time
import uuid

CLIENT_ID = os.environ["TMUX_PRESENCE_CLIENT_ID"]
INTERVAL = float(os.environ.get("TMUX_PRESENCE_INTERVAL", "5"))
LARGE_IMAGE = os.environ.get("TMUX_PRESENCE_LARGE_IMAGE", "tmux")
HOME = os.path.expanduser("~")


def log(*args):
    print(*args, file=sys.stderr, flush=True)


class Ipc:
    def __init__(self):
        self.sock = None

    def connect(self):
        base = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
        for i in range(10):
            path = os.path.join(base, f"discord-ipc-{i}")
            if not os.path.exists(path):
                continue
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            try:
                s.connect(path)
            except OSError:
                s.close()
                continue
            self.sock = s
            self.send(0, {"v": 1, "client_id": CLIENT_ID})
            self.recv()
            log(f"connected to {path}")
            return True
        return False

    def send(self, op, payload):
        data = json.dumps(payload).encode()
        self.sock.sendall(struct.pack("<II", op, len(data)) + data)

    def recv(self):
        header = self._read(8)
        op, length = struct.unpack("<II", header)
        return op, json.loads(self._read(length) or b"{}")

    def _read(self, n):
        buf = b""
        while len(buf) < n:
            chunk = self.sock.recv(n - len(buf))
            if not chunk:
                raise ConnectionError("socket closed")
            buf += chunk
        return buf

    def set_activity(self, activity):
        self.send(1, {
            "cmd": "SET_ACTIVITY",
            "args": {"pid": os.getpid(), "activity": activity},
            "nonce": str(uuid.uuid4()),
        })
        self.recv()

    def wait(self, timeout):
        deadline = time.monotonic() + timeout
        while (left := deadline - time.monotonic()) > 0:
            ready, _, _ = select.select([self.sock], [], [], left)
            if ready:
                self.recv()

    def close(self):
        if self.sock:
            try:
                self.sock.close()
            except OSError:
                pass
        self.sock = None


def tmux(*args):
    r = subprocess.run(["tmux", *args], capture_output=True, text=True)
    if r.returncode != 0:
        return None
    return r.stdout.rstrip("\n")


def short_path(p):
    if p == HOME:
        return "~"
    if p.startswith(HOME + "/"):
        p = "~" + p[len(HOME):]
    parts = p.split("/")
    if len(parts) > 3:
        p = "…/" + "/".join(parts[-2:])
    return p


def plural(n, word):
    return f"{n} {word}" if n == 1 else f"{n} {word}s"


def clip(s, n=128):
    s = s.strip()
    if len(s) < 2:
        s = s.ljust(2)
    return s if len(s) <= n else s[: n - 1] + "…"


def build_activity():
    clients = tmux("list-clients", "-F", "#{client_activity}\t#{session_id}")
    if not clients:
        return None
    latest = max(
        (line.split("\t") for line in clients.splitlines()),
        key=lambda x: int(x[0]),
    )
    sid = latest[1]

    fmt = "\t".join([
        "#{session_name}",
        "#{session_created}",
        "#{window_index}",
        "#{session_windows}",
        "#{window_name}",
        "#{window_panes}",
        "#{pane_current_command}",
        "#{pane_current_path}",
        "#{window_zoomed_flag}",
    ])
    info = tmux("display-message", "-p", "-t", sid, fmt)
    if not info:
        return None
    (name, created, widx, nwin, wname,
     wpanes, cmd, cwd, zoomed) = info.split("\t")

    sessions = len((tmux("list-sessions", "-F", "x") or "").splitlines())
    panes = len((tmux("list-panes", "-a", "-F", "x") or "").splitlines())

    details = f"{wname} · {cmd} in {short_path(cwd)}"
    if wname == cmd:
        details = f"{cmd} in {short_path(cwd)}"
    indices = (tmux("list-windows", "-t", sid, "-F", "#{window_index}")
               or "").splitlines()
    pos = indices.index(widx) + 1 if widx in indices else int(widx) + 1
    state = f"Window {pos} of {nwin}"
    if int(wpanes) > 1:
        state += f" · {plural(int(wpanes), 'pane')}"
        if zoomed == "1":
            state += " (zoomed)"

    return {
        "details": clip(details),
        "state": clip(state),
        "timestamps": {"start": int(created) * 1000},
        "assets": {
            "large_image": LARGE_IMAGE,
            "large_text": clip(
                f"{tmux('-V') or 'tmux'} · session {name} · "
                f"{plural(sessions, 'session')}, {plural(panes, 'pane')} total"
            ),
        },
    }


def main():
    ipc = Ipc()
    last = object()
    while True:
        try:
            if ipc.sock is None:
                if not ipc.connect():
                    time.sleep(15)
                    continue
                last = object()
            activity = build_activity()
            if activity != last:
                ipc.set_activity(activity)
                last = activity
        except (OSError, ConnectionError, ValueError) as e:
            log(f"ipc error: {e}; reconnecting")
            ipc.close()
            time.sleep(5)
            continue
        try:
            ipc.wait(INTERVAL)
        except (OSError, ConnectionError, ValueError) as e:
            log(f"ipc error: {e}; reconnecting")
            ipc.close()
            time.sleep(5)


if __name__ == "__main__":
    main()
