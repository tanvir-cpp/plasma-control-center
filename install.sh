#!/usr/bin/env bash
# Install or upgrade the Control Center widget for the current user.
# On a fresh install it is also added to your panel; pass --no-panel to skip that.
set -euo pipefail
cd "$(dirname "$0")"
ID=com.github.tanvir-cpp.plasma-control-center
add_panel=1
[ "${1:-}" = "--no-panel" ] && add_panel=0

# run a Plasma desktop script in the running shell and print its output
plasma_script() {
  busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$1" 2>/dev/null \
    | sed -n 's/^s "\(.*\)"$/\1/p'
}

if kpackagetool6 -t Plasma/Applet -l 2>/dev/null | grep -qx "$ID"; then
  kpackagetool6 -t Plasma/Applet -u package
  echo "Upgraded. Restart Plasma to load the new version:  systemctl --user restart plasma-plasmashell"
else
  kpackagetool6 -t Plasma/Applet -i package
  added=""
  if ((add_panel)); then
    # add to the panel holding the system tray (or the first panel), unless it is already on one
    added=$(plasma_script "
      var id = '$ID', ps = panels();
      if (ps.some(function (p) { return p.widgets(id).length > 0 })) print('present');
      else if (!ps.length) print('nopanel');
      else {
        var p = ps.filter(function (p) { return p.widgets('org.kde.plasma.systemtray').length > 0 })[0] || ps[0];
        p.addWidget(id); print('added');
      }") || true
  fi
  case "$added" in
    added)   echo "Installed and added to your panel. Click the new icon to open Control Center." ;;
    present) echo "Installed. It is already on your panel." ;;
    *)       echo "Installed. Right-click your panel → Add or Manage Widgets… → search \"Control Center\"." ;;
  esac
fi

missing=()
for c in nmcli bluetoothctl wpctl busctl kreadconfig6 kwriteconfig6 plasma-apply-colorscheme; do
  command -v "$c" >/dev/null || missing+=("$c")
done
if ((${#missing[@]})); then
  echo "Note: these optional tools were not found, so some tiles will not work: ${missing[*]}"
fi
