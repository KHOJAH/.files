-- Autostart processes for KHOJAH rice on Omarchy

hl.on("hyprland.start", function()
  -- Stop Omarchy's native shell and ensure our custom Quickshell is the sole shell
  hl.exec_cmd("~/.config/quickshell/scripts/ensure-shell.sh --boot")

  -- Wallpaper with swaybg
  hl.exec_cmd("pgrep -x swaybg >/dev/null || swaybg -i ~/.config/theme/current/background -m fill")

  -- Clipboard manager
  hl.exec_cmd("pgrep -x wl-paste >/dev/null || wl-paste --watch cliphist store")
end)
