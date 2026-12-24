#!/bin/bash
# Keep Uthman's custom Quickshell as the sole desktop shell after Omarchy updates.
pkill -TERM -x omarchy-launch-shell 2>/dev/null || true
for pid in $(pgrep -x quickshell 2>/dev/null); do
  if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q '/usr/share/omarchy/shell'; then
    kill -TERM "$pid" 2>/dev/null || true
  fi
done
if ! pgrep -x quickshell >/dev/null 2>&1; then
  hyprctl eval 'hl.exec_cmd("quickshell -p ~/.config/quickshell")' >/dev/null 2>&1 || true
fi
