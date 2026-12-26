#!/usr/bin/env python3
"""
island-events.py — Single event-driven daemon feeding DynamicIsland.qml.
Emits compact JSON lines on stdout with near-zero idle CPU.

Events emitted:
  {"type":"voxtype","state":"idle"|"recording"|"streaming"|"transcribing"}
  {"type":"volume","pct":int,"muted":bool,"init":bool}
  {"type":"mic","pct":int,"muted":bool,"init":bool}
  {"type":"keymap","lang":"EN"|"AR"}
  {"type":"bt","connected":bool,"name":str,"battery":int,"icon":str,"init":bool}
  {"type":"recording","active":bool}
  {"type":"toggle","kind":"nightlight"|"awake","active":bool,"init":bool}
  {"type":"power","profile":"performance"|"balanced"|"power-saver","init":bool}
"""

import ctypes
import json
import os
import re
import signal
import socket
import subprocess
import sys
import threading
import time

UID = os.getuid()
RUNTIME_DIR = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{UID}")
HYPR_SIG = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
VOX_DIR = os.path.join(RUNTIME_DIR, "voxtype")
VOX_STATE = os.path.join(VOX_DIR, "state")

_emit_lock = threading.Lock()
_stop = threading.Event()
_children = []


def emit(payload: dict) -> None:
    line = json.dumps(payload, separators=(",", ":"))
    with _emit_lock:
        try:
            sys.stdout.write(line + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            _stop.set()


def run_cmd(cmd, timeout=3):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout.strip()
    except Exception:
        return 1, ""


def _die_with_parent():
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass


def spawn_reader(cmd):
    try:
        p = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
            preexec_fn=_die_with_parent,
        )
        _children.append(p)
        return p
    except Exception:
        return None


# ── 1. Voxtype dictation state watcher (inotifywait, 0% idle CPU) ────────────
def read_voxtype_state() -> str:
    try:
        with open(VOX_STATE, "r", encoding="utf-8") as f:
            val = f.read().strip().lower()
            return val if val else "idle"
    except Exception:
        return "idle"


def watch_voxtype():
    last = read_voxtype_state()
    emit({"type": "voxtype", "state": last})
    while not _stop.is_set():
        if not os.path.isdir(VOX_DIR):
            time.sleep(3)
            continue
        p = spawn_reader([
            "inotifywait", "-m", "-q",
            "-e", "close_write,moved_to,create,modify",
            VOX_DIR,
        ])
        if not p or not p.stdout:
            time.sleep(2)
            continue
        for line in p.stdout:
            if _stop.is_set():
                break
            if "state" not in line:
                continue
            cur = read_voxtype_state()
            if cur != last:
                last = cur
                emit({"type": "voxtype", "state": cur})
        p.wait()
        time.sleep(0.5)


# ── 2. PipeWire sink (volume) + source (mic) watcher via pactl subscribe ─────
def read_wpctl(target: str):
    rc, out = run_cmd(["wpctl", "get-volume", target], timeout=2)
    if rc != 0 or not out:
        return None
    m = re.search(r"Volume:\s*([0-9.]+)", out)
    if not m:
        return None
    pct = max(0, min(150, round(float(m.group(1)) * 100)))
    muted = "[MUTED]" in out
    return pct, muted


def watch_audio():
    last_sink = read_wpctl("@DEFAULT_AUDIO_SINK@")
    if last_sink:
        emit({"type": "volume", "pct": last_sink[0], "muted": last_sink[1], "init": True})
    last_src = read_wpctl("@DEFAULT_AUDIO_SOURCE@")
    if last_src:
        emit({"type": "mic", "pct": last_src[0], "muted": last_src[1], "init": True})

    while not _stop.is_set():
        p = spawn_reader(["pactl", "subscribe"])
        if not p or not p.stdout:
            time.sleep(2)
            continue
        for line in p.stdout:
            if _stop.is_set():
                break
            if "Event 'change' on sink" in line or "Event 'change' on server" in line:
                cur = read_wpctl("@DEFAULT_AUDIO_SINK@")
                if cur and cur != last_sink:
                    last_sink = cur
                    emit({"type": "volume", "pct": cur[0], "muted": cur[1], "init": False})
            elif "Event 'change' on source" in line:
                cur = read_wpctl("@DEFAULT_AUDIO_SOURCE@")
                if cur and cur != last_src:
                    # Only alert OSD when mic mute status flips (ignore gain jitter)
                    mute_flipped = (last_src is None) or (cur[1] != last_src[1])
                    last_src = cur
                    if mute_flipped:
                        emit({"type": "mic", "pct": cur[0], "muted": cur[1], "init": False})
        p.wait()
        time.sleep(1)


# ── 3. Hyprland socket2 keyboard layout watcher (0% idle CPU) ────────────────
def watch_keymap():
    if not HYPR_SIG:
        return
    sock_path = os.path.join(RUNTIME_DIR, "hypr", HYPR_SIG, ".socket2.sock")
    boot_until = time.monotonic() + 1.5
    while not _stop.is_set():
        if not os.path.exists(sock_path):
            time.sleep(2)
            continue
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(sock_path)
            buf = ""
            while not _stop.is_set():
                chunk = s.recv(4096)
                if not chunk:
                    break
                buf += chunk.decode("utf-8", errors="ignore")
                while "\n" in buf:
                    line, buf = buf.split("\n", 1)
                    if not line.startswith("activelayout>>"):
                        continue
                    if time.monotonic() < boot_until:
                        continue
                    low = line.lower()
                    if "arab" in low:
                        emit({"type": "keymap", "lang": "AR"})
                    elif "english" in low or ",us" in low:
                        emit({"type": "keymap", "lang": "EN"})
            s.close()
        except Exception:
            time.sleep(1)


# ── 4. Bluetooth connect/disconnect + battery watcher (D-Bus BlueZ) ──────────
def query_bt_device(mac: str):
    rc, out = run_cmd(["bluetoothctl", "info", mac], timeout=3)
    if rc != 0 or not out:
        return None
    name = mac
    connected = False
    battery = -1
    icon = "bluetooth"
    for line in out.splitlines():
        ls = line.strip()
        if ls.startswith("Name:"):
            name = ls.split(":", 1)[1].strip()
        elif ls.startswith("Connected:"):
            connected = ls.split(":", 1)[1].strip().lower() == "yes"
        elif ls.startswith("Icon:"):
            icon = ls.split(":", 1)[1].strip()
        elif ls.startswith("Battery Percentage:"):
            m = re.search(r"\((\d+)\)", ls)
            if m:
                battery = int(m.group(1))
    return {"mac": mac, "name": name, "connected": connected, "battery": battery, "icon": icon}


def get_connected_bt():
    rc, out = run_cmd(["bluetoothctl", "devices", "Connected"], timeout=3)
    if rc != 0 or not out:
        return []
    devices = []
    for line in out.splitlines():
        m = re.match(r"Device\s+([0-9A-Fa-f:]{17})\s+(.*)", line.strip())
        if m:
            info = query_bt_device(m.group(1))
            if info and info["connected"]:
                devices.append(info)
    return devices


def watch_bluetooth():
    connected_map = {}
    for d in get_connected_bt():
        connected_map[d["mac"]] = d
        emit({
            "type": "bt",
            "connected": True,
            "name": d["name"],
            "battery": d["battery"],
            "icon": d["icon"],
            "init": True,
        })

    rule = "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',arg0='org.bluez.Device1'"
    while not _stop.is_set():
        p = spawn_reader(["dbus-monitor", "--system", rule])
        if not p or not p.stdout:
            time.sleep(5)
            continue
        cur_mac = None
        saw_connected_key = False
        for line in p.stdout:
            if _stop.is_set():
                break
            m = re.search(r"path=/org/bluez/hci\d+/dev_([0-9A-Fa-f_]{17})", line)
            if m:
                cur_mac = m.group(1).replace("_", ":")
                saw_connected_key = False
                continue
            if '"Connected"' in line:
                saw_connected_key = True
                continue
            if saw_connected_key and cur_mac and ("boolean true" in line or "boolean false" in line):
                is_conn = "boolean true" in line
                saw_connected_key = False
                # Small delay on connect so BlueZ reads battery percentage
                if is_conn:
                    time.sleep(0.8)
                info = query_bt_device(cur_mac)
                if info:
                    prev = connected_map.get(cur_mac)
                    if is_conn:
                        connected_map[cur_mac] = info
                        if not prev or not prev.get("connected"):
                            emit({
                                "type": "bt",
                                "connected": True,
                                "name": info["name"],
                                "battery": info["battery"],
                                "icon": info["icon"],
                                "init": False,
                            })
                    else:
                        if prev and prev.get("connected"):
                            connected_map.pop(cur_mac, None)
                            emit({
                                "type": "bt",
                                "connected": False,
                                "name": info["name"],
                                "battery": -1,
                                "icon": info["icon"],
                                "init": False,
                            })
        p.wait()
        time.sleep(2)


# ── 5. Lightweight state watcher (screen recording, Power Profile, Night Light, Stay Awake) ──
def is_proc_running(names) -> bool:
    for n in names:
        rc, _ = run_cmd(["pgrep", "-x", n], timeout=1)
        if rc == 0:
            return True
    return False


def get_nightlight_on() -> bool:
    try:
        if os.path.exists("/tmp/hyprsunset-temp"):
            val = open("/tmp/hyprsunset-temp", "r").read().strip()
            if val.isdigit() and int(val) < 6000:
                return True
    except Exception:
        pass
    return is_proc_running(["hyprsunset"])


def get_awake_on() -> bool:
    return os.path.exists(os.path.expanduser("~/.local/state/omarchy/indicators/stay-awake"))


def get_power_profile() -> str:
    rc, out = run_cmd(["powerprofilesctl", "get"], timeout=2)
    return out.strip() if rc == 0 and out.strip() else "performance"


def watch_system_flags():
    last_rec = is_proc_running(["gpu-screen-recorder", "wf-recorder"])
    last_pp = get_power_profile()
    last_nl = get_nightlight_on()
    last_awake = get_awake_on()

    emit({"type": "recording", "active": last_rec})
    emit({"type": "power", "profile": last_pp, "init": True})
    emit({"type": "toggle", "kind": "nightlight", "active": last_nl, "init": True})
    emit({"type": "toggle", "kind": "awake", "active": last_awake, "init": True})

    while not _stop.is_set():
        time.sleep(1.5)
        if _stop.is_set():
            break
        rec = is_proc_running(["gpu-screen-recorder", "wf-recorder"])
        if rec != last_rec:
            last_rec = rec
            emit({"type": "recording", "active": rec})

        pp = get_power_profile()
        if pp != last_pp:
            last_pp = pp
            emit({"type": "power", "profile": pp, "init": False})

        nl = get_nightlight_on()
        if nl != last_nl:
            last_nl = nl
            emit({"type": "toggle", "kind": "nightlight", "active": nl, "init": False})

        awake = get_awake_on()
        if awake != last_awake:
            last_awake = awake
            emit({"type": "toggle", "kind": "awake", "active": awake, "init": False})


def cleanup(*_):
    _stop.set()
    for p in _children:
        try:
            p.terminate()
        except Exception:
            pass
    os._exit(0)


def enforce_singleton():
    pid_file = os.path.join(RUNTIME_DIR, "qs-island-events.pid")
    try:
        if os.path.exists(pid_file):
            old_pid = int(open(pid_file, "r").read().strip())
            if old_pid > 1 and old_pid != os.getpid():
                os.kill(old_pid, signal.SIGTERM)
    except Exception:
        pass
    try:
        with open(pid_file, "w") as f:
            f.write(str(os.getpid()))
    except Exception:
        pass


def main():
    init_ppid = os.getppid()
    enforce_singleton()
    _die_with_parent()
    signal.signal(signal.SIGTERM, cleanup)
    signal.signal(signal.SIGINT, cleanup)

    threads = [
        threading.Thread(target=watch_voxtype, daemon=True),
        threading.Thread(target=watch_audio, daemon=True),
        threading.Thread(target=watch_keymap, daemon=True),
        threading.Thread(target=watch_bluetooth, daemon=True),
        threading.Thread(target=watch_system_flags, daemon=True),
    ]
    for t in threads:
        t.start()

    try:
        while not _stop.is_set():
            if os.getppid() != init_ppid:
                break
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    cleanup()


if __name__ == "__main__":
    main()
