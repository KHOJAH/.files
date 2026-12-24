#!/bin/bash
# Ensure KHOJAH's custom Quickshell is the sole desktop shell (stops Omarchy's native shell).

stop_native_shell() {
  for p in /proc/[0-9]*; do
    pid="${p#/proc/}"
    [[ "$pid" == "$$" || "$pid" == "$PPID" ]] && continue
    [[ -r "$p/cmdline" ]] || continue
    cmd=""
    { cmd=$(tr '\0' ' ' < "$p/cmdline"); } 2>/dev/null || continue
    if [[ "$cmd" == *"/usr/share/omarchy/bin/omarchy-launch-shell"* ]] || \
       [[ "$cmd" == *"quickshell"*"/usr/share/omarchy/shell"* ]]; then
      kill -TERM "$pid" 2>/dev/null || true
    fi
  done
}

custom_running() {
  for p in /proc/[0-9]*; do
    pid="${p#/proc/}"
    [[ "$pid" == "$$" || "$pid" == "$PPID" ]] && continue
    [[ -r "$p/cmdline" ]] || continue
    cmd=""
    { cmd=$(tr '\0' ' ' < "$p/cmdline"); } 2>/dev/null || continue
    if [[ "$cmd" == *"quickshell"*".config/quickshell"* && "$cmd" != *" ipc "* && "$cmd" != *"ensure-shell.sh"* ]]; then
      return 0
    fi
  done
  return 1
}

# Stop native Omarchy shell supervisor + instance (retry briefly during login race)
for _ in 1 2 3 4 5; do
  stop_native_shell
  if [[ "${1:-}" != "--boot" ]]; then
    break
  fi
  sleep 0.4
done

if ! custom_running; then
  hyprctl eval 'hl.exec_cmd("quickshell -p ~/.config/quickshell")' >/dev/null 2>&1 || \
    nohup setsid quickshell -p "$HOME/.config/quickshell" >/dev/null 2>&1 </dev/null &
fi
