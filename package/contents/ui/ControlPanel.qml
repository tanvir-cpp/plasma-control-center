import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// macOS-style Control Center: floating glass tiles, monochrome symbolic icons.
Item {
    id: cc
    required property var ctl            // the PlasmoidItem holding state + actions

    readonly property real gu: Kirigami.Units.gridUnit
    readonly property real u: gu * 4.1    // one grid cell
    readonly property real gap: gu * 0.7
    readonly property color fg: Kirigami.Theme.textColor
    readonly property color bg: Kirigami.Theme.backgroundColor
    readonly property color accent: Kirigami.Theme.highlightColor
    function fa(al) { return Qt.rgba(fg.r, fg.g, fg.b, al) }
    function ba(al) { return Qt.rgba(bg.r, bg.g, bg.b, al) }
    function span(n) { return u * n + gap * (n - 1) }
    property string page: ""              // "", "wifi", "bt" or "apps"
    property bool editing: false          // edit mode: shortcut tiles can be removed / added
    function openPage(p) {
        page = p
        if (p === "wifi") ctl.loadWifi(true)
        else if (p === "bt") ctl.loadBt()
        else if (p === "apps") ctl.loadApps()
    }

    // pop-in used when the popup opens
    transformOrigin: Item.Top
    function playOpen() { openAnim.restart() }
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: cc; property: "opacity"; from: 0; to: 1; duration: 180 }
        NumberAnimation { target: cc; property: "scale"; from: 0.94; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    implicitWidth: span(4) + gap * 2
    implicitHeight: col.implicitHeight + gap * 2
    Layout.minimumWidth: implicitWidth
    Layout.minimumHeight: implicitHeight

    // ---------- building blocks ----------
    component Glass: Rectangle {
        id: g
        property bool hovered: gh.hovered
        property bool lit: false                       // accent-filled (e.g. Focus on)
        property bool pressed: false                   // set by interactive tiles for press feedback
        scale: pressed ? 0.96 : 1
        Behavior on scale {
            NumberAnimation { duration: g.pressed ? 90 : 260; easing.type: g.pressed ? Easing.OutCubic : Easing.OutBack; easing.overshoot: 2.2 }
        }
        color: lit ? cc.accent : cc.ba(hovered ? 0.95 : 0.90)
        // soft layered drop shadow (tinted with the accent when lit)
        Rectangle {
            z: -1; x: -1; y: 1; width: parent.width + 2; height: parent.height + 3
            radius: g.radius + 1
            color: g.lit ? Qt.rgba(cc.accent.r, cc.accent.g, cc.accent.b, 0.20) : Qt.rgba(0, 0, 0, 0.10)
        }
        Rectangle {
            z: -1; x: -2; y: 2; width: parent.width + 4; height: parent.height + 5
            radius: g.radius + 2
            color: g.lit ? Qt.rgba(cc.accent.r, cc.accent.g, cc.accent.b, 0.10) : Qt.rgba(0, 0, 0, 0.06)
        }
        border.width: 1
        border.color: cc.fa(hovered ? 0.26 : 0.16)
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
        // glass body: bright top, clear middle, light bouncing back up from the bottom edge
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.07) }
            }
        }
        // specular glints along the top and bottom edges
        Rectangle {
            x: g.radius * 0.7; y: 1; width: Math.max(0, g.width - g.radius * 1.4); height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, g.hovered ? 0.75 : 0.55) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {
            x: g.radius * 0.9; y: g.height - 2; width: Math.max(0, g.width - g.radius * 1.8); height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.18) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        HoverHandler { id: gh; cursorShape: Qt.PointingHandCursor }
    }

    component Glyph: Kirigami.Icon {
        property real size: cc.gu * 1.15
        width: size; height: size
        Layout.preferredWidth: size; Layout.preferredHeight: size
        isMask: true
    }

    // round icon used inside pills: accent-filled disc + white glyph when on
    component Disc: Rectangle {
        id: d
        property string icon
        property bool on
        width: cc.u * 0.62; height: width; radius: width / 2
        color: on ? cc.accent : cc.fa(0.20)
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {   // gloss
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, d.on ? 0.30 : 0.14) }
                GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Glyph { anchors.centerIn: parent; size: cc.gu * 1.4; source: d.icon; color: d.on ? "#ffffff" : cc.fg }
    }

    // two-column pill: disc + title/subtitle
    component Pill: Glass {
        id: p
        property string icon; property string title; property string sub; property bool on
        property bool fillOnActive: false
        property bool expandable: false
        signal clicked()
        signal expand()
        lit: fillOnActive && on
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: p.expandable ? p.expand() : p.clicked()
            onPressedChanged: p.pressed = pressed
        }
        Layout.preferredWidth: cc.span(2); Layout.preferredHeight: cc.u
        Layout.columnSpan: 2
        radius: height / 2
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: cc.u * 0.19; anchors.rightMargin: cc.gu * 0.45
            spacing: cc.gu * 0.45
            Disc {
                icon: p.icon; on: p.on && !p.fillOnActive
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: p.clicked()
                    onPressedChanged: p.pressed = pressed
                }
            }
            ColumnLayout {
                spacing: 0; Layout.fillWidth: true
                PlasmaComponents.Label {
                    text: p.title; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true
                    color: p.lit ? "#ffffff" : cc.fg
                }
                PlasmaComponents.Label {
                    visible: p.sub !== ""; text: p.sub; elide: Text.ElideRight; Layout.fillWidth: true
                    opacity: 0.7; font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: p.lit ? "#ffffff" : cc.fg
                }
            }
            Glyph { visible: p.expandable; size: cc.gu * 0.6; source: "go-next-symbolic"; color: cc.fg; opacity: 0.5 }
        }
    }

    // single round button
    component Round: Glass {
        id: r
        property string icon; property string tip; property bool on
        signal clicked()
        lit: on
        Layout.preferredWidth: cc.u; Layout.preferredHeight: cc.u
        radius: width / 2
        Glyph { anchors.centerIn: parent; size: cc.gu * 1.3; source: r.icon; color: r.on ? "#ffffff" : cc.fg }
        TapHandler { onTapped: r.clicked(); onPressedChanged: r.pressed = pressed }
        QQC.ToolTip.visible: hovered && tip !== ""
        QQC.ToolTip.text: tip
        QQC.ToolTip.delay: 500
    }

    // thin macOS slider
    component Slim: Item {
        id: s
        property real value; property real from: 0; property real to: 1
        signal moved(real v)
        Layout.fillWidth: true
        Layout.preferredHeight: cc.gu * 1.4
        readonly property real frac: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: ma.pressed ? 8 : 6; radius: height / 2
            color: cc.fa(0.22)
            Behavior on height { NumberAnimation { duration: 100 } }
            Rectangle {
                width: Math.max(track.height, track.width * s.frac); height: parent.height; radius: parent.radius
                color: cc.fg
                Behavior on width { enabled: !ma.pressed; NumberAnimation { duration: 120 } }
            }
        }
        Rectangle {   // glass knob
            id: knob
            width: cc.gu * 1.15; height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(s.width - width, track.width * s.frac - width / 2))
            Behavior on x { enabled: !ma.pressed; NumberAnimation { duration: 120 } }
            color: "#ffffff"
            border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.14)
            scale: ma.pressed ? 1.18 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 2 } }
            Rectangle { z: -1; x: -1; y: 1; width: parent.width + 2; height: parent.height + 3; radius: width / 2; color: Qt.rgba(0, 0, 0, 0.22) }
            Rectangle {
                anchors.fill: parent; radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.9) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.85, 0.85, 0.88, 0.5) }
                }
            }
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function at(x) { s.moved(s.from + Math.max(0, Math.min(1, x / width)) * (s.to - s.from)) }
            onPressed: m => at(m.x)
            onPositionChanged: m => at(m.x)
        }
    }

    component SliderCard: Glass {
        id: sc
        property string title; property string lowIcon; property string highIcon
        property alias value: sl.value
        property alias from: sl.from
        property alias to: sl.to
        property bool showOutput: false
        signal moved(real v)
        signal lowClicked()
        signal outputClicked()
        hovered: false
        Layout.columnSpan: 4
        Layout.preferredWidth: cc.span(4); Layout.preferredHeight: cc.u * 1.12
        radius: cc.gu * 1.4
        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: cc.gu; anchors.rightMargin: cc.gu * 0.8
            anchors.topMargin: cc.gu * 0.55; anchors.bottomMargin: cc.gu * 0.5
            spacing: 0
            PlasmaComponents.Label { text: sc.title; font.weight: Font.DemiBold }
            RowLayout {
                Layout.fillWidth: true
                spacing: cc.gu * 0.55
                Glyph {
                    size: cc.gu * 0.95; source: sc.lowIcon; color: cc.fg
                    TapHandler { onTapped: sc.lowClicked() }
                }
                Slim { id: sl; onMoved: v => sc.moved(v) }
                Glyph { size: cc.gu * 1.2; source: sc.highIcon; color: cc.fg }
                Rectangle {
                    visible: sc.showOutput
                    Layout.preferredWidth: cc.gu * 1.8; Layout.preferredHeight: Layout.preferredWidth
                    radius: width / 2; color: cc.fa(0.14)
                    Glyph { anchors.centerIn: parent; size: cc.gu * 0.95; source: "audio-speakers-symbolic"; color: cc.fg }
                    TapHandler { onTapped: sc.outputClicked() }
                }
            }
        }
    }

    // scrollbar-less list with smooth wheel scrolling:
    // mouse-wheel steps are animated, touchpad deltas are followed directly
    component SmoothList: ListView {
        id: slv
        Layout.fillWidth: true; Layout.fillHeight: true
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        onVisibleChanged: if (visible) positionViewAtBeginning()
        NumberAnimation {
            id: scrollAnim
            target: slv; property: "contentY"
            duration: 220; easing.type: Easing.OutCubic
        }
        WheelHandler {
            target: null
            onWheel: (ev) => {
                const minY = slv.originY
                const maxY = Math.max(minY, slv.originY + slv.contentHeight - slv.height)
                const pixel = ev.pixelDelta.y !== 0
                const dy = pixel ? ev.pixelDelta.y : ev.angleDelta.y / 120 * cc.gu * 3
                const base = scrollAnim.running ? scrollAnim.to : slv.contentY
                const to = Math.max(minY, Math.min(maxY, base - dy))
                scrollAnim.stop()
                if (pixel) {
                    slv.contentY = to
                } else {
                    scrollAnim.from = slv.contentY
                    scrollAnim.to = to
                    scrollAnim.start()
                }
                ev.accepted = true
            }
        }
    }

    // round back button used in the page headers
    component BackButton: Rectangle {
        signal clicked()
        Layout.preferredWidth: cc.gu * 1.9; Layout.preferredHeight: Layout.preferredWidth
        radius: width / 2; color: bh.hovered ? cc.fa(0.18) : cc.fa(0.10)
        Glyph { anchors.centerIn: parent; size: cc.gu * 0.9; source: "go-previous-symbolic"; color: cc.fg }
        HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: parent.clicked() }
    }

    // app shortcut tile: full-colour app icon; in edit mode a badge removes it
    component AppTile: Glass {
        id: at
        property string appId
        property bool editing
        readonly property var info: cc.ctl.appInfo[appId]
        Layout.preferredWidth: cc.u; Layout.preferredHeight: cc.u
        radius: width / 2
        Kirigami.Icon {
            anchors.centerIn: parent
            width: cc.gu * 2.1; height: width
            source: at.info && at.info.icon ? at.info.icon : "application-x-executable"
        }
        TapHandler {
            onTapped: at.editing ? cc.ctl.removeShortcut(at.appId) : cc.ctl.launchApp(at.appId)
            onPressedChanged: at.pressed = pressed
        }
        NumberAnimation on opacity { from: 0; to: 1; duration: 220 }
        QQC.ToolTip.visible: hovered && !editing
        QQC.ToolTip.text: info ? info.name : appId
        QQC.ToolTip.delay: 500
        // remove badge
        Rectangle {
            visible: at.editing
            width: cc.gu * 1.2; height: width; radius: width / 2
            x: cc.gu * 0.1; y: cc.gu * 0.1
            color: "#ff453a"
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: 2; radius: 1; color: "#ffffff" }
        }
    }

    // "Add Shortcut" page: searchable list of installed apps; tap to add / remove
    component AppPicker: Glass {
        id: ap
        signal back()
        hovered: false
        radius: cc.gu * 1.6
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: cc.gu * 0.8
            spacing: cc.gu * 0.4
            RowLayout {
                Layout.fillWidth: true
                spacing: cc.gu * 0.4
                BackButton { onClicked: ap.back() }
                PlasmaComponents.Label {
                    text: "App Shortcuts"; Layout.fillWidth: true
                    font.weight: Font.Bold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                }
            }
            PlasmaComponents.TextField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search apps…"
                clearButtonShown: true
                onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                Keys.onReturnPressed: if (apl.count > 0) cc.ctl.addShortcut(apl.model[0].id)
            }
            SmoothList {
                id: apl
                model: {
                    const t = search.text.trim().toLowerCase()
                    return t === "" ? cc.ctl.appList : cc.ctl.appList.filter(a => a.name.toLowerCase().indexOf(t) >= 0)
                }
                PlasmaComponents.Label {
                    anchors.centerIn: parent
                    visible: apl.count === 0
                    opacity: 0.6
                    text: cc.ctl.appList.length ? "No matching apps" : "Loading apps…"
                }
                delegate: Rectangle {
                    id: arow
                    required property var modelData
                    readonly property bool added: cc.ctl.shortcuts.indexOf(modelData.id) >= 0
                    width: ListView.view.width
                    height: cc.gu * 2.3
                    radius: cc.gu * 0.6
                    color: arowHover.hovered ? cc.fa(0.10) : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: cc.gu * 0.35; anchors.rightMargin: cc.gu * 0.5
                        spacing: cc.gu * 0.6
                        Kirigami.Icon {
                            Layout.preferredWidth: cc.gu * 1.6; Layout.preferredHeight: Layout.preferredWidth
                            source: arow.modelData.icon || "application-x-executable"
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            text: arow.modelData.name
                        }
                        Rectangle {
                            Layout.preferredWidth: cc.gu * 1.3; Layout.preferredHeight: Layout.preferredWidth
                            radius: width / 2
                            color: arow.added ? cc.accent : cc.fa(0.14)
                            Glyph {
                                anchors.centerIn: parent; size: cc.gu * 0.75
                                source: arow.added ? "checkmark-symbolic" : "list-add-symbolic"
                                color: arow.added ? "#ffffff" : cc.fg
                            }
                        }
                    }
                    HoverHandler { id: arowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: arow.added ? cc.ctl.removeShortcut(arow.modelData.id) : cc.ctl.addShortcut(arow.modelData.id)
                    }
                }
            }
        }
    }

    // expanded Wi-Fi / Bluetooth view
    component Detail: Glass {
        id: dv
        property string title; property bool on
        property var model: []
        property string emptyText
        signal toggle()
        signal back()
        signal pick(var item)
        hovered: false
        radius: cc.gu * 1.6
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: cc.gu * 0.8
            spacing: cc.gu * 0.4
            RowLayout {
                Layout.fillWidth: true
                spacing: cc.gu * 0.4
                BackButton { onClicked: dv.back() }
                PlasmaComponents.Label {
                    text: dv.title; Layout.fillWidth: true
                    font.weight: Font.Bold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                }
                // macOS-style toggle: accent-filled track when on, grey when off.
                // Purely bound to dv.on, so it always mirrors the real state.
                Rectangle {
                    id: sw
                    Layout.preferredWidth: cc.gu * 2.4; Layout.preferredHeight: cc.gu * 1.4
                    radius: height / 2
                    color: dv.on ? cc.accent : cc.fa(swHover.hovered ? 0.28 : 0.22)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Rectangle {
                        width: parent.height - cc.gu * 0.24; height: width
                        radius: width / 2
                        y: (parent.height - height) / 2
                        x: dv.on ? parent.width - width - y : y
                        color: "#ffffff"
                        border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.10)
                        Rectangle { z: -1; x: -1; y: 1; width: parent.width + 2; height: parent.height + 2; radius: width / 2; color: Qt.rgba(0, 0, 0, 0.20) }
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                    }
                    HoverHandler { id: swHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: dv.toggle() }
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: cc.fa(0.12) }
            SmoothList {
                id: lv
                model: dv.on ? dv.model : []
                // keep the top (connected item) in view unless the user scrolled down
                onModelChanged: if (contentY - originY < cc.gu * 3) positionViewAtBeginning()
                PlasmaComponents.Label {
                    anchors.centerIn: parent
                    visible: lv.count === 0
                    opacity: 0.6
                    text: dv.on ? dv.emptyText : dv.title + " is off"
                }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: ListView.view.width
                    height: cc.gu * 2.5
                    radius: cc.gu * 0.6
                    color: rowHover.hovered ? cc.fa(0.10) : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: cc.gu * 0.35; anchors.rightMargin: cc.gu * 0.5
                        spacing: cc.gu * 0.6
                        Rectangle {
                            Layout.preferredWidth: cc.gu * 1.8; Layout.preferredHeight: Layout.preferredWidth
                            radius: width / 2
                            color: row.modelData.active ? cc.accent : cc.fa(0.14)
                            Glyph {
                                anchors.centerIn: parent; size: cc.gu * 0.95
                                source: row.modelData.icon
                                color: row.modelData.active ? "#ffffff" : cc.fg
                            }
                        }
                        ColumnLayout {
                            spacing: 0; Layout.fillWidth: true
                            PlasmaComponents.Label {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: row.modelData.name
                                font.weight: row.modelData.active ? Font.DemiBold : Font.Normal
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                visible: text !== ""
                                text: row.modelData.detail
                                opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize
                            }
                        }
                        PlasmaComponents.BusyIndicator {
                            visible: ctl.busy === row.modelData.id
                            running: visible
                            Layout.preferredWidth: cc.gu * 1.2; Layout.preferredHeight: Layout.preferredWidth
                        }
                        Glyph {
                            visible: row.modelData.trailing !== "" && ctl.busy !== row.modelData.id
                            size: cc.gu * 0.85; source: row.modelData.trailing; color: cc.fg; opacity: 0.6
                        }
                    }
                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: dv.pick(row.modelData) }
                }
            }
        }
    }

    // ---------- layout ----------
    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: cc.gap
        spacing: cc.gap

        Item {
        Layout.preferredWidth: cc.span(4)
        Layout.preferredHeight: grid.implicitHeight

        Detail {
            anchors.fill: parent
            visible: opacity > 0
            opacity: cc.page === "wifi" || cc.page === "bt" ? 1 : 0
            scale: 0.96 + 0.04 * opacity
            Behavior on opacity { NumberAnimation { duration: 200 } }
            title: cc.page === "bt" ? "Bluetooth" : "Wi-Fi"
            on: cc.page === "bt" ? ctl.btOn : ctl.wifiOn
            model: cc.page === "bt" ? ctl.btList : ctl.wifiList
            emptyText: cc.page === "bt" ? "No paired devices" : "Searching for networks…"
            onBack: cc.page = ""
            onToggle: cc.page === "bt" ? ctl.toggleBt() : ctl.toggleWifi()
            onPick: item => cc.page === "bt" ? ctl.btPick(item) : ctl.wifiPick(item)
        }

        AppPicker {
            anchors.fill: parent
            visible: opacity > 0
            opacity: cc.page === "apps" ? 1 : 0
            scale: 0.96 + 0.04 * opacity
            Behavior on opacity { NumberAnimation { duration: 200 } }
            onBack: cc.page = ""
        }

        GridLayout {
            id: grid
            anchors.fill: parent
            visible: opacity > 0
            opacity: cc.page === "" ? 1 : 0
            scale: 0.98 + 0.02 * opacity
            Behavior on opacity { NumberAnimation { duration: 200 } }
            columns: 4
            rowSpacing: cc.gap
            columnSpacing: cc.gap

            // row 0
            Pill {
                icon: ctl.wifiOn ? "network-wireless-symbolic" : "network-wireless-disconnected-symbolic"
                title: "Wi-Fi"; sub: ctl.wifiOn ? (ctl.ssid || "Not Connected") : "Off"; on: ctl.wifiOn
                expandable: true
                onClicked: ctl.toggleWifi()
                onExpand: cc.openPage("wifi")
            }
            // now playing (2x2)
            Glass {
                id: np
                Layout.columnSpan: 2; Layout.rowSpan: 2
                Layout.preferredWidth: cc.span(2); Layout.preferredHeight: cc.span(2)
                radius: cc.gu * 1.6
                hovered: false
                readonly property var pl: ctl.player
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: cc.gu * 0.8
                    spacing: cc.gu * 0.25
                    Rectangle {
                        Layout.preferredWidth: cc.gu * 2.8; Layout.preferredHeight: Layout.preferredWidth
                        radius: cc.gu * 0.5; color: cc.fa(0.14); clip: true
                        Kirigami.ShadowedImage {
                            anchors.fill: parent; radius: parent.radius
                            source: np.pl ? np.pl.artUrl : ""
                            visible: status === Image.Ready
                            fillMode: Image.PreserveAspectCrop
                        }
                        Glyph {
                            anchors.centerIn: parent; source: "emblem-music-symbolic"; color: cc.fg
                            visible: !np.pl || !np.pl.artUrl || String(np.pl.artUrl) === ""
                        }
                    }
                    Item { Layout.fillHeight: true }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; elide: Text.ElideRight; font.weight: Font.DemiBold
                        text: np.pl && np.pl.track ? np.pl.track : "Not Playing"
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; elide: Text.ElideRight; opacity: 0.7
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        text: np.pl && np.pl.artist ? np.pl.artist : " "
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        opacity: np.pl ? 1 : 0.4
                        Item { Layout.fillWidth: true }
                        Glyph { source: "media-skip-backward-symbolic"; color: cc.fg; TapHandler { onTapped: if (np.pl) np.pl.Previous() } }
                        Item { Layout.fillWidth: true }
                        Glyph {
                            size: cc.gu * 1.5; color: cc.fg
                            source: np.pl && np.pl.playbackStatus === 2 ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                            TapHandler { onTapped: if (np.pl) np.pl.PlayPause() }
                        }
                        Item { Layout.fillWidth: true }
                        Glyph { source: "media-skip-forward-symbolic"; color: cc.fg; TapHandler { onTapped: if (np.pl) np.pl.Next() } }
                        Item { Layout.fillWidth: true }
                    }
                }
            }

            // row 1
            Pill {
                icon: ctl.btOn ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic"
                title: "Bluetooth"; sub: ctl.btSub; on: ctl.btOn
                expandable: true
                onClicked: ctl.toggleBt()
                onExpand: cc.openPage("bt")
            }

            // row 2
            Pill {
                icon: "contrast-symbolic"
                title: "Dark Mode"; sub: ctl.darkOn ? "On" : "Off"; on: ctl.darkOn
                onClicked: ctl.toggleDark()
            }
            Round { icon: Qt.resolvedUrl("../icons/night-light.svg"); tip: "Night Light"; on: ctl.nightOn; onClicked: ctl.toggleNight() }
            Round { icon: "network-flightmode-on"; tip: "Airplane Mode"; on: ctl.airplaneOn; onClicked: ctl.toggleAirplane() }

            // row 3
            Round { icon: "tool_rect_selection-symbolic"; tip: "Screenshot"; onClicked: ctl.screenshot() }
            Round { icon: "lock-symbolic"; tip: "Lock Screen"; onClicked: ctl.lock() }
            Pill {
                icon: "weather-clear-night-symbolic"
                title: "Focus"; sub: ctl.dndOn ? "Do Not Disturb" : "Off"; on: ctl.dndOn
                fillOnActive: true
                onClicked: ctl.toggleDnd()
            }

            // sliders
            SliderCard {
                title: "Display"
                lowIcon: "brightness-low-symbolic"; highIcon: "brightness-high-symbolic"
                from: 0; to: ctl.brightMax; value: ctl.bright
                onMoved: v => ctl.setBrightness(v)
            }
            SliderCard {
                title: "Sound"
                lowIcon: ctl.muted ? "audio-volume-muted-symbolic" : "audio-volume-low-symbolic"
                highIcon: "audio-volume-high-symbolic"
                from: 0; to: 1; value: ctl.muted ? 0 : ctl.volume
                showOutput: true
                onMoved: v => ctl.setVolume(v)
                onLowClicked: ctl.toggleMute()
                onOutputClicked: ctl.openSoundSettings()
            }

            // app shortcuts (4 per row); in edit mode a "+" tile opens the app picker
            Repeater {
                model: ctl.shortcuts
                AppTile { required property string modelData; appId: modelData; editing: cc.editing }
            }
            Round {
                visible: cc.editing
                icon: "list-add-symbolic"; tip: "Add App Shortcut"
                onClicked: cc.openPage("apps")
            }
        }
        }

        // footer: settings shortcut + "Edit" (toggles shortcut edit mode)
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: cc.gu * 0.5
            Glass {
                visible: cc.page !== "apps"
                Layout.preferredHeight: cc.gu * 1.7
                Layout.preferredWidth: footer.implicitWidth + cc.gu * 1.6
                radius: height / 2
                PlasmaComponents.Label {
                    id: footer; anchors.centerIn: parent
                    text: cc.page === "wifi" ? "Wi-Fi Settings…" : cc.page === "bt" ? "Bluetooth Settings…" : "System Settings"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
                TapHandler { onTapped: ctl.openSettings(cc.page) }
            }
            Glass {
                visible: cc.page === "" || cc.page === "apps"
                lit: cc.editing
                Layout.preferredHeight: cc.gu * 1.7
                Layout.preferredWidth: editLabel.implicitWidth + cc.gu * 1.6
                radius: height / 2
                PlasmaComponents.Label {
                    id: editLabel; anchors.centerIn: parent
                    text: cc.editing ? "Done" : "Edit"
                    color: cc.editing ? "#ffffff" : cc.fg
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: cc.editing ? Font.DemiBold : Font.Normal
                }
                TapHandler { onTapped: { cc.editing = !cc.editing; if (!cc.editing) cc.page = "" } }
            }
        }
    }
}
