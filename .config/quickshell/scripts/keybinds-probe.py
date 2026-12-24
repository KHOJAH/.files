#!/usr/bin/env python3
import json
import subprocess
import sys

KEY_MAP = {
    "return": "Return", "escape": "Esc", "space": "Space",
    "backspace": "Backspace", "period": ".", "comma": ",",
    "print": "Print", "tab": "Tab", "left": "Left", "right": "Right",
    "up": "Up", "down": "Down", "home": "Home", "delete": "Delete",
    "slash": "/"
}

def clean_key(k):
    if k.startswith("code:"):
        c = k.split(":")[1]
        try:
            num = int(c)
            if 10 <= num <= 18: return str(num - 9)
            if num == 19: return "0"
        except: pass
    kl = k.lower()
    return KEY_MAP.get(kl, k)

def get_cat(desc, disp, arg):
    d = (desc + " " + arg + " " + disp).lower()
    if any(w in d for w in ["workspace", "movetoworkspace"]):
        return "Workspaces"
    if any(w in d for w in ["window", "killactive", "fullscreen", "floating", "focus", "swap", "split", "group", "close"]):
        return "Windows"
    if any(w in d for w in ["volume", "mute", "mic", "brightness", "media", "audio", "track", "play", "pause"]):
        return "Media"
    if any(w in d for w in ["terminal", "browser", "editor", "music", "spotify", "discord", "signal", "obsidian", "launcher", "calculator", "files", "thunar", "nautilus", "ghostty", "zed", "app", "typora", "1password", "lazydocker", "omacalc", "omawrite"]):
        return "Apps"
    return "System"

def main():
    try:
        raw = subprocess.check_output(["hyprctl", "binds", "-j"], timeout=2)
        binds = json.loads(raw)
    except Exception:
        sys.stdout.write("[]\n")
        return

    res = []
    seen = set()

    for b in binds:
        desc = b.get("description", "").strip()
        key = b.get("key", "").strip()
        disp = b.get("dispatcher", "").strip()
        arg = b.get("arg", "").strip()
        
        if not desc and not disp: continue
        if not desc:
            desc = f"{disp} {arg}".strip()
            
        m = b.get("modmask", 0)
        mods = []
        if m & 64: mods.append("SUPER")
        if m & 4: mods.append("Ctrl")
        if m & 8: mods.append("Alt")
        if m & 1: mods.append("Shift")
        
        ckey = clean_key(key)
        combo = " + ".join(mods)
        if combo and ckey: combo += " + " + ckey
        elif ckey: combo = ckey
        
        if "Lid Switch" in combo or "mouse_" in combo:
            continue
        if not desc or desc.startswith("__lua"):
            continue
            
        sig = combo + " -> " + desc
        if sig in seen: continue
        seen.add(sig)
        
        cat = get_cat(desc, disp, arg)
        res.append({"key": combo, "desc": desc, "cat": cat, "disp": disp, "arg": arg})

    order = {"Apps": 0, "System": 1, "Windows": 2, "Workspaces": 3, "Media": 4}
    res.sort(key=lambda x: (order.get(x["cat"], 9), x["key"]))

    json.dump(res, sys.stdout)
    sys.stdout.write("\n")

if __name__ == "__main__":
    main()
