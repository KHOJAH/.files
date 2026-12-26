#!/bin/bash
# Keep custom Quickshell as the sole desktop shell after Omarchy updates,
# and keep owed.service masked so swaybg stays the single wallpaper renderer.
systemctl --user mask --now owed.service >/dev/null 2>&1 || true
exec "$HOME/.config/quickshell/scripts/ensure-shell.sh"
