#!/usr/bin/env bash
# Remove the Control Center widget for the current user (and from any panel it is on).
set -euo pipefail
ID=com.github.tanvir-cpp.plasma-control-center
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "
  panels().forEach(function (p) { p.widgets('$ID').forEach(function (w) { w.remove() }) })" >/dev/null 2>&1 || true
kpackagetool6 -t Plasma/Applet -r "$ID"
echo "Removed."
