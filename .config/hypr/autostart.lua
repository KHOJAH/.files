-- Autostart processes for KHOJAH rice on Omarchy

hl.on("hyprland.start", function()
  -- Stop Omarchy's native shell and ensure our custom Quickshell is the sole shell
  hl.exec_cmd("~/.config/quickshell/scripts/ensure-shell.sh --boot")

  -- Wallpaper with awww (144Hz smooth crossfade; falls back to swaybg if awww is absent)
  hl.exec_cmd('IMG="$(readlink -f ~/.config/theme/current/background 2>/dev/null || readlink -f ~/.config/omarchy/current/background 2>/dev/null)"; if command -v awww-daemon >/dev/null 2>&1; then pgrep -x awww-daemon >/dev/null || (awww-daemon >/dev/null 2>&1 &); sleep 0.3; [ -f "$IMG" ] && awww img "$IMG" --transition-type fade --transition-duration 0.5 --transition-fps 144; elif [ -f "$IMG" ]; then pgrep -x swaybg >/dev/null || swaybg -i "$IMG" -m fill; fi')

  -- Clipboard manager
  hl.exec_cmd("pgrep -x wl-paste >/dev/null || wl-paste --watch cliphist store")
end)
