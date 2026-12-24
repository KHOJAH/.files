#!/usr/bin/env python3
"""Per-app PipeWire/PulseAudio volume mixer backend for VolumeMixer.qml."""
import json
import re
import subprocess
import sys


def run(cmd):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=4)
        return p.returncode, p.stdout.strip()
    except Exception:
        return 1, ""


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


def pick_icon(app_name, binary):
    s = (app_name + " " + binary).lower()
    if "spotify" in s:
        return "󰓇"
    if any(b in s for b in ("brave", "chromium", "chrome", "zen", "firefox", "vivaldi")):
        return "󰖟"
    if "discord" in s or "vesktop" in s:
        return "󰙯"
    if any(v in s for v in ("mpv", "vlc", "celluloid", "obs")):
        return "󰕧"
    if "steam" in s or "wine" in s or "proton" in s:
        return "󰊗"
    return "󰓃"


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

    # Per-app audio streams
    apps = []
    rc, out = run(["pactl", "-f", "json", "list", "sink-inputs"])
    if rc == 0 and out:
        try:
            items = json.loads(out)
            for item in items:
                props = item.get("properties") or {}
                app_name = (
                    props.get("application.name")
                    or props.get("node.name")
                    or "Audio Stream"
                ).strip()
                media_name = (props.get("media.name") or "").strip()
                binary = (props.get("application.process.binary") or "").strip()
                # Avoid redundant subtitle if media.name equals app_name
                tab_title = media_name if (media_name and media_name.lower() != app_name.lower()) else ""
                apps.append({
                    "id": int(item.get("index", 0)),
                    "app": app_name,
                    "tab": tab_title,
                    "icon": pick_icon(app_name, binary),
                    "volume": parse_pct(item.get("volume")),
                    "muted": bool(item.get("mute", False)),
                    "playing": not bool(item.get("corked", False)),
                })
        except Exception:
            pass

    print(json.dumps({
        "masterVol": master_vol,
        "masterMuted": master_muted,
        "apps": apps,
    }))


def main():
    args = sys.argv[1:]
    if not args or args[0] == "probe":
        probe()
        return

    cmd = args[0]
    if cmd == "set-master" and len(args) > 1:
        v = max(0, min(150, int(float(args[1]))))
        run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{v}%"])
    elif cmd == "toggle-master-mute":
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    elif cmd == "set-app" and len(args) > 2:
        sid = str(int(args[1]))
        v = max(0, min(150, int(float(args[2]))))
        run(["pactl", "set-sink-input-volume", sid, f"{v}%"])
    elif cmd == "toggle-app-mute" and len(args) > 1:
        sid = str(int(args[1]))
        run(["pactl", "set-sink-input-mute", sid, "toggle"])


if __name__ == "__main__":
    main()
