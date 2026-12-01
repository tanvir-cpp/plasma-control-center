#!/bin/bash
# Helper for the Control Center widget.
# usage: cc-toggle.sh nightlight|dnd on|off|status
#        cc-toggle.sh wifi list|rescan|connect <ssid>|disconnect <ssid>
#        cc-toggle.sh bt list|connect <mac>|disconnect <mac>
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
  *) echo "usage: cc-toggle.sh nightlight|dnd on|off|status" >&2; exit 1 ;;
esac
