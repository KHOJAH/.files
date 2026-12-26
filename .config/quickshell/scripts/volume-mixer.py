#!/usr/bin/env python3
"""Per-app PipeWire/PulseAudio volume mixer + persistent preset enforcer for VolumeMixer.qml."""
import ctypes
import json
import os
import re
import signal
import subprocess
import sys

STATE_DIR = os.path.expanduser("~/.local/state/khojah")
PRESETS_FILE = os.path.join(STATE_DIR, "app-volumes.json")

# Known media/browser/comms window classes shown even when currently silent
AUDIO_APP_MATCHERS = [
    ("spotify", "Spotify", "󰓇"),
    ("zen", "Zen Browser", "󰖟"),
    ("brave-discord", "Discord", "󰙯"),
    ("discord", "Discord", "󰙯"),
    ("vesktop", "Discord", "󰙯"),
    ("brave-browser", "Brave", "󰖟"),
    ("chromium", "Chromium", "󰖟"),
    ("firefox", "Firefox", "󰖟"),
    ("mpv", "mpv", "󰕧"),
    ("vlc", "VLC", "󰕧"),
    ("obs", "OBS Studio", "󰕧"),
    ("steam", "Steam", "󰊗"),
]


def run(cmd, timeout=4):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout.strip()
    except Exception:
        return 1, ""


def load_presets():
    try:
        with open(PRESETS_FILE, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def save_preset(key, vol=None, muted=None):
    os.makedirs(STATE_DIR, exist_ok=True)
    presets = load_presets()
    entry = presets.get(key, {"volume": 100, "muted": False})
    if vol is not None:
        entry["volume"] = max(0, min(150, int(vol)))
    if muted is not None:
        entry["muted"] = bool(muted)
    presets[key] = entry
    with open(PRESETS_FILE, "w", encoding="utf-8") as f:
        json.dump(presets, f, indent=2)
    return entry


def normalize_key(name, binary=""):
    s = (name + " " + binary).lower()
    if "spotify" in s:
        return "spotify"
    if "zen" in s:
        return "zen"
    if "discord" in s or "vesktop" in s:
        return "discord"
    if "brave" in s:
        return "brave"
    if "chromium" in s or "chrome" in s:
        return "chromium"
    if "firefox" in s:
        return "firefox"
    if "mpv" in s:
        return "mpv"
    if "vlc" in s:
        return "vlc"
    if "obs" in s:
        return "obs"
    if "steam" in s:
        return "steam"
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "audio"


def pick_icon(key):
    icons = {
        "spotify": "󰓇",
        "zen": "󰖟",
        "brave": "󰖟",
        "chromium": "󰖟",
        "firefox": "󰖟",
        "discord": "󰙯",
        "mpv": "󰕧",
        "vlc": "󰕧",
        "obs": "󰕧",
        "steam": "󰊗",
    }
    return icons.get(key, "󰓃")


def parse_pct(vol_obj):
    if not isinstance(vol_obj, dict):
        return 100
    vals = []
    for ch in vol_obj.values():
        if isinstance(ch, dict) and "value_percent" in ch:
            m = re.search(r"(\d+)", str(ch["value_percent"]))
            if m:
                vals.append(int(m.group(1)))
    return round(sum(vals) / len(vals)) if vals else 100


def get_open_windows():
    rc, out = run(["hyprctl", "clients", "-j"])
    if rc != 0 or not out:
        return []
    try:
        return json.loads(out)
    except Exception:
        return []


def window_titles_by_key(clients):
    titles = {}
    for c in clients:
        cls = (c.get("class") or "").lower()
        title = (c.get("title") or "").strip()
        if not title:
            continue
        for pat, label, _ in AUDIO_APP_MATCHERS:
            if pat in cls:
                key = normalize_key(label, cls)
                titles.setdefault(key, title)
                break
    return titles


def get_sink_inputs():
    rc, out = run(["pactl", "-f", "json", "list", "sink-inputs"])
    if rc != 0 or not out:
        return []
    try:
        return json.loads(out)
    except Exception:
        return []


def probe():
    # Master volume
    master_vol = 50
    master_muted = False
    rc, out = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    if rc == 0 and out:
        m = re.search(r"Volume:\s*([0-9.]+)", out)
        if m:
            master_vol = max(0, min(150, round(float(m.group(1)) * 100)))
        master_muted = "[MUTED]" in out

    presets = load_presets()
    clients = get_open_windows()
    win_titles = window_titles_by_key(clients)
    sink_inputs = get_sink_inputs()

    apps = []
    seen_keys = set()

    # 1. Active PipeWire audio streams first
    for item in sink_inputs:
        props = item.get("properties") or {}
        app_name = (
            props.get("application.name")
            or props.get("node.name")
            or "Audio Stream"
        ).strip()
        binary = (props.get("application.process.binary") or "").strip()
        media_name = (props.get("media.name") or "").strip()
        key = normalize_key(app_name, binary)
        seen_keys.add(key)

        # Clean tab/track subtitle: prefer media.name if meaningful, else Hyprland window title
        if media_name and media_name.lower() not in (app_name.lower(), "playback", "audio stream"):
            tab_title = media_name
        else:
            tab_title = win_titles.get(key, "")

        apps.append({
            "id": int(item.get("index", 0)),
            "key": key,
            "app": app_name,
            "tab": tab_title,
            "icon": pick_icon(key),
            "volume": parse_pct(item.get("volume")),
            "muted": bool(item.get("mute", False)),
            "playing": not bool(item.get("corked", False)),
            "live": True,
        })

    # 2. Open audio-capable apps (Zen, Brave, Discord, etc.) that are currently idle/silent
    for c in clients:
        cls = (c.get("class") or "").lower()
        title = (c.get("title") or "").strip()
        for pat, label, icon in AUDIO_APP_MATCHERS:
            if pat in cls:
                key = normalize_key(label, cls)
                if key in seen_keys:
                    break
                seen_keys.add(key)
                saved = presets.get(key, {"volume": 100, "muted": False})
                apps.append({
                    "id": -1,
                    "key": key,
                    "app": label,
                    "tab": title,
                    "icon": icon,
                    "volume": int(saved.get("volume", 100)),
                    "muted": bool(saved.get("muted", False)),
                    "playing": False,
                    "live": False,
                })
                break

    print(json.dumps({
        "masterVol": master_vol,
        "masterMuted": master_muted,
        "apps": apps,
    }))


def apply_preset_to_streams(key, vol=None, muted=None):
    for item in get_sink_inputs():
        props = item.get("properties") or {}
        app_name = (props.get("application.name") or props.get("node.name") or "").strip()
        binary = (props.get("application.process.binary") or "").strip()
        if normalize_key(app_name, binary) == key:
            sid = str(int(item.get("index", 0)))
            if vol is not None:
                run(["pactl", "set-sink-input-volume", sid, f"{int(vol)}%"])
            if muted is not None:
                run(["pactl", "set-sink-input-mute", sid, "1" if muted else "0"])


def watch_daemon():
    """Event-driven daemon: applies saved app-volumes.json whenever a new audio stream spawns."""
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    pid_file = os.path.join(runtime_dir, "qs-volume-mixer.pid")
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

    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass

    proc = subprocess.Popen(
        ["pactl", "subscribe"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )

    def _cleanup(*_):
        try:
            proc.terminate()
        except Exception:
            pass
        os._exit(0)

    signal.signal(signal.SIGTERM, _cleanup)
    signal.signal(signal.SIGINT, _cleanup)
    if not proc.stdout:
        return
    for line in proc.stdout:
        if "Event 'new' on sink-input" in line:
            presets = load_presets()
            if not presets:
                continue
            for item in get_sink_inputs():
                props = item.get("properties") or {}
                app_name = (props.get("application.name") or props.get("node.name") or "").strip()
                binary = (props.get("application.process.binary") or "").strip()
                key = normalize_key(app_name, binary)
                if key in presets:
                    sid = str(int(item.get("index", 0)))
                    p = presets[key]
                    if "volume" in p:
                        run(["pactl", "set-sink-input-volume", sid, f"{int(p['volume'])}%"])
                    if p.get("muted"):
                        run(["pactl", "set-sink-input-mute", sid, "1"])


def main():
    args = sys.argv[1:]
    if not args or args[0] == "probe":
        probe()
        return

    cmd = args[0]
    if cmd == "watch":
        watch_daemon()
    elif cmd == "set-master" and len(args) > 1:
        v = max(0, min(150, int(float(args[1]))))
        run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{v}%"])
    elif cmd == "toggle-master-mute":
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    elif cmd == "set-app" and len(args) > 3:
        sid = int(args[1])
        key = args[2]
        v = max(0, min(150, int(float(args[3]))))
        save_preset(key, vol=v)
        if sid >= 0:
            run(["pactl", "set-sink-input-volume", str(sid), f"{v}%"])
        else:
            apply_preset_to_streams(key, vol=v)
    elif cmd == "toggle-app-mute" and len(args) > 2:
        sid = int(args[1])
        key = args[2]
        presets = load_presets()
        if sid >= 0:
            run(["pactl", "set-sink-input-mute", str(sid), "toggle"])
            # Sync new mute state into presets
            for item in get_sink_inputs():
                if int(item.get("index", -1)) == sid:
                    save_preset(key, muted=bool(item.get("mute", False)))
                    break
        else:
            cur = bool(presets.get(key, {}).get("muted", False))
            save_preset(key, muted=not cur)
            apply_preset_to_streams(key, muted=not cur)


if __name__ == "__main__":
    main()
