#!/usr/bin/env bash
# Remove the Control Center widget for the current user.
set -euo pipefail
kpackagetool6 -t Plasma/Applet -r com.github.tanvir-cpp.plasma-control-center
echo "Removed. Restart Plasma if the widget is still on a panel:  systemctl --user restart plasma-plasmashell"
