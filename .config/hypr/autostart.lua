-- Autostart processes for KHOJAH rice on Omarchy

hl.on("hyprland.start", function()
  -- Keep Omarchy's native shell disabled so it never collides with our custom Quickshell
  hl.exec_cmd("bash -c 'for _ in 1 2 3 4 5; do pkill -TERM -x omarchy-launch-shell 2>/dev/null; for p in $(pgrep -x quickshell 2>/dev/null); do tr \"\\0\" \" \" < \"/proc/$p/cmdline\" 2>/dev/null | grep -q /usr/share/omarchy/shell && kill -TERM \"$p\" 2>/dev/null; done; sleep 0.3; done' &")

  -- Start custom Quickshell desktop shell (guard against duplicate instances)
  hl.exec_cmd("pgrep -x quickshell >/dev/null || quickshell -p ~/.config/quickshell")

  -- Wallpaper with swaybg
  hl.exec_cmd("pgrep -x swaybg >/dev/null || swaybg -i ~/.config/theme/current/background -m fill")

  -- Clipboard manager
  hl.exec_cmd("pgrep -x wl-paste >/dev/null || wl-paste --watch cliphist store")
end)
