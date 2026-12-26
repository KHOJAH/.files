#!/usr/bin/env python3
"""Backend probe & actions for KHOJAH Quickshell QuickSettings & CaptureBar."""
import json
import os
import re
import shutil
import subprocess
import sys

HOME = os.path.expanduser("~")
GHOSTTY_CONF = os.path.join(HOME, ".config/ghostty/config")
NIGHTLIGHT_FILE = "/tmp/hyprsunset-temp"
GAMEMODE_FLAG = "/tmp/qs-gamemode"


def run(cmd, timeout=5):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout.strip(), p.stderr.strip()
    except Exception as e:
        return 1, "", str(e)


def get_audio():
    vol = 50
    muted = False
    rc, out, _ = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    if rc == 0 and out:
        m = re.search(r"Volume:\s*([0-9.]+)", out)
        if m:
            vol = max(0, min(100, round(float(m.group(1)) * 100)))
        muted = "[MUTED]" in out

    sinks = []
    rc, out, _ = run(["wpctl", "status"])
    if rc == 0:
        in_audio = False
        in_sinks = False
        for line in out.splitlines():
            if line.startswith("Audio"):
                in_audio = True
                continue
            if in_audio and line and not line[0].isspace() and not line.startswith("├") and not line.startswith("└") and not line.startswith("│"):
                break
            if in_audio and "Sinks:" in line:
                in_sinks = True
                continue
            if in_sinks and ("Sources:" in line or "Filters:" in line or "Streams:" in line):
                in_sinks = False
                continue
            if in_sinks:
                m = re.search(r"(\*)?\s*(\d+)\.\s+(.+?)\s+\[vol:", line)
                if m:
                    sinks.append({
                        "id": int(m.group(2)),
                        "name": m.group(3).strip(),
                        "active": bool(m.group(1)),
                    })
    return vol, muted, sinks


def get_hypr_opt(opt, field="bool", default=None):
    rc, out, _ = run(["hyprctl", "getoption", opt, "-j"])
    if rc == 0 and out:
        try:
            d = json.loads(out)
            if field in d:
                return d[field]
            if "css" in d:
                return d["css"]
            if "int" in d:
                return bool(d["int"]) if field == "bool" else d["int"]
            if "custom" in d:
                return d["custom"]
        except Exception:
            pass
    return default


def get_keymap():
    rc, out, _ = run(["hyprctl", "devices", "-j"])
    if rc == 0 and out:
        try:
            d = json.loads(out)
            for kb in d.get("keyboards", []):
                name = kb.get("name", "").lower()
                if "power" in name or "sleep" in name or "video" in name or "hid" in name or "consumer" in name:
                    continue
                km = kb.get("active_keymap", "")
                if km:
                    return "AR" if "arab" in km.lower() else "EN"
        except Exception:
            pass
    return "EN"


def get_ghostty():
    opacity = 0.85
    font_size = 14
    try:
        with open(GHOSTTY_CONF, "r", encoding="utf-8") as f:
            for line in f:
                m = re.match(r"^\s*background-opacity\s*=\s*([0-9.]+)", line)
                if m:
                    opacity = float(m.group(1))
                m2 = re.match(r"^\s*font-size\s*=\s*([0-9.]+)", line)
                if m2:
                    font_size = int(float(m2.group(1)))
    except Exception:
        pass
    return round(opacity, 2), font_size


def get_text_preset(font_size):
    if font_size <= 13:
        return "compact"
    if font_size >= 15:
        return "large"
    return "normal"


def get_nightlight():
    rc, _, _ = run(["pgrep", "-x", "hyprsunset"])
    on = rc == 0
    temp = 6500
    if on:
        temp = 4500
        try:
            with open(NIGHTLIGHT_FILE, "r", encoding="utf-8") as f:
                t = int(re.sub(r"[^0-9]", "", f.read()))
                if 2500 <= t <= 6500:
                    temp = t
        except Exception:
            pass
    return on, temp


def probe():
    vol, muted, sinks = get_audio()
    rc_pp, pp, _ = run(["powerprofilesctl", "get"])
    power_profile = pp if rc_pp == 0 and pp else "balanced"

    stay_awake = False
    rc_id, out_id, _ = run(["omarchy", "toggle", "idle", "status"])
    if rc_id == 0 and out_id:
        try:
            stay_awake = bool(json.loads(out_id).get("enabled", False))
        except Exception:
            pass

    blur = bool(get_hypr_opt("decoration:blur:enabled", "bool", True))
    anims = bool(get_hypr_opt("animations:enabled", "bool", True))
    gaps_raw = get_hypr_opt("general:gaps_in", "css", "6 6 6 6")
    gaps_on = str(gaps_raw).strip() not in ("0", "0 0 0 0")
    rc_lay, out_lay, _ = run(["omarchy", "hyprland", "workspace", "layout", "default"])
    layout = out_lay.strip() if rc_lay == 0 and out_lay.strip() in ("dwindle", "scrolling", "floating") else str(get_hypr_opt("general:layout", "str", "dwindle") or "dwindle")
    game_mode = os.path.exists(GAMEMODE_FLAG) or (not blur and not anims)

    nl_on, nl_temp = get_nightlight()
    opacity, font_size = get_ghostty()

    rc_ov, ov, _ = run(["omarchy", "version"])
    omarchy_ver = ov if rc_ov == 0 and ov else "Omarchy"

    disk_free = ""
    disk_pct = 0
    rc_df, out_df, _ = run(["df", "-h", "--output=avail,pcent", "/"])
    if rc_df == 0:
        lines = out_df.splitlines()
        if len(lines) >= 2:
            parts = lines[1].split()
            if len(parts) >= 2:
                disk_free = parts[0]
                disk_pct = int(parts[1].rstrip("%"))

    git_dirty = 0
    rc_git, out_git, _ = run(["git", "-C", os.path.join(HOME, ".files"), "status", "--porcelain"])
    if rc_git == 0 and out_git:
        git_dirty = len(out_git.splitlines())

    rc_rec, out_rec, _ = run(["omarchy", "capture", "screenrecording", "--status"])
    recording = rc_rec == 0 and bool(out_rec.strip())

    def read_state(fname, default):
        p = os.path.join(HOME, ".local/state/khojah", fname)
        if os.path.exists(p):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    v = f.read().strip()
                    return v if v else default
            except Exception:
                pass
        return default

    dock_enabled = read_state("dock-enabled", "1") != "0"
    dock_mono = read_state("dock-mono", "1") != "0"
    bar_style = read_state("bar-style", "capsules")
    island_cava = read_state("island-cava", "1") != "0"

    rc_ic, out_ic, _ = run(["omarchy", "icons", "current"])
    icon_theme = out_ic.strip() if rc_ic == 0 and out_ic.strip() else "Papercraft"

    print(json.dumps({
        "volume": vol,
        "muted": muted,
        "sinks": sinks,
        "powerProfile": power_profile,
        "stayAwake": stay_awake,
        "keymap": get_keymap(),
        "blur": blur,
        "animations": anims,
        "gapsOn": gaps_on,
        "gameMode": game_mode,
        "dockEnabled": dock_enabled,
        "dockMono": dock_mono,
        "barStyle": bar_style,
        "islandCava": island_cava,
        "iconTheme": icon_theme,
        "layout": layout,
        "nightlightOn": nl_on,
        "nightlightTemp": nl_temp,
        "ghosttyOpacity": opacity,
        "ghosttyFontSize": font_size,
        "textPreset": get_text_preset(font_size),
        "omarchyVersion": omarchy_ver,
        "diskFree": disk_free,
        "diskPct": disk_pct,
        "gitDirty": git_dirty,
        "recording": recording,
    }))


def set_ghostty_key(key, val):
    real_path = os.path.realpath(GHOSTTY_CONF)
    with open(real_path, "r", encoding="utf-8") as f:
        src = f.read()
    pat = rf"^(\s*{re.escape(key)}\s*=\s*).*$"
    if re.search(pat, src, flags=re.M):
        src = re.sub(pat, rf"\g<1>{val}", src, count=1, flags=re.M)
    else:
        src += f"\n{key} = {val}\n"
    with open(real_path, "w", encoding="utf-8") as f:
        f.write(src)
    run(["pkill", "-SIGUSR2", "-x", "ghostty"])


def set_nightlight(temp):
    temp = max(2800, min(6500, int(temp)))
    run(["pkill", "-x", "hyprsunset"])
    if temp >= 6400:
        try:
            os.remove(NIGHTLIGHT_FILE)
        except FileNotFoundError:
            pass
        print("Night Light Off (6500K)")
        return
    with open(NIGHTLIGHT_FILE, "w", encoding="utf-8") as f:
        f.write(str(temp))
    subprocess.Popen(
        ["hyprsunset", "--temperature", str(temp)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    print(f"Night Light {temp}K")


def toggle_gamemode():
    if os.path.exists(GAMEMODE_FLAG):
        try:
            os.remove(GAMEMODE_FLAG)
        except FileNotFoundError:
            pass
        run(["hyprctl", "reload"])
        print("Game Mode OFF — Glass & 144Hz animations restored")
    else:
        with open(GAMEMODE_FLAG, "w", encoding="utf-8") as f:
            f.write("1")
        lua = (
            "hl.config({"
            " animations = { enabled = false },"
            " decoration = { blur = { enabled = false }, shadow = { enabled = false }, dim_inactive = false, rounding = 0 },"
            " general = { gaps_in = 0, gaps_out = 0 }"
            " })"
        )
        run(["hyprctl", "eval", lua])
        print("Game Mode ON — Max FPS (effects disabled)")


def toggle_blur():
    cur = bool(get_hypr_opt("decoration:blur:enabled", "bool", True))
    nxt = "false" if cur else "true"
    run(["hyprctl", "eval", f"hl.config({{ decoration = {{ blur = {{ enabled = {nxt} }} }} }})"])
    print(f"Blur {'OFF' if cur else 'ON'}")


def toggle_gaps():
    gaps_raw = get_hypr_opt("general:gaps_in", "css", "6 6 6 6")
    gaps_on = str(gaps_raw).strip() not in ("0", "0 0 0 0")
    if gaps_on:
        run(["hyprctl", "eval", "hl.config({ general = { gaps_in = 0, gaps_out = 0 } })"])
        print("Window Gaps OFF")
    else:
        run(["hyprctl", "eval", "hl.config({ general = { gaps_in = 6, gaps_out = 10 } })"])
        print("Window Gaps ON")


def set_text_preset(preset):
    presets = {
        "compact": ("1.0", 13),
        "normal": ("1.0909", 14),
        "large": ("1.1818", 15),
    }
    factor, pt = presets.get(preset, presets["normal"])
    run(["gsettings", "set", "org.gnome.desktop.interface", "text-scaling-factor", factor])
    set_ghostty_key("font-size", str(pt))
    print(f"Text size: {preset.title()} ({pt}pt terminal / {factor}x GTK)")


def set_layout(layout):
    if layout not in ("dwindle", "scrolling", "floating"):
        return
    run(["omarchy", "hyprland", "workspace", "layout", "default", layout])
    if layout in ("dwindle", "scrolling"):
        run(["hyprctl", "eval", f'hl.config({{ general = {{ layout = "{layout}" }} }})'])
    print(f"Layout: {layout.title()}")


def dir_size_bytes(path):
    total = 0
    if not os.path.exists(path):
        return 0
    for root, _, files in os.walk(path):
        for fn in files:
            try:
                total += os.path.getsize(os.path.join(root, fn))
            except OSError:
                pass
    return total


def clean_caches():
    targets = [
        os.path.join(HOME, ".cache/BraveSoftware"),
        os.path.join(HOME, ".cache/chromium"),
        os.path.join(HOME, ".cache/chromium-headless"),
        os.path.join(HOME, ".cache/spotify"),
        os.path.join(HOME, ".cache/tracker3"),
        os.path.join(HOME, ".cache/yay"),
        os.path.join(HOME, ".cache/typescript"),
        os.path.join(HOME, ".cache/mise"),
        os.path.join(HOME, ".npm/_cacache"),
        os.path.join(HOME, ".npm/_logs"),
    ]
    freed = 0
    for t in targets:
        if os.path.exists(t):
            freed += dir_size_bytes(t)
            shutil.rmtree(t, ignore_errors=True)
    mb = round(freed / (1024 * 1024), 1)
    print(f"Cleaned {mb} MB of caches")


def main():
    args = sys.argv[1:]
    if not args or args[0] == "probe":
        probe()
        return

    cmd = args[0]
    if cmd == "set-volume" and len(args) > 1:
        v = max(0, min(100, int(float(args[1]))))
        run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{v}%"])
        print(f"Volume {v}%")
    elif cmd == "toggle-mute":
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
        print("Toggled mute")
    elif cmd == "set-sink" and len(args) > 1:
        run(["wpctl", "set-default", str(int(args[1]))])
        print("Switched audio output")
    elif cmd == "set-power" and len(args) > 1:
        run(["powerprofilesctl", "set", args[1]])
        print(f"Power: {args[1]}")
    elif cmd == "toggle-awake":
        run(["omarchy", "toggle", "idle", "toggle"])
        print("Toggled Stay Awake")
    elif cmd == "switch-keymap":
        run(["hyprctl", "switchxkblayout", "all", "next"])
        print(f"Keyboard: {get_keymap()}")
    elif cmd == "toggle-gamemode":
        toggle_gamemode()
    elif cmd == "toggle-blur":
        toggle_blur()
    elif cmd == "toggle-gaps":
        toggle_gaps()
    elif cmd == "set-nightlight" and len(args) > 1:
        set_nightlight(args[1])
    elif cmd == "set-opacity" and len(args) > 1:
        op = round(max(0.35, min(1.00, float(args[1]))), 2)
        set_ghostty_key("background-opacity", f"{op:.2f}")
        print(f"Terminal opacity: {int(op * 100)}%")
    elif cmd == "set-text-preset" and len(args) > 1:
        set_text_preset(args[1])
    elif cmd == "set-layout" and len(args) > 1:
        set_layout(args[1])
    elif cmd == "set-icons" and len(args) > 1:
        theme = args[1]
        rc, _, _ = run(["omarchy", "icons", "set", theme], timeout=10)
        run(["quickshell", "-p", os.path.join(HOME, ".config/quickshell"), "ipc", "call", "dock", "reloadIcons"])
        print(f"Icon theme: {theme}" if rc == 0 else "Failed to set icon theme")
    elif cmd == "check-updates":
        rc, out, _ = run(["checkupdates"], timeout=20)
        if rc == 0:
            count = len(out.splitlines()) if out else 0
            print(f"{count} pending updates" if count else "System is up to date")
        elif rc == 2:
            print("System is up to date")
        else:
            print("Update check failed (check network)")
    elif cmd == "clean-caches":
        clean_caches()
    elif cmd == "sync-dotfiles":
        rc, out, err = run([os.path.join(HOME, ".files/sync.sh"), "chore: quick settings dotfiles sync"], timeout=60)
        if rc == 0:
            if "No changes to commit" in out:
                print("Dotfiles already synced with GitHub")
            else:
                print("Synced & pushed to KHOJAH/.files")
        else:
            print(f"Sync failed: {(err or out)[-80:]}")


if __name__ == "__main__":
    main()
