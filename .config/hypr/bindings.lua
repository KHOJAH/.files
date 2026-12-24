-- Clean Mnemonic Keybindings for KHOJAH Rice on Omarchy
-- Every single letter matches its name — simple, consistent, zero duplicates.

local qs = "quickshell -p ~/.config/quickshell ipc call "

-- ── Everyday Core Apps & Language ───────────────────────────
-- ALT + SPACE replaces default Toggle dictation (dictation stays on SUPER+CTRL+X, F9, Right Alt).
o.rebind("ALT + SPACE",    "App launcher (Search)",              qs .. "launcher toggle")
o.rebind("SUPER + SPACE",  "Switch keyboard language (EN / AR)", "hyprctl switchxkblayout all next")
o.rebind("SUPER + RETURN", "Terminal",                           "uwsm-app -- ghostty")
o.rebind("SUPER + E",      "Files (Folio)",                      { omarchy = "files" })
o.rebind("SUPER + B",      "Browser",                            { omarchy = "browser" })

-- ── Windows & Focus ──────────────────────────────────────────
-- SUPER + Z (Close), SUPER + F (Fullscreen), ALT + TAB (Switch window),
-- SUPER + 1..9 (Workspaces), SUPER + Arrows (Focus / +Shift Swap).
hl.unbind("SUPER + Q")
o.rebind("SUPER + Z",         "Close window",        hl.dsp.window.close())
o.rebind("SUPER + SHIFT + F", "Float / tile window", hl.dsp.window.float({ action = "toggle" }))

-- ── Quickshell Core Panels (1-letter mnemonics) ──────────────
o.rebind("SUPER + A",         "App Volume Mixer",    qs .. "mixer toggle")
o.rebind("SUPER + S",         "Quick Settings",      qs .. "settings toggle")
o.rebind("SUPER + C",         "Control Center",      qs .. "controlcenter toggle")
o.rebind("PRINT",             "Capture Bar",         qs .. "capture toggle")
o.rebind("SUPER + N",         "Notifications",       qs .. "notifications toggle")
o.rebind("SUPER + SHIFT + N", "Toggle Do Not Disturb", qs .. "notifications toggleDnd")
o.rebind("SUPER + W",         "Wi-Fi & Network",     qs .. "wifi toggle")
o.rebind("SUPER + V",         "Clipboard history",   qs .. "clipboard toggle")
o.rebind("SUPER + T",         "Theme switcher",      qs .. "theme toggle")
o.rebind("SUPER + K",         "Keybinds cheatsheet", qs .. "keybinds toggle")
o.rebind("SUPER + L",         "Lock screen",         "pidof hyprlock || hyprlock")
o.rebind("SUPER + ESCAPE",    "Power menu",          qs .. "power toggle")
o.rebind("XF86PowerOff",      "Power menu",          qs .. "power toggle", { locked = true })

-- ── Power Tools & Bar Extras (Super + Shift + Letter) ────────
o.rebind("SUPER + SHIFT + B",   "Toggle top bar",       qs .. "bar toggle")
o.rebind("SUPER + ALT + SPACE", "Toggle island style",  qs .. "bar toggleIsland")
o.rebind("SUPER + SHIFT + W",   "Wallpaper browser",    qs .. "wallshelf toggle")
o.rebind("SUPER + SHIFT + S",   "System monitor",       qs .. "sysmon toggle")
o.rebind("SUPER + SHIFT + A",   "Audio devices",        qs .. "settings openTab 0")
o.rebind("SUPER + CTRL + B",    "Bluetooth manager",    "uwsm-app -- blueman-manager")
o.rebind("SUPER + SHIFT + O",   "Workspace overview",   qs .. "wsview toggle")
o.rebind("SUPER + SHIFT + G",   "Activity dashboard",   qs .. "github toggle")
o.rebind("SUPER + SHIFT + P",   "PDF library",          qs .. "pdfviewer toggle")
o.rebind("SUPER + SHIFT + I",   "Package manager",      qs .. "pkgman toggle")

-- Unbind confusing legacy duplicate bindings so Super+K stays spotless
hl.unbind("SUPER + CTRL + V")
hl.unbind("SUPER + COMMA")
hl.unbind("SUPER + SHIFT + COMMA")
hl.unbind("SUPER + ALT + COMMA")
hl.unbind("SUPER + SHIFT + SPACE")

-- Dictation keys (preserved if dictation is installed)
if o.dictation_installed and o.dictation_installed() then
  o.rebind("SUPER + CTRL + X", "Toggle dictation", "omarchy-dictation toggle")
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end
