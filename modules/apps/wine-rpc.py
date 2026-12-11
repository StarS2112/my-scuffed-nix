"""wine-rpc: show Wine/Proton games as "Playing ..." in Vesktop.

Vesktop's built-in game scanner identifies programs by their executable file. Under Wine/Proton that
is always Wine itself, so Windows games are never detected. Wine does put the game's own Windows
path into the process's argv[0] (e.g. Z:\\...\\FortniteClient-Win64-Shipping.exe), so this scans
for that, matches it against Discord's list of detectable games (the copy Vesktop downloads), and
reports each running game to Vesktop's arRPC server over the Discord IPC socket, as that game's
application. Disconnecting when the game exits clears the activity again.
"""
import json
import os
import socket
import struct
import sys
import time
import urllib.request
import uuid

SCAN_INTERVAL = 5
DB_PATHS = [
    os.path.expanduser("~/.config/vesktop/sessionData/arrpc-detectable-db.json"),
    os.path.expanduser("~/.cache/wine-rpc/detectable.json"),
]
DB_URL = "https://discord.com/api/v9/applications/detectable"
DB_MAX_AGE = 24 * 3600
# Wine's own programs, never games
WINE_DIRS = ("c:/windows/", "/share/wine/", "/xalia/")
CLK_TCK = os.sysconf("SC_CLK_TCK")


def log(*a):
    print(*a, flush=True)


# ---------------------------------------------------------------- game database
def load_db():
    for p in DB_PATHS:
        try:
            if time.time() - os.stat(p).st_mtime < DB_MAX_AGE or p == DB_PATHS[0]:
                with open(p) as f:
                    return json.load(f)
        except (OSError, ValueError):
            pass
    try:  # no fresh copy: download Discord's list ourselves
        req = urllib.request.Request(DB_URL, headers={"User-Agent": "wine-rpc"})
        data = urllib.request.urlopen(req, timeout=60).read()
        os.makedirs(os.path.dirname(DB_PATHS[1]), exist_ok=True)
        with open(DB_PATHS[1], "wb") as f:
            f.write(data)
        return json.loads(data)
    except Exception as e:
        log(f"wine-rpc: no game database ({e})")
        return []


def build_index(db):
    """exe name (lowercase, '/'-separated, may contain one parent dir) -> (app id, game name)"""
    index = {}
    for game in db:
        for ex in game.get("executables") or []:
            name = (ex.get("name") or "").lower().replace("\\", "/")
            if ex.get("os") != "win32" or ex.get("is_launcher") or not name.endswith(".exe"):
                continue
            name = name.lstrip(">")
            index.setdefault(name, (str(game["id"]), game.get("name", "?")))
    return index


# ---------------------------------------------------------------- process scan
def start_ms(pid):
    try:
        with open(f"/proc/{pid}/stat") as f:
            ticks = int(f.read().rsplit(")", 1)[1].split()[19])
        with open("/proc/uptime") as f:
            uptime = float(f.read().split()[0])
        return int((time.time() - uptime + ticks / CLK_TCK) * 1000)
    except (OSError, ValueError, IndexError):
        return int(time.time() * 1000)


def running_games(index):
    """app id -> (name, pid, start_ms) for Windows games running under Wine/Proton"""
    found = {}
    uid = os.getuid()
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            if os.stat(f"/proc/{pid}").st_uid != uid:
                continue
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                argv0 = f.read().split(b"\0", 1)[0].decode("utf-8", "replace")
        except OSError:
            continue
        path = argv0.lower().replace("\\", "/")
        if not path.endswith(".exe") or any(d in path for d in WINE_DIRS):
            continue
        parts = path.rsplit("/", 2)
        candidates = ["/".join(parts[-2:]), parts[-1]] if len(parts) > 1 else [parts[-1]]
        for c in candidates:
            hit = index.get(c)
            if hit and hit[0] not in found:
                found[hit[0]] = (hit[1], int(pid), start_ms(pid))
                break
    return found


# ---------------------------------------------------------------- Discord IPC (arRPC in Vesktop)
def ipc_path():
    base = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    for i in range(10):
        p = os.path.join(base, f"discord-ipc-{i}")
        if os.path.exists(p):
            return p
    return None


def send(sock, op, payload):
    data = json.dumps(payload).encode()
    sock.sendall(struct.pack("<II", op, len(data)) + data)


def recv(sock):
    head = sock.recv(8)
    if len(head) < 8:
        raise ConnectionError("closed")
    op, length = struct.unpack("<II", head)
    body = b""
    while len(body) < length:
        chunk = sock.recv(length - len(body))
        if not chunk:
            raise ConnectionError("closed")
        body += chunk
    return op, json.loads(body)


def announce(app_id, name, pid, start):
    path = ipc_path()
    if not path:
        return None
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(10)
    try:
        s.connect(path)
        send(s, 0, {"v": 1, "client_id": app_id})
        recv(s)  # READY
        send(s, 1, {"cmd": "SET_ACTIVITY", "nonce": str(uuid.uuid4()),
                    "args": {"pid": pid, "activity": {"timestamps": {"start": start}}}})
        recv(s)
        s.settimeout(None)
        log(f"wine-rpc: playing {name} (pid {pid}, app {app_id})")
        return s
    except (OSError, ValueError, ConnectionError) as e:
        log(f"wine-rpc: could not report {name}: {e}")
        s.close()
        return None


def main():
    index = build_index(load_db())
    log(f"wine-rpc: {len(index)} Windows game executables known")
    loaded = time.time()
    active = {}  # app id -> socket
    while True:
        if time.time() - loaded > DB_MAX_AGE:
            index, loaded = build_index(load_db()) or index, time.time()
        games = running_games(index)
        for app_id in list(active):
            if app_id not in games:
                active.pop(app_id).close()
                log(f"wine-rpc: stopped {app_id}")
        for app_id, (name, pid, start) in games.items():
            s = active.get(app_id)
            if s is not None:
                try:  # still connected? (Vesktop restarts drop the connection)
                    s.setblocking(False)
                    alive = s.recv(1, socket.MSG_PEEK) != b""
                except BlockingIOError:
                    alive = True
                except OSError:
                    alive = False
                finally:
                    s.setblocking(True)
                if alive:
                    continue
                s.close()
            s = announce(app_id, name, pid, start)
            if s:
                active[app_id] = s
            else:
                active.pop(app_id, None)
        time.sleep(SCAN_INTERVAL)


if __name__ == "__main__":
    if "--scan" in sys.argv:  # one-off check: list what would be reported
        for app_id, (name, pid, start) in running_games(build_index(load_db())).items():
            print(f"{name}  (app {app_id}, pid {pid})")
    else:
        main()
