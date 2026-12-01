#!/usr/bin/env bash
# Install or upgrade the Control Center widget for the current user.
set -euo pipefail
cd "$(dirname "$0")"
ID=com.github.tanvir-cpp.plasma-control-center

if kpackagetool6 -t Plasma/Applet -l 2>/dev/null | grep -qx "$ID"; then
  kpackagetool6 -t Plasma/Applet -u package
  echo "Upgraded. Restart Plasma to load the new version:  systemctl --user restart plasma-plasmashell"
else
  kpackagetool6 -t Plasma/Applet -i package
  echo "Installed. Right-click your panel → Add or Manage Widgets… → search \"Control Center\"."
fi

missing=()
for c in nmcli bluetoothctl wpctl busctl gdbus kreadconfig6 kwriteconfig6 plasma-apply-colorscheme; do
  command -v "$c" >/dev/null || missing+=("$c")
done
if ((${#missing[@]})); then
  echo "Note: these optional tools were not found, so some tiles will not work: ${missing[*]}"
fi
