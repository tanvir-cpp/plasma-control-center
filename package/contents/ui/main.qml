import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ---------- state ----------
    property bool wifiOn: false
    property string ssid: ""
    property bool btOn: false
    property var wifiList: []
    property var btList: []
    property string busy: ""
    readonly property string btSub: {
        if (!btOn) return "Off"
        const c = btList.filter(d => d.active).map(d => d.name)
        return c.length ? c.join(", ") : "On"
    }
    property bool darkOn: false
    property bool dndOn: false
    property bool nightOn: false
    property bool airplaneOn: !wifiOn && !btOn
    property real volume: 0
    property bool muted: false
    property int bright: 0
    property int brightMax: 1
    readonly property var player: mpris.currentPlayer
    // app shortcuts: desktop-file ids saved in the widget config; appList/appInfo come from the helper
    readonly property var shortcuts: Plasmoid.configuration.shortcuts
    property var appList: []
    property var appInfo: ({})

    readonly property string bc: "busctl --user call org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl "
    // helper script shipped inside this package (run through bash so the exec bit does not matter)
    readonly property string helper: "bash " + q(decodeURIComponent(Qt.resolvedUrl("../code/cc-toggle.sh").toString().replace(/^file:\/\//, ""))) + " "

    Plasmoid.icon: "configure-symbolic"
    toolTipMainText: "Control Center"
    preferredRepresentation: compactRepresentation

    Mpris.Mpris2Model { id: mpris }

    P5Support.DataSource {
        id: sh
        engine: "executable"
        connectedSources: []
        property var handlers: ({})
        property int seq: 0
        property var inflight: ({})
        property var pending: ({})
        onNewData: (src, data) => {
            const cb = handlers[src]
            delete handlers[src]
            disconnectSource(src)
            // strip only trailing whitespace: leading spaces can be significant (nmcli IN-USE column)
            if (cb) cb((data["stdout"] || "").replace(/\s+$/, ""))
        }
        // each call gets a unique source name, so repeating a command that is still running is not dropped
        function run(cmd, cb) {
            const src = cmd + " #" + (++seq)
            if (cb) handlers[src] = cb
            connectSource(src)
        }
        // one command per key in flight; while busy only the newest command is kept and run next
        function runLatest(key, cmd) {
            if (inflight[key]) { pending[key] = cmd; return }
            inflight[key] = true
            run(cmd, () => {
                inflight[key] = false
                const next = pending[key]
                delete pending[key]
                if (next) runLatest(key, next)
            })
        }
    }

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    function wifiIcon(sig) {
        return "network-wireless-signal-" + (sig >= 75 ? "excellent" : sig >= 50 ? "good" : sig >= 25 ? "ok" : "weak") + "-symbolic"
    }
    function loadWifi(rescan) {
        if (rescan) sh.run(helper + "wifi rescan", () => loadWifi(false))
        sh.run(helper + "wifi list", o => {
            const best = {}
            for (const line of o.split("\n")) {
                if (line.length < 3) continue
                const active = line[0] === "*"
                const rest = line.substring(2)
                const a = rest.indexOf(":"), b = rest.indexOf(":", a + 1)
                const sig = parseInt(rest.substring(0, a)) || 0
                const sec = rest.substring(a + 1, b)
                const ssid = rest.substring(b + 1).replace(/\\:/g, ":").replace(/\\\\/g, "\\")
                if (!ssid) continue
                const cur = best[ssid]
                if (!cur || active || (!cur.active && sig > cur.signal))
                    best[ssid] = { id: ssid, name: ssid, signal: sig, active: active || (cur ? cur.active : false),
                                   secure: sec !== "" && sec !== "--" }
            }
            const list = Object.values(best)
            const cur = list.find(n => n.active)
            root.ssid = cur ? cur.name : ""
            wifiList = list
                .sort((x, y) => (y.active - x.active) || (y.signal - x.signal))
                .map(n => Object.assign(n, { icon: wifiIcon(n.signal),
                                             detail: n.active ? "Connected" : "",
                                             trailing: n.secure ? "object-locked-symbolic" : "" }))
        })
    }
    function wifiPick(n) {
        if (busy !== "") return
        busy = n.id
        sh.run(helper + "wifi " + (n.active ? "disconnect " : "connect ") + q(n.id), () => {
            busy = ""; loadWifi(false)
        })
    }
    function btIcon(kind) {
        const known = ["audio-headset", "audio-headphones", "input-mouse", "input-keyboard", "phone", "computer", "audio-speakers"]
        if (kind === "audio-card") return "audio-speakers-symbolic"
        return known.indexOf(kind) >= 0 ? kind + "-symbolic" : "network-bluetooth-symbolic"
    }
    function loadBt() {
        sh.run(helper + "bt list", o => {
            btList = o.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
                const f = l.split("\t")
                const active = f[2] === "yes"
                const parts = []
                if (active) parts.push("Connected")
                if (f[3]) parts.push(f[3] + "%")
                return { id: f[0], name: f.slice(4).join("\t"), icon: btIcon(f[1]), active: active,
                         detail: parts.join(" · "), trailing: f[3] ? "battery-good-symbolic" : "" }
            }).sort((x, y) => y.active - x.active)
        })
    }
    function btPick(d) {
        if (!btOn || busy !== "") return
        busy = d.id
        sh.run(helper + "bt " + (d.active ? "disconnect " : "connect ") + d.id, () => { busy = ""; loadBt() })
    }

    // refresh the open list while it is showing
    Timer {
        interval: 5000; repeat: true
        running: popup.visible && (panelItem.page === "wifi" || panelItem.page === "bt")
        onTriggered: panelItem.page === "bt" ? (root.syncBt(), root.loadBt()) : (root.syncWifi(), root.loadWifi(false))
    }

    // ---------- actions ----------
    function refresh() {
        syncWifi()
        loadWifi(false)  // also sets ssid
        syncBt()
        loadBt()
        sh.run("kreadconfig6 --file kdeglobals --group General --key ColorScheme", o => darkOn = o.toLowerCase().indexOf("dark") >= 0)
        sh.run(helper + "dnd status", o => dndOn = (o === "true"))
        sh.run(helper + "nightlight status", o => nightOn = (o === "true"))
        sh.run("wpctl get-volume @DEFAULT_AUDIO_SINK@", o => {
            const m = o.match(/([0-9.]+)/)
            volume = m ? parseFloat(m[1]) : 0
            muted = o.indexOf("MUTED") >= 0
        })
        sh.run(bc + "brightnessMax", o => {
            const m = o.match(/i (\d+)/); if (m) brightMax = parseInt(m[1])
            sh.run(bc + "brightness", b => { const n = b.match(/i (\d+)/); if (n) bright = parseInt(n[1]) })
        })
    }
    // read the real radio state (a toggle can fail, e.g. rfkill, or change outside the widget)
    function syncWifi() { sh.run("nmcli radio wifi", o => wifiOn = (o === "enabled")) }
    function syncBt()   { sh.run("bluetoothctl show | grep -c 'Powered: yes'", o => btOn = (o === "1")) }
    function toggleWifi()  { wifiOn = !wifiOn; sh.run("nmcli radio wifi " + (wifiOn ? "on" : "off"), () => { syncWifi(); loadWifi(wifiOn) }) }
    function toggleBt()    { btOn = !btOn; sh.run("bluetoothctl power " + (btOn ? "on" : "off"), () => { syncBt(); loadBt() }) }
    function toggleDark()  { sh.run("plasma-apply-colorscheme " + (darkOn ? "BreezeLight" : "BreezeDark")); darkOn = !darkOn }
    function toggleDnd()   { sh.run(helper + "dnd " + (dndOn ? "off" : "on")); dndOn = !dndOn }
    function toggleNight() { sh.run(helper + "nightlight " + (nightOn ? "off" : "on")); nightOn = !nightOn }
    function toggleAirplane() {
        const on = !airplaneOn
        sh.run(on ? "nmcli radio wifi off; bluetoothctl power off" : "nmcli radio wifi on; bluetoothctl power on")
        wifiOn = !on; btOn = !on
    }
    function setBrightness(v) { bright = v; sh.runLatest("brightness", bc + "setBrightness i " + Math.round(Math.max(v, brightMax * 0.02))) }
    function setVolume(v)     { volume = v; if (muted) { muted = false; sh.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0") } sh.runLatest("volume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + v.toFixed(2)) }
    function toggleMute()     { sh.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"); muted = !muted }
    function screenshot()     { popup.visible = false; sh.run("sleep 0.4; spectacle -r") }
    function lock()           { popup.visible = false; sh.run("loginctl lock-session") }
    function openSettings(p)  { popup.visible = false; sh.run("systemsettings" + (p === "wifi" ? " kcm_networkmanagement" : p === "bt" ? " kcm_bluetooth" : "")) }
    function loadApps() {
        sh.run(helper + "apps list", o => {
            const info = {}
            appList = o.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
                const f = l.split("\t")
                return info[f[0]] = { id: f[0], icon: f[1], name: f.slice(2).join("\t") }
            }).sort((x, y) => x.name.localeCompare(y.name))
            appInfo = info
        })
    }
    function launchApp(id)  { popup.visible = false; sh.run(helper + "apps launch " + q(id)) }
    function addShortcut(id)    { if (shortcuts.indexOf(id) < 0) Plasmoid.configuration.shortcuts = Array.from(shortcuts).concat([id]) }
    function removeShortcut(id) { Plasmoid.configuration.shortcuts = Array.from(shortcuts).filter(s => s !== id) }
    function openSoundSettings() { popup.visible = false; sh.run("systemsettings kcm_pulseaudio") }

    // ---------- panel icon ----------
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        onClicked: popup.visible = !popup.visible
        Kirigami.Icon {
            anchors.fill: parent
            source: "configure-symbolic"
            isMask: true
            color: Kirigami.Theme.textColor
            active: compact.containsMouse || popup.visible
        }
        Component.onCompleted: popup.visualParent = compact
    }

    // borderless popup: tiles float directly over the desktop
    PlasmaCore.Dialog {
        id: popup
        location: Plasmoid.location
        backgroundHints: PlasmaCore.Dialog.NoBackground
        type: PlasmaCore.Dialog.AppletPopup
        hideOnWindowDeactivate: true
        flags: Qt.WindowStaysOnTopHint
        onVisibleChanged: if (visible) { root.refresh(); requestActivate(); panelItem.playOpen() } else { panelItem.page = ""; panelItem.editing = false }
        mainItem: ControlPanel {
            id: panelItem
            ctl: root
            focus: true
            Keys.onEscapePressed: if (page !== "") page = ""; else if (editing) editing = false; else popup.visible = false
        }
    }

    // used only when previewing the widget in a window (plasmawindowed)
    fullRepresentation: ControlPanel { ctl: root }

    Component.onCompleted: { refresh(); loadApps() }
}
