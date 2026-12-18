import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import Quickshell.Bluetooth
import Quickshell.Networking
import "components"
import "popovers"

Scope {
    id: barScope

    property string activePopover: ""
    property string hoveredIcon: ""
    property int audioRightMargin: 10
    property int wifiRightMargin: 10
    property int btRightMargin: 10
    property int powerRightMargin: 10
    property int batRightMargin: 10
    property int billableRightMargin: 280
    property int transitRightMargin: 220
    property int briefingRightMargin: 190
    property bool notifDnd: false
    property int notifCount: 0
    signal toggleNotifDrawer()

    readonly property bool isClickPopover: activePopover === "briefing" || activePopover === "billable" || activePopover === "transit"
    readonly property bool anyCardHovered: audioPop.cardHovered || wifiPop.cardHovered || btPop.cardHovered || powerPop.cardHovered || batPop.cardHovered || calPop.cardHovered || briefingPop.cardHovered || billablePop.cardHovered || transitPop.cardHovered

    onAnyCardHoveredChanged: {
        if (anyCardHovered) hoverCloseTimer.stop()
        else if (hoveredIcon === "" && activePopover !== "" && !isClickPopover) hoverCloseTimer.restart()
    }

    Timer {
        id: hoverCloseTimer
        interval: 180
        onTriggered: {
            if (barScope.hoveredIcon === "" && !barScope.anyCardHovered && !barScope.isClickPopover) {
                barScope.activePopover = ""
            }
        }
    }

    function positionPopover(name, item, win) {
        if (!item || !win) return
        var pop = name === "audio" ? audioPop : (name === "wifi" ? wifiPop : (name === "bluetooth" ? btPop : (name === "power" ? powerPop : (name === "battery" ? batPop : (name === "briefing" ? briefingPop : (name === "billable" ? billablePop : (name === "transit" ? transitPop : null)))))))
        if (!pop) return
        var iconCenter = item.mapToItem(null, item.width / 2, 0).x
        var distFromRight = (win.width - iconCenter) + 10
        var margin = Math.max(10, Math.min(Math.max(10, win.width - pop.panelWidth + 10), Math.round(distFromRight - pop.panelWidth / 2)))
        if (name === "audio") audioRightMargin = margin
        else if (name === "wifi") wifiRightMargin = margin
        else if (name === "bluetooth") btRightMargin = margin
        else if (name === "power") powerRightMargin = margin
        else if (name === "battery") batRightMargin = margin
        else if (name === "briefing") briefingRightMargin = margin
        else if (name === "billable") billableRightMargin = margin
        else if (name === "transit") transitRightMargin = margin
    }

    function togglePopover(name) {
        hoverCloseTimer.stop()
        activePopover = (activePopover === name) ? "" : name
    }

    function hoverEnter(name, item, win) {
        hoverCloseTimer.stop()
        positionPopover(name, item, win)
        hoveredIcon = name
        activePopover = name
    }

    function hoverExit(name) {
        if (hoveredIcon === name) hoveredIcon = ""
        if (hoveredIcon === "" && !anyCardHovered) hoverCloseTimer.restart()
    }

    AudioPopover {
        id: audioPop
        open: barScope.activePopover === "audio"
        rightMargin: barScope.audioRightMargin
        onDismissed: if (barScope.activePopover === "audio") barScope.activePopover = ""
    }
    NetworkPopover {
        id: wifiPop
        open: barScope.activePopover === "wifi"
        rightMargin: barScope.wifiRightMargin
        onDismissed: if (barScope.activePopover === "wifi") barScope.activePopover = ""
    }
    BluetoothPopover {
        id: btPop
        open: barScope.activePopover === "bluetooth"
        rightMargin: barScope.btRightMargin
        onDismissed: if (barScope.activePopover === "bluetooth") barScope.activePopover = ""
    }
    PowerPopover {
        id: powerPop
        open: barScope.activePopover === "power"
        rightMargin: barScope.powerRightMargin
        currentClass: barScope.powerClass
        onModeSelected: (m) => {
            barScope.powerClass = m
            if (m === "low") { barScope.powerIcon = "󰌪"; barScope.powerText = "󰌪 Low" }
            else if (m === "high") { barScope.powerIcon = "󰗑"; barScope.powerText = "󰗑 High" }
            else if (m === "server") { barScope.powerIcon = "󰒍"; barScope.powerText = "󰒍 Server" }
            else { barScope.powerIcon = "󰑐"; barScope.powerText = "󰑐 Auto" }
        }
        onModeChanged: powerProc.running = true
        onDismissed: if (barScope.activePopover === "power") barScope.activePopover = ""
    }
    BatteryPopover {
        id: batPop
        open: barScope.activePopover === "battery"
        rightMargin: barScope.batRightMargin
        onDismissed: if (barScope.activePopover === "battery") barScope.activePopover = ""
    }
    CalendarPopover {
        id: calPop
        open: barScope.activePopover === "calendar"
        onDismissed: if (barScope.activePopover === "calendar") barScope.activePopover = ""
    }
    BriefingPopover {
        id: briefingPop
        open: barScope.activePopover === "briefing"
        rightMargin: barScope.briefingRightMargin
        onToggleRequested: barScope.togglePopover("briefing")
        onDismissed: if (barScope.activePopover === "briefing") barScope.activePopover = ""
    }
    BillablePopover {
        id: billablePop
        open: barScope.activePopover === "billable"
        rightMargin: barScope.billableRightMargin
        onToggleRequested: barScope.togglePopover("billable")
        onDismissed: if (barScope.activePopover === "billable") barScope.activePopover = ""
    }
    TransitPopover {
        id: transitPop
        open: barScope.activePopover === "transit"
        rightMargin: barScope.transitRightMargin
        onToggleRequested: barScope.togglePopover("transit")
        onDismissed: if (barScope.activePopover === "transit") barScope.activePopover = ""
    }

    PwObjectTracker {
        objects: {
            var arr = []
            if (Pipewire.defaultAudioSink) arr.push(Pipewire.defaultAudioSink)
            if (Pipewire.defaultAudioSource) arr.push(Pipewire.defaultAudioSource)
            return arr
        }
    }

    property bool micActive: false

    Process {
        id: micProc
        command: ["pactl", "-f", "json", "list", "source-outputs"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(this.text || "[]")
                    var active = false
                    for (var i = 0; i < list.length; i++) {
                        if (!list[i].corked) {
                            active = true
                            break
                        }
                    }
                    barScope.micActive = active
                } catch (e) {
                    barScope.micActive = false
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: micProc.running = true
    }

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    // Shared power-mode status polled from existing power-mode.sh
    property string powerText: "󰑐 Auto"
    property string powerIcon: "󰑐"
    property string powerTooltip: ""
    property string powerClass: "auto"

    Process {
        id: powerProc
        command: ["/bin/sh", "-c", "~/.config/hypr/scripts/power-mode.sh status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text.trim())
                    barScope.powerText = parsed.text || "󰑐 Auto"
                    barScope.powerIcon = barScope.powerText.split(" ")[0] || "󰑐"
                    barScope.powerTooltip = parsed.tooltip || ""
                    barScope.powerClass = parsed.class || "auto"
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 8000
        running: true
        repeat: true
        onTriggered: powerProc.running = true
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWin
            required property var modelData
            screen: modelData

            readonly property bool compact: modelData.name === "eDP-1"
            readonly property var hyprMon: {
                var mons = Hyprland.monitors ? Hyprland.monitors.values : []
                for (var i = 0; i < mons.length; i++) {
                    if (mons[i] && mons[i].name === modelData.name) return mons[i]
                }
                return null
            }

            visible: !(hyprMon && hyprMon.activeWorkspace && hyprMon.activeWorkspace.hasFullscreen)
            aboveWindows: false

            anchors {
                top: true
                left: true
                right: true
            }
            margins {
                top: 6
                left: 10
                right: 10
            }
            implicitHeight: compact ? 34 : 38
            color: "transparent"

            // --- Left Island: Workspaces + Active Window ---
            GlassSurface {
                id: leftIsland
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                implicitWidth: leftRow.implicitWidth + 20

                RowLayout {
                    id: leftRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        id: spotatuiPill
                        readonly property var specialWs: {
                            var wsList = Hyprland.workspaces ? Hyprland.workspaces.values : []
                            for (var i = 0; i < wsList.length; i++) {
                                var ws = wsList[i]
                                if (ws && (ws.id < 0 || (ws.name && ws.name.indexOf("special:") === 0)))
                                    return ws
                            }
                            return null
                        }
                        readonly property string specialArg: {
                            if (specialWs && specialWs.name)
                                return specialWs.name.replace(/^special:/, "")
                            return "magic"
                        }
                        readonly property bool isOpen: {
                            if (specialWs) return true
                            var winList = Hyprland.toplevels ? Hyprland.toplevels.values : []
                            for (var j = 0; j < winList.length; j++) {
                                var t = winList[j]
                                if (t && ((t.lastIpcObject && t.lastIpcObject.class === "com.spotatui.scratch")
                                    || (t.title && t.title.toLowerCase().indexOf("spotatui") !== -1)))
                                    return true
                            }
                            return false
                        }
                        readonly property bool isVisible: Boolean(
                            (specialWs && specialWs.active)
                            || (barWin.hyprMon
                                && barWin.hyprMon.lastIpcObject
                                && barWin.hyprMon.lastIpcObject.specialWorkspace
                                && barWin.hyprMon.lastIpcObject.specialWorkspace.name === "special:" + specialArg)
                        )

                        implicitWidth: 26
                        implicitHeight: 24
                        radius: Theme.radiusPill
                        color: isVisible ? "transparent" : (spotMouse.containsMouse ? Theme.bgHover : "transparent")

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            visible: spotatuiPill.isVisible
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.auroraStart }
                                GradientStop { position: 1.0; color: Theme.auroraEnd }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf1bc"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: spotatuiPill.isVisible ? "#0e141b" : (spotatuiPill.isOpen ? Theme.mint : Theme.textMuted)
                            opacity: spotatuiPill.isOpen ? 1.0 : 0.45
                        }

                        MouseArea {
                            id: spotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (spotatuiPill.isOpen) {
                                    Hyprland.usingLua
                                        ? Hyprland.dispatch("hl.dsp.workspace.toggle_special('magic')")
                                        : Hyprland.dispatch("togglespecialworkspace magic")
                                } else {
                                    Quickshell.execDetached(["ghostty", "--class=com.spotatui.scratch", "-e", "spotatui"])
                                }
                            }
                        }
                    }

                    Repeater {
                        model: Hyprland.workspaces
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool onThisMonitor: !modelData.monitor || modelData.monitor.name === barWin.modelData.name
                            visible: onThisMonitor && modelData.id > 0
                            implicitWidth: visible ? 26 : 0
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: modelData.active ? "transparent" : (wsMouse.containsMouse ? Theme.bgHover : "transparent")

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                visible: modelData.active
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.auroraStart }
                                    GradientStop { position: 1.0; color: Theme.auroraEnd }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.id
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                font.bold: modelData.active
                                color: modelData.active ? "#0e141b" : (modelData.urgent ? Theme.coral : Theme.textMuted)
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.usingLua
                                    ? Hyprland.dispatch("hl.dsp.focus({ workspace = " + modelData.id + " })")
                                    : modelData.activate()
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 14
                        color: Theme.borderSubtle
                        visible: windowTitleText.text !== ""
                    }

                    Text {
                        id: windowTitleText
                        readonly property var activeWin: {
                            if (Hyprland.activeToplevel) return Hyprland.activeToplevel
                            var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
                            for (var i = 0; i < list.length; i++) {
                                if (list[i] && list[i].activated) return list[i]
                            }
                            return null
                        }
                        text: activeWin && (!activeWin.monitor || activeWin.monitor.name === barWin.modelData.name) ? activeWin.title : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeBar
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                        Layout.maximumWidth: barWin.compact ? 260 : 420
                        visible: text !== ""
                    }
                }
            }

            // --- Center Island: Clock + MPRIS Media Pill ---
            GlassSurface {
                id: centerIsland
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                implicitWidth: centerRow.implicitWidth + 24

                readonly property var player: {
                    var list = Mpris.players ? Mpris.players.values : []
                    for (var i = 0; i < list.length; i++) {
                        if (list[i] && list[i].isPlaying) return list[i]
                    }
                    return list.length > 0 ? list[0] : null
                }

                RowLayout {
                    id: centerRow
                    anchors.centerIn: parent
                    spacing: 8

                    Rectangle {
                        implicitHeight: 24
                        implicitWidth: clockRow.implicitWidth + 10
                        radius: Theme.radiusPill
                        color: clockMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: clockRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: Qt.formatDateTime(sysClock.date, "HH:mm")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Text {
                                text: "·"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: Theme.cyan
                            }
                            Text {
                                text: Qt.formatDateTime(sysClock.date, "ddd dd MMM")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: clockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("calendar")
                            onExited: barScope.hoverExit("calendar")
                            onClicked: barScope.togglePopover("calendar")
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 14
                        color: Theme.borderSubtle
                        visible: centerIsland.player !== null && (centerIsland.player.trackTitle || "") !== ""
                    }

                    Rectangle {
                        visible: centerIsland.player !== null && (centerIsland.player.trackTitle || "") !== ""
                        implicitHeight: 24
                        implicitWidth: mediaRow.implicitWidth + 12
                        radius: Theme.radiusPill
                        color: mediaMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: mediaRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: centerIsland.player && centerIsland.player.isPlaying ? "󰏤" : "󰐊"
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                color: centerIsland.player && centerIsland.player.isPlaying ? Theme.mint : Theme.cyan
                            }
                            Text {
                                readonly property string artist: centerIsland.player ? (centerIsland.player.trackArtist || "") : ""
                                readonly property string title: centerIsland.player ? (centerIsland.player.trackTitle || "") : ""
                                text: artist !== "" ? (artist + " — " + title) : title
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.maximumWidth: barWin.compact ? 190 : 280
                            }
                        }

                        MouseArea {
                            id: mediaMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (!centerIsland.player) return
                                if (mouse.button === Qt.RightButton) centerIsland.player.next()
                                else centerIsland.player.togglePlaying()
                            }
                            onWheel: (wheel) => {
                                if (!centerIsland.player) return
                                if (wheel.angleDelta.y > 0) centerIsland.player.previous()
                                else centerIsland.player.next()
                            }
                        }
                    }
                }
            }

            // --- Right Island: BT, Network, Volume, Power Mode, Sep, Battery, Tray ---
            GlassSurface {
                id: rightIsland
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                implicitWidth: rightRow.implicitWidth + 20

                RowLayout {
                    id: rightRow
                    anchors.centerIn: parent
                    spacing: 4

                    // Billable Live Status
                    Rectangle {
                        id: billableBtn
                        readonly property bool activeShift: billablePop.isClockedIn
                        readonly property string elapsedCompact: {
                            var s = billablePop.liveElapsedSeconds
                            var h = Math.floor(s / 3600)
                            var m = Math.floor((s % 3600) / 60)
                            return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0")
                        }
                        implicitHeight: 26
                        implicitWidth: billableRow.implicitWidth + 12
                        radius: Theme.radiusPill
                        color: billableMouse.containsMouse || barScope.activePopover === "billable" ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: billableRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                visible: billableBtn.activeShift
                                width: 6
                                height: 6
                                radius: 3
                                color: billablePop.accent
                                SequentialAnimation on opacity {
                                    running: billableBtn.activeShift
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 1.0; to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.35; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                visible: !billableBtn.activeShift
                                text: "󰔟"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: barScope.activePopover === "billable" ? Theme.cyan : (billablePop.isOffline ? Theme.coral : Theme.textMuted)
                            }

                            Text {
                                visible: billableBtn.activeShift
                                text: billableBtn.elapsedCompact
                                font.family: Theme.fontFamily
                                font.pixelSize: barWin.compact ? Theme.fontSizeSmall : Theme.fontSizeBar
                                font.bold: true
                                color: billablePop.accent
                            }
                        }

                        MouseArea {
                            id: billableMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                barScope.positionPopover("billable", billableBtn, barWin)
                                barScope.togglePopover("billable")
                            }
                        }
                    }

                    // Transit (takt) Live Departure
                    Rectangle {
                        id: transitBtn
                        readonly property var nextDep: (transitPop.widgetData && transitPop.widgetData.next) ? transitPop.widgetData.next : null
                        readonly property bool isTram: !nextDep || nextDep.mode === "tram"
                        readonly property bool nextLive: Boolean(nextDep && nextDep.isLive)
                        readonly property bool nextCancelled: Boolean(nextDep && nextDep.cancelled)
                        readonly property int nextMins: (nextDep && nextDep.minutes !== undefined && nextDep.minutes !== null) ? nextDep.minutes : -1
                        readonly property int nextDelay: (nextDep && nextDep.delayMin !== undefined && nextDep.delayMin !== null) ? nextDep.delayMin : 0
                        readonly property string nextEtaLabel: {
                            if (!nextDep) return ""
                            if (nextCancelled) return "CANC"
                            return (nextLive ? "" : "~") + transitPop.formatMins(nextMins)
                        }
                        readonly property color etaColor: {
                            if (!nextDep) return Theme.textMuted
                            if (nextCancelled || nextDelay >= 4) return Theme.coral
                            if (nextMins <= 0) return Theme.mint
                            if (nextMins <= 3) return Theme.amber
                            return nextLive ? Theme.textPrimary : Theme.textMuted
                        }
                        implicitHeight: 26
                        implicitWidth: transitRow.implicitWidth + 12
                        radius: Theme.radiusPill
                        color: transitMouse.containsMouse || barScope.activePopover === "transit" ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: transitRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: transitBtn.isTram ? "󰔨" : "󰃧"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: transitBtn.nextDep ? (transitBtn.isTram ? Theme.cyan : Theme.violet) : Theme.textMuted
                            }

                            Text {
                                visible: transitBtn.nextDep !== null && !barWin.compact
                                text: transitBtn.nextDep
                                    ? (transitBtn.nextDep.line + " · " + transitBtn.nextEtaLabel)
                                    : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                font.bold: (transitBtn.nextLive && transitBtn.nextMins <= 3) || transitBtn.nextCancelled
                                color: transitBtn.etaColor
                            }

                            Text {
                                visible: transitBtn.nextDep !== null && barWin.compact
                                text: transitBtn.nextEtaLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                font.bold: (transitBtn.nextLive && transitBtn.nextMins <= 3) || transitBtn.nextCancelled
                                color: transitBtn.etaColor
                            }
                        }

                        MouseArea {
                            id: transitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                barScope.positionPopover("transit", transitBtn, barWin)
                                barScope.togglePopover("transit")
                            }
                        }
                    }

                    // Briefing
                    Rectangle {
                        id: briefBtn
                        implicitHeight: 26
                        implicitWidth: briefText.implicitWidth + 16
                        radius: Theme.radiusPill
                        color: briefMouse.containsMouse || barScope.activePopover === "briefing" ? Theme.bgHover : "transparent"

                        Text {
                            id: briefText
                            anchors.centerIn: parent
                            text: "󰖟"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: barScope.activePopover === "briefing" ? Theme.cyan : Theme.textMuted
                        }

                        Rectangle {
                            visible: briefingPop.unreadCount > 0
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.cyan
                            border.width: 1
                            border.color: Theme.bgGlass
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 3
                            anchors.rightMargin: 3
                        }

                        MouseArea {
                            id: briefMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                barScope.positionPopover("briefing", briefBtn, barWin)
                                barScope.togglePopover("briefing")
                            }
                        }
                    }

                    // Vertical separator
                    Rectangle {
                        width: 1
                        height: 14
                        color: Theme.borderSubtle
                    }

                    // Bluetooth
                    Rectangle {
                        id: btBtn
                        readonly property var adapter: Bluetooth.defaultAdapter
                        readonly property bool btEnabled: adapter ? adapter.enabled : false
                        readonly property var connectedDevs: {
                            var out = []
                            var devs = Bluetooth.devices ? Bluetooth.devices.values : []
                            for (var i = 0; i < devs.length; i++) {
                                if (devs[i].connected) out.push(devs[i])
                            }
                            return out
                        }
                        readonly property bool hasConn: connectedDevs.length > 0
                        implicitHeight: 26
                        implicitWidth: btRow.implicitWidth + 14
                        radius: Theme.radiusPill
                        color: btMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: btRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: !parent.parent.btEnabled ? "󰂲" : (parent.parent.hasConn ? "󰂱" : "󰂯")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: parent.parent.hasConn ? Theme.cyan : Theme.textMuted
                            }
                            Text {
                                visible: !barWin.compact && parent.parent.hasConn
                                text: parent.parent.hasConn ? parent.parent.connectedDevs[0].deviceName : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: Theme.cyan
                            }
                        }
                        MouseArea {
                            id: btMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("bluetooth", btBtn, barWin)
                            onExited: barScope.hoverExit("bluetooth")
                            onClicked: {
                                barScope.positionPopover("bluetooth", btBtn, barWin)
                                barScope.togglePopover("bluetooth")
                            }
                        }
                    }

                    // Network
                    Rectangle {
                        id: netBtn
                        readonly property var netDevs: Networking.devices ? Networking.devices.values : []
                        readonly property bool ethConn: {
                            for (var i = 0; i < netDevs.length; i++) {
                                if (netDevs[i].type === DeviceType.Wired && netDevs[i].connected) return true
                            }
                            return false
                        }
                        readonly property bool wifiConn: {
                            for (var i = 0; i < netDevs.length; i++) {
                                if (netDevs[i].type === DeviceType.Wifi && netDevs[i].connected) return true
                            }
                            return false
                        }
                        readonly property bool online: ethConn || wifiConn
                        implicitHeight: 26
                        implicitWidth: netText.implicitWidth + 14
                        radius: Theme.radiusPill
                        color: netMouse.containsMouse ? Theme.bgHover : "transparent"

                        Text {
                            id: netText
                            anchors.centerIn: parent
                            text: parent.ethConn ? "󰈀" : (parent.wifiConn ? "󰤨" : "󰤭")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: parent.online ? Theme.mint : Theme.coral
                        }
                        MouseArea {
                            id: netMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("wifi", netBtn, barWin)
                            onExited: barScope.hoverExit("wifi")
                            onClicked: {
                                barScope.positionPopover("wifi", netBtn, barWin)
                                barScope.togglePopover("wifi")
                            }
                        }
                    }

                    // Active Mic Indicator (visible only when an app is recording)
                    Rectangle {
                        id: micBtn
                        readonly property var src: Pipewire.defaultAudioSource
                        readonly property bool srcMuted: src && src.audio ? src.audio.muted : false
                        visible: barScope.micActive
                        implicitHeight: 26
                        implicitWidth: visible ? (micRow.implicitWidth + 14) : 0
                        radius: Theme.radiusPill
                        color: micMouse.containsMouse ? Theme.bgHover : (srcMuted ? "#26e5c07b" : "#2ef7768e")
                        border.width: 1
                        border.color: srcMuted ? Theme.amber : Theme.coral

                        RowLayout {
                            id: micRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: micBtn.srcMuted ? "󰍭" : "󰍬"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: micBtn.srcMuted ? Theme.amber : Theme.coral
                                SequentialAnimation on opacity {
                                    running: barScope.micActive && !micBtn.srcMuted
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 1.0; to: 0.45; duration: 750; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.45; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
                                }
                            }
                            Text {
                                visible: !barWin.compact
                                text: micBtn.srcMuted ? "MUTED" : "LIVE"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: micBtn.srcMuted ? Theme.amber : Theme.coral
                            }
                        }
                        MouseArea {
                            id: micMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (micBtn.src && micBtn.src.audio) {
                                    micBtn.src.audio.muted = !micBtn.src.audio.muted
                                }
                            }
                        }
                    }

                    // Volume (PipeWire)
                    Rectangle {
                        id: volBtn
                        readonly property var sink: Pipewire.defaultAudioSink
                        readonly property bool isMuted: sink && sink.audio ? sink.audio.muted : false
                        readonly property real vol: sink && sink.audio ? sink.audio.volume : 0
                        readonly property int pct: Math.round(vol * 100)
                        implicitHeight: 26
                        implicitWidth: volRow.implicitWidth + 14
                        radius: Theme.radiusPill
                        color: volMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: volRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: parent.parent.isMuted ? "󰖁" : (parent.parent.pct < 33 ? "󰕿" : (parent.parent.pct < 66 ? "󰖀" : "󰕾"))
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: parent.parent.isMuted ? Theme.textMuted : Theme.textPrimary
                            }
                            Text {
                                visible: !barWin.compact
                                text: parent.parent.isMuted ? "muted" : (parent.parent.pct + "%")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: parent.parent.isMuted ? Theme.textMuted : Theme.textPrimary
                            }
                        }
                        MouseArea {
                            id: volMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("audio", volBtn, barWin)
                            onExited: barScope.hoverExit("audio")
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.MiddleButton && parent.sink && parent.sink.audio) {
                                    parent.sink.audio.muted = !parent.sink.audio.muted
                                } else {
                                    barScope.positionPopover("audio", volBtn, barWin)
                                    barScope.togglePopover("audio")
                                }
                            }
                            onWheel: (wheel) => {
                                if (parent.sink && parent.sink.audio) {
                                    var step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                                    parent.sink.audio.volume = Math.max(0, Math.min(1.0, parent.sink.audio.volume + step))
                                }
                            }
                        }
                    }

                    // Power Mode
                    Rectangle {
                        id: pwrBtn
                        implicitHeight: 26
                        implicitWidth: pwrText.implicitWidth + 14
                        radius: Theme.radiusPill
                        color: pwrMouse.containsMouse ? Theme.bgHover : "transparent"

                        Text {
                            id: pwrText
                            anchors.centerIn: parent
                            text: barWin.compact ? barScope.powerIcon : barScope.powerText
                            font.family: Theme.fontFamily
                            font.pixelSize: barWin.compact ? Theme.fontSizeIcon : Theme.fontSizeBar
                            color: {
                                if (barScope.powerClass === "server") return Theme.violet
                                if (barScope.powerClass === "high") return Theme.amber
                                if (barScope.powerClass === "low") return Theme.mint
                                return Theme.cyan
                            }
                        }
                        MouseArea {
                            id: pwrMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("power", pwrBtn, barWin)
                            onExited: barScope.hoverExit("power")
                            onClicked: {
                                barScope.positionPopover("power", pwrBtn, barWin)
                                barScope.togglePopover("power")
                            }
                        }
                    }

                    // Vertical separator
                    Rectangle {
                        width: 1
                        height: 14
                        color: Theme.borderSubtle
                    }

                    // Battery
                    Rectangle {
                        id: batBtn
                        readonly property var bat: UPower.displayDevice
                        readonly property int pct: bat ? Math.round(bat.percentage <= 1.0 ? bat.percentage * 100 : bat.percentage) : 100
                        readonly property bool charging: bat ? (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged) : false
                        implicitHeight: 26
                        implicitWidth: batRow.implicitWidth + 12
                        radius: Theme.radiusPill
                        color: batMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: batRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: {
                                    if (parent.parent.charging) return "󰂄"
                                    if (parent.parent.pct <= 15) return "󰁺"
                                    if (parent.parent.pct <= 35) return "󰁼"
                                    if (parent.parent.pct <= 60) return "󰁾"
                                    if (parent.parent.pct <= 85) return "󰂀"
                                    return "󰁹"
                                }
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: {
                                    if (parent.parent.charging) return Theme.mint
                                    if (parent.parent.pct <= 12) return Theme.coral
                                    if (parent.parent.pct <= 25) return Theme.amber
                                    return Theme.textPrimary
                                }
                            }
                            Text {
                                visible: !barWin.compact
                                text: parent.parent.pct + "%"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: Theme.textPrimary
                            }
                        }
                        MouseArea {
                            id: batMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: barScope.hoverEnter("battery", batBtn, barWin)
                            onExited: barScope.hoverExit("battery")
                            onClicked: {
                                barScope.positionPopover("battery", batBtn, barWin)
                                barScope.togglePopover("battery")
                            }
                        }
                    }

                    // Notification Bell
                    Rectangle {
                        implicitHeight: 26
                        implicitWidth: bellRow.implicitWidth + 12
                        radius: Theme.radiusPill
                        color: bellMouse.containsMouse ? Theme.bgHover : "transparent"

                        RowLayout {
                            id: bellRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: barScope.notifDnd ? "󰂛" : "󰂚"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: barScope.notifDnd ? Theme.amber : (barScope.notifCount > 0 ? Theme.cyan : Theme.textMuted)
                            }
                            Text {
                                visible: barScope.notifCount > 0
                                text: barScope.notifCount
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.cyan
                            }
                        }

                        MouseArea {
                            id: bellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barScope.toggleNotifDrawer()
                        }
                    }

                    // System Tray
                    Repeater {
                        model: SystemTray.items
                        delegate: Item {
                            required property var modelData
                            implicitWidth: 20
                            implicitHeight: 20
                            Image {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                sourceSize: Qt.size(16, 16)
                                source: modelData.icon
                                fillMode: Image.PreserveAspectFit
                            }
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                        var pos = mapToItem(null, mouse.x, mouse.y)
                                        modelData.display(barWin, pos.x, pos.y)
                                    } else {
                                        modelData.activate()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
