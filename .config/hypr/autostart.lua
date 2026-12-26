-- Autostart processes for KHOJAH rice on Omarchy

hl.on("hyprland.start", function()
  -- Stop Omarchy's native shell and ensure our custom Quickshell is the sole shell
  hl.exec_cmd("~/.config/quickshell/scripts/ensure-shell.sh --boot")

  -- Wallpaper with swaybg (resolve symlink so the last-set wallpaper always loads on boot)
  hl.exec_cmd('IMG="$(readlink -f ~/.config/theme/current/background 2>/dev/null || readlink -f ~/.config/omarchy/current/background 2>/dev/null)"; [ -f "$IMG" ] && (pgrep -x swaybg >/dev/null || swaybg -i "$IMG" -m fill)')

  -- Clipboard manager
  hl.exec_cmd("pgrep -x wl-paste >/dev/null || wl-paste --watch cliphist store")
end)
