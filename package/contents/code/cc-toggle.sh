#!/bin/bash
# Helper for the Control Center widget.
# usage: cc-toggle.sh nightlight|dnd on|off|status
#        cc-toggle.sh wifi list|rescan|connect <ssid>|disconnect <ssid>
#        cc-toggle.sh bt list|connect <mac>|disconnect <mac>
#        cc-toggle.sh apps list|launch <desktop-id>
case "$1:$2" in
  nightlight:on)  kwriteconfig6 --notify --file kwinrc --group NightColor --key Active true ;;
  nightlight:off) kwriteconfig6 --notify --file kwinrc --group NightColor --key Active false ;;
  nightlight:status) busctl --user get-property org.kde.KWin /org/kde/KWin/NightLight org.kde.KWin.NightLight enabled | cut -d' ' -f2 ;;
  dnd:on)  kwriteconfig6 --notify --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil 2099-01-01T00:00:00 ;;
  dnd:off) kwriteconfig6 --notify --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil --delete ;;
  dnd:status) v=$(kreadconfig6 --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil)  # active only while the inhibit time is still in the future
    t=$(date -d "$v" +%s 2>/dev/null); [ -n "$t" ] && [ "$t" -gt "$(date +%s)" ] && echo true || echo false ;;
  wifi:list) nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list 2>/dev/null ;;
  wifi:rescan) nmcli dev wifi rescan 2>/dev/null; true ;;
  wifi:connect) if nmcli -t -f NAME con show | grep -qxF -- "$3"; then nmcli con up id "$3"; else nmcli dev wifi connect "$3"; fi ;;
  wifi:disconnect) # take down the active wifi connection for this SSID, whatever its profile is named
    for u in $(nmcli -g UUID,TYPE con show --active | sed -n 's/:802-11-wireless$//p'); do
      [ "$(nmcli -e no -g 802-11-wireless.ssid con show uuid "$u")" = "$3" ] && nmcli con down uuid "$u"
    done; true ;;
  bt:list)
    bluetoothctl devices Paired | while read -r _ mac name; do
      info=$(bluetoothctl info "$mac")
      icon=$(sed -n 's/^\s*Icon: //p' <<<"$info")
      conn=$(sed -n 's/^\s*Connected: //p' <<<"$info")
      batt=$(sed -n 's/^\s*Battery Percentage: .*(\([0-9]*\)).*/\1/p' <<<"$info")
      printf '%s\t%s\t%s\t%s\t%s\n' "$mac" "$icon" "$conn" "$batt" "$name"
    done ;;
  bt:connect) bluetoothctl connect "$3" ;;
  bt:disconnect) bluetoothctl disconnect "$3" ;;
  apps:list) # visible apps as "id<TAB>icon<TAB>name"; earlier XDG dirs override later ones
    lang=${LANG%%.*}; lang=${lang%%@*}
    i=0
    IFS=: read -ra dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for d in "${dirs[@]}"; do
      a="$d/applications"; [ -d "$a" ] || continue
      i=$((i + 1))
      find -L "$a" -name '*.desktop' -print0 2>/dev/null | xargs -0r awk -v base="$a/" -v ord="$i" -v l1="$lang" -v l2="${lang%%_*}" '
        function flush() {
          if (file == "") return
          id = substr(file, length(base) + 1); gsub("/", "-", id)
          nm = (n1 != "") ? n1 : (n2 != "") ? n2 : n0
          show = (type == "Application" && nm != "" && !hidden) ? 1 : 0
          printf "%s\t%d\t%d\t%s\t%s\n", id, ord, show, icon, nm
        }
        FNR == 1 { flush(); file = FILENAME; sec = 0; n0 = n1 = n2 = icon = type = ""; hidden = 0 }
        /^\[/ { sec = ($0 == "[Desktop Entry]"); next }
        !sec { next }
        /^Name=/ { n0 = substr($0, 6) }
        index($0, "Name[" l1 "]=") == 1 { n1 = substr($0, length(l1) + 8) }
        index($0, "Name[" l2 "]=") == 1 { n2 = substr($0, length(l2) + 8) }
        /^Icon=/ { icon = substr($0, 6) }
        /^Type=/ { type = substr($0, 6) }
        /^(NoDisplay|Hidden)=true/ { hidden = 1 }
        END { flush() }'
    done | sort -t$'\t' -k1,1 -k2,2n | awk -F'\t' '$1 != last { last = $1; if ($3 == 1) printf "%s\t%s\t%s\n", $1, $4, $5 }' ;;
  apps:launch) # gtk-launch fails fast on a bad id; otherwise run the .desktop file directly
    # (kstart --application hangs instead of failing, so it is not used)
    id=${3%.desktop}
    if command -v gtk-launch >/dev/null && timeout 10 gtk-launch "$id" >/dev/null 2>&1; then exit 0; fi
    IFS=: read -ra dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for d in "${dirs[@]}"; do   # desktop id "a-b.desktop" may live at applications/a/b.desktop
      f="$d/applications/$id.desktop"; [ -f "$f" ] || f="$d/applications/${id//-//}.desktop"
      [ -f "$f" ] || continue
      setsid -f kioclient exec "$f" >/dev/null 2>&1 || setsid -f gio launch "$f" >/dev/null 2>&1
      exit 0
    done
    exit 1 ;;
  *) echo "usage: cc-toggle.sh nightlight|dnd on|off|status" >&2; exit 1 ;;
esac
