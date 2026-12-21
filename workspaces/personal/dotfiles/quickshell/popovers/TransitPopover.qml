import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 376
    panelHeight: Math.min(520, contentCol.implicitHeight + 28)

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string detourBin: homeDir + "/.local/bin/detour"
    readonly property string editorBin: {
        const e = Quickshell.env("EDITOR")
        return (e && e.trim() !== "") ? e.trim() : "helix"
    }

    property var widgetData: ({
        ok: true,
        idle: true,
        configured: false,
        configPath: homeDir + "/.config/detour/config.toml",
        activePin: "",
        stopName: "",
        pins: [],
        next: null,
        departures: [],
        alerts: [],
        updatedAt: "",
        liveFeedAgeSec: null,
        error: null
    })
    property string activePin: ""
    property bool loading: false
    property bool initialized: false
    property string fallbackError: ""
    property bool pendingRefresh: false

    signal dataUpdated(var data)
    signal toggleRequested()

    readonly property bool tracking: activePin !== ""
    readonly property bool hasData: Boolean(tracking && widgetData && widgetData.ok && !widgetData.idle)
    readonly property string configPath: (widgetData && widgetData.configPath) ? widgetData.configPath : (homeDir + "/.config/detour/config.toml")
    readonly property var departuresList: (widgetData && widgetData.departures) ? widgetData.departures : []
    readonly property var pinsList: (widgetData && widgetData.pins) ? widgetData.pins : []
    readonly property var alertsList: (widgetData && widgetData.alerts) ? widgetData.alerts : []
    readonly property bool hasLiveAny: {
        for (let i = 0; i < departuresList.length; i++) {
            if (departuresList[i] && departuresList[i].isLive) return true
        }
        return false
    }

    function formatMins(m) {
        if (m === null || m === undefined) return "—"
        if (m <= 0) return "NOW"
        if (m < 60) return m + "m"
        const h = Math.floor(m / 60)
        const rem = m % 60
        return h + "h" + (rem > 0 ? (" " + rem + "m") : "")
    }

    function delayLabel(d) {
        if (d === null || d === undefined || d === 0) return ""
        return (d > 0 ? "+" : "") + d + "m"
    }

    function presetSubtitle(pin) {
        if (!pin) return ""
        const parts = [pin.stopName || ""]
        if (pin.lines && pin.lines.length > 0) parts.push(pin.lines.join(", "))
        if (pin.dir && pin.dir !== "") parts.push("→ " + pin.dir)
        return parts.filter(p => p !== "").join(" · ")
    }

    function openConfig() {
        root.dismissed()
        Quickshell.execDetached(["ghostty", "-e", root.editorBin, root.configPath])
    }

    function selectPin(alias) {
        if (!alias || alias === "") return
        activePin = alias
        fallbackError = ""
        refresh()
    }

    function stopTracking() {
        activePin = ""
        fallbackError = ""
        pendingRefresh = false
        widgetData = ({
            ok: true,
            idle: true,
            configured: pinsList.length > 0,
            configPath: root.configPath,
            activePin: "",
            stopName: "",
            pins: root.pinsList,
            next: null,
            departures: [],
            alerts: [],
            updatedAt: "",
            liveFeedAgeSec: null,
            error: null
        })
        dataUpdated(widgetData)
        if (open) loadPresets()
    }

    function loadPresets() {
        if (fetchProc.running) {
            pendingRefresh = true
            return
        }
        loading = true
        fallbackError = ""
        fetchProc.command = [root.detourBin, "widget", "--presets"]
        fetchProc.running = true
    }

    function refresh() {
        if (!tracking) {
            loadPresets()
            return
        }
        if (fetchProc.running) {
            pendingRefresh = true
            return
        }
        loading = true
        fallbackError = ""
        fetchProc.command = [root.detourBin, "widget", "--limit", "8", "--stop", root.activePin]
        fetchProc.running = true
    }

    IpcHandler {
        target: "transit"
        function toggle(): void { root.toggleRequested() }
    }

    onOpenChanged: {
        if (open) refresh()
    }

    // Only polls when the user has explicitly selected a route to track
    Timer {
        interval: root.open ? 15000 : 30000
        running: root.tracking
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                root.initialized = true
                const raw = this.text.trim()
                if (raw === "") {
                    if (root.tracking && !root.hasData) root.fallbackError = "Unable to load departures"
                } else {
                    try {
                        const parsed = JSON.parse(raw)
                        // Ignore stale live response if user stopped tracking while fetch was in flight
                        if (!root.tracking && parsed && !parsed.idle) {
                            parsed.idle = true
                            parsed.activePin = ""
                            parsed.stopName = ""
                            parsed.next = null
                            parsed.departures = []
                            parsed.alerts = []
                        }
                        root.widgetData = parsed
                        root.fallbackError = ""
                        root.dataUpdated(parsed)
                    } catch (e) {
                        if (root.tracking && !root.hasData) root.fallbackError = "Unable to load departures"
                    }
                }
                if (root.pendingRefresh) {
                    root.pendingRefresh = false
                    root.refresh()
                }
            }
        }
        onRunningChanged: {
            if (!running && root.loading) {
                root.loading = false
                root.initialized = true
                if (root.tracking && !root.hasData && (!root.widgetData || !root.widgetData.error)) {
                    root.fallbackError = "Unable to load departures"
                }
            }
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰔨"
                font.family: Theme.fontFamily
                font.pixelSize: 18
                color: root.tracking ? Theme.cyan : Theme.textMuted
            }

            Text {
                text: (root.tracking && root.widgetData && root.widgetData.stopName)
                    ? root.widgetData.stopName
                    : (root.tracking ? root.activePin : "Transit")
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            RowLayout {
                visible: root.hasData
                spacing: 6

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    color: root.hasLiveAny ? Theme.mint : Theme.textMuted
                    SequentialAnimation on opacity {
                        running: root.hasLiveAny && root.open
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.35; duration: 950; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.35; to: 1.0; duration: 950; easing.type: Easing.InOutSine }
                    }
                }

                Text {
                    text: {
                        if (!root.hasLiveAny) return "SCHED"
                        const age = root.widgetData.liveFeedAgeSec
                        return (age !== null && age !== undefined) ? ("LIVE · " + age + "s") : "LIVE"
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: root.hasLiveAny
                    color: root.hasLiveAny ? Theme.mint : Theme.textMuted
                }
            }

            // Edit config button (visible when idle)
            Rectangle {
                visible: !root.tracking
                implicitWidth: editHdrLbl.implicitWidth + 14
                implicitHeight: 24
                radius: 6
                color: editHdrMouse.containsMouse ? Theme.bgHover : "transparent"

                Text {
                    id: editHdrLbl
                    anchors.centerIn: parent
                    text: "󰏫 Config"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: editHdrMouse.containsMouse ? Theme.cyan : Theme.textMuted
                }

                MouseArea {
                    id: editHdrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openConfig()
                }
            }

            // Refresh button (visible when tracking)
            Rectangle {
                visible: root.tracking
                implicitWidth: 24
                implicitHeight: 24
                radius: 6
                color: refreshMouse.containsMouse ? Theme.bgHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: root.loading ? Theme.cyan : Theme.textMuted
                }

                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refresh()
                }
            }

            // Stop tracking button (visible when tracking)
            Rectangle {
                visible: root.tracking
                implicitWidth: 24
                implicitHeight: 24
                radius: 6
                color: stopMouse.containsMouse ? Theme.coralTintBg : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: stopMouse.containsMouse ? Theme.coral : Theme.textMuted
                }

                MouseArea {
                    id: stopMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.stopTracking()
                }
            }
        }

        // IDLE STATE: Choose a configured route preset (zero API polling)
        ColumnLayout {
            visible: !root.tracking
            Layout.fillWidth: true
            spacing: 8

            // Configured presets list
            Flickable {
                visible: root.pinsList.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(300, presetListCol.implicitHeight)
                contentWidth: width
                contentHeight: presetListCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: presetListCol
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: root.pinsList
                        delegate: Rectangle {
                            id: presetRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 46
                            radius: 6
                            color: presetMouse.containsMouse ? Theme.bgHover : "transparent"

                            Rectangle {
                                visible: presetRow.index > 0
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: Theme.divider
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 10

                                Text {
                                    text: presetRow.modelData.mode === "bus" ? "󰃧" : "󰔨"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 15
                                    color: presetRow.modelData.mode === "bus" ? Theme.violet : Theme.cyan
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: presetRow.modelData.alias || ""
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: root.presetSubtitle(presetRow.modelData)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textMuted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Text {
                                    text: "󰅂"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: presetMouse.containsMouse ? Theme.cyan : Theme.textMuted
                                }
                            }

                            MouseArea {
                                id: presetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectPin(presetRow.modelData.alias)
                            }
                        }
                    }
                }
            }

            // Empty config state
            ColumnLayout {
                visible: root.pinsList.length === 0 && (!root.loading || root.initialized)
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "No route presets configured"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }

                Text {
                    text: "Add [[pins]] entries in ~/.config/detour/config.toml to pick routes here."
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    implicitHeight: 34
                    radius: Theme.radiusPill
                    color: editEmptyMouse.containsMouse ? Qt.lighter(Theme.cyan, 1.12) : Theme.cyan

                    Text {
                        anchors.centerIn: parent
                        text: "Edit Presets Config"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: true
                        color: Theme.bgDeep
                    }

                    MouseArea {
                        id: editEmptyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openConfig()
                    }
                }
            }
        }

        // ACTIVE STATE: Pin Switcher (flat segmented strip)
        Rectangle {
            visible: root.tracking && root.pinsList.length > 1
            Layout.fillWidth: true
            implicitHeight: 28
            radius: 6
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderSubtle

            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 2

                Repeater {
                    model: root.pinsList
                    delegate: Rectangle {
                        id: pinTab
                        required property var modelData
                        readonly property bool active: pinTab.modelData.alias === root.activePin
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 4
                        color: pinTab.active ? Theme.bgHover : (pinMouse.containsMouse ? Theme.bgHoverSubtle : "transparent")

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: pinTab.modelData.alias
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: pinTab.active
                            color: pinTab.active ? Theme.cyan : Theme.textMuted
                        }

                        MouseArea {
                            id: pinMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectPin(pinTab.modelData.alias)
                        }
                    }
                }
            }
        }

        // ACTIVE STATE: Error / needsSync / initial loading
        ColumnLayout {
            visible: root.tracking && !root.hasData
            Layout.fillWidth: true
            spacing: 8

            readonly property string statusErr: (root.widgetData && root.widgetData.error)
                ? root.widgetData.error
                : root.fallbackError

            Text {
                text: parent.statusErr !== ""
                    ? parent.statusErr
                    : (root.loading ? "Loading departures…" : "Unable to load departures")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: (parent.statusErr !== "" || !root.loading) ? Theme.coral : Theme.textMuted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Rectangle {
                visible: Boolean(root.widgetData && root.widgetData.needsSync)
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Theme.radiusPill
                color: syncMouse.containsMouse ? Qt.lighter(Theme.cyan, 1.12) : Theme.cyan

                Text {
                    anchors.centerIn: parent
                    text: "Sync Schedules"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: true
                    color: Theme.bgDeep
                }

                MouseArea {
                    id: syncMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.dismissed()
                        Quickshell.execDetached(["ghostty", "-e", root.detourBin, "sync"])
                    }
                }
            }
        }

        // ACTIVE STATE: Empty departures
        Text {
            visible: root.hasData && root.departuresList.length === 0
            text: "No upcoming departures"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
        }

        // ACTIVE STATE: Scrollable Departure Board + Alerts
        Flickable {
            visible: root.hasData && (root.departuresList.length > 0 || root.alertsList.length > 0)
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(344, boardContent.implicitHeight)
            contentWidth: width
            contentHeight: boardContent.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            opacity: root.loading ? 0.5 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                id: boardContent
                width: parent.width
                spacing: 8

                ColumnLayout {
                    visible: root.departuresList.length > 0
                    Layout.fillWidth: true
                    spacing: 0

                    Repeater {
                        model: root.departuresList
                        delegate: Item {
                            id: depRow
                            required property var modelData
                            required property int index
                            readonly property bool isTram: depRow.modelData.mode === "tram"
                            readonly property bool isLive: Boolean(depRow.modelData.isLive)
                            readonly property int mins: (depRow.modelData.minutes !== undefined && depRow.modelData.minutes !== null) ? depRow.modelData.minutes : 0
                            readonly property int dMin: (depRow.modelData.delayMin !== undefined && depRow.modelData.delayMin !== null) ? depRow.modelData.delayMin : 0
                            readonly property color timeColor: {
                                if (depRow.modelData.cancelled) return Theme.coral
                                if (mins <= 0) return Theme.mint
                                if (mins <= 3) return Theme.amber
                                return depRow.isLive ? Theme.textPrimary : Theme.textMuted
                            }

                            Layout.fillWidth: true
                            implicitHeight: 34

                            Rectangle {
                                visible: depRow.index > 0
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: Theme.divider
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 8

                                Rectangle {
                                    implicitWidth: 40
                                    implicitHeight: 24
                                    radius: 6
                                    color: depRow.isTram ? Theme.cyanTintBg : Theme.violetTintBg
                                    border.width: 1
                                    border.color: depRow.isTram ? Theme.cyanTintBorder : Theme.violetTintBorder

                                    Text {
                                        anchors.centerIn: parent
                                        text: depRow.modelData.line || "?"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: depRow.isTram ? Theme.cyan : Theme.violet
                                    }
                                }

                                Text {
                                    text: depRow.modelData.direction || "—"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.strikeout: Boolean(depRow.modelData.cancelled)
                                    color: depRow.modelData.cancelled ? Theme.textMuted : Theme.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: Boolean(depRow.modelData.bay)
                                    text: "#" + (depRow.modelData.bay || "")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                Text {
                                    visible: depRow.dMin !== 0 && !depRow.modelData.cancelled
                                    text: root.delayLabel(depRow.dMin)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: depRow.dMin >= 4
                                    color: depRow.dMin >= 4 ? Theme.coral : (depRow.dMin > 0 ? Theme.amber : Theme.cyan)
                                }

                                Text {
                                    text: depRow.modelData.cancelled
                                        ? "CANC"
                                        : ((depRow.isLive ? "" : "~") + root.formatMins(depRow.mins))
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: depRow.isLive || depRow.modelData.cancelled
                                    color: depRow.timeColor
                                    horizontalAlignment: Text.AlignRight
                                    Layout.preferredWidth: 46
                                }

                                Text {
                                    text: depRow.modelData.expectedTime || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                    horizontalAlignment: Text.AlignRight
                                    Layout.preferredWidth: 38
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.alertsList.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.alertsList.slice(0, 2)
                        delegate: Rectangle {
                            id: alertCard
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: alertText.implicitHeight + 16
                            radius: 6
                            color: Theme.amberTintBg
                            border.width: 1
                            border.color: Theme.amberTintBorder

                            Text {
                                id: alertText
                                anchors.fill: parent
                                anchors.margins: 8
                                text: "󰀦 " + (alertCard.modelData.header || "Service alert")
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.amber
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // ACTIVE STATE: Footer
        Rectangle {
            visible: root.hasData
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        RowLayout {
            visible: root.hasData
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: (root.widgetData && root.widgetData.updatedAt)
                    ? ("Updated " + root.widgetData.updatedAt.slice(0, 5))
                    : ""
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Rectangle {
                implicitWidth: cfgLbl.implicitWidth + 16
                implicitHeight: 28
                radius: 6
                color: cfgMouse.containsMouse ? Theme.bgHover : "transparent"
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    id: cfgLbl
                    anchors.centerIn: parent
                    text: "Config"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: cfgMouse.containsMouse ? Theme.cyan : Theme.textMuted
                }

                MouseArea {
                    id: cfgMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openConfig()
                }
            }

            Rectangle {
                implicitWidth: watchLbl.implicitWidth + 16
                implicitHeight: 28
                radius: 6
                color: watchMouse.containsMouse ? Theme.bgHover : "transparent"
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    id: watchLbl
                    anchors.centerIn: parent
                    text: "Watch"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: watchMouse.containsMouse ? Theme.cyan : Theme.textPrimary
                }

                MouseArea {
                    id: watchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.dismissed()
                        Quickshell.execDetached(["ghostty", "-e", root.detourBin, "watch", root.activePin])
                    }
                }
            }
        }
    }
}
