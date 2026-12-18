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
    readonly property string taktBin: homeDir + "/.local/bin/takt"

    property var widgetData: ({
        ok: false,
        configured: false,
        isFallback: false,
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
    property string selectedPin: ""
    property bool loading: false
    property bool initialized: false
    property string fallbackError: ""
    property bool pendingRefresh: false

    signal dataUpdated(var data)
    signal toggleRequested()

    readonly property bool hasData: Boolean(widgetData && widgetData.ok)
    readonly property var departuresList: (widgetData && widgetData.departures) ? widgetData.departures : []
    readonly property var pinsList: (widgetData && widgetData.pins) ? widgetData.pins : []
    readonly property var alertsList: (widgetData && widgetData.alerts) ? widgetData.alerts : []
    readonly property string activePinAlias: selectedPin !== "" ? selectedPin : ((widgetData && widgetData.activePin) ? widgetData.activePin : "")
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

    function refresh(pinOverride) {
        if (pinOverride !== undefined && pinOverride !== null) {
            selectedPin = pinOverride
        }
        if (fetchProc.running) {
            pendingRefresh = true
            return
        }
        loading = true
        fallbackError = ""
        const args = ["widget", "--limit", "8"]
        if (selectedPin !== "") {
            args.push("--stop")
            args.push(selectedPin)
        }
        fetchProc.command = [root.taktBin].concat(args)
        fetchProc.running = true
    }

    IpcHandler {
        target: "transit"
        function toggle(): void { root.toggleRequested() }
    }

    onOpenChanged: {
        if (open) refresh()
    }

    Timer {
        interval: root.open ? 15000 : 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                root.initialized = true
                const raw = this.text.trim()
                if (raw === "") {
                    if (!root.hasData) root.fallbackError = "Unable to load departures"
                } else {
                    try {
                        const parsed = JSON.parse(raw)
                        root.widgetData = parsed
                        root.fallbackError = ""
                        if (root.selectedPin === "" && parsed && parsed.activePin) {
                            root.selectedPin = parsed.activePin
                        }
                        root.dataUpdated(parsed)
                    } catch (e) {
                        if (!root.hasData) root.fallbackError = "Unable to load departures"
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
                if (!root.hasData && (!root.widgetData || !root.widgetData.error)) {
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
                color: Theme.cyan
            }

            Text {
                text: (root.widgetData && root.widgetData.stopName) ? root.widgetData.stopName : "takt"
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
                        const prefix = (root.widgetData && root.widgetData.isFallback) ? "Preview · " : ""
                        if (!root.hasLiveAny) return prefix + "SCHED"
                        const age = root.widgetData.liveFeedAgeSec
                        return prefix + ((age !== null && age !== undefined) ? ("LIVE · " + age + "s") : "LIVE")
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: root.hasLiveAny
                    color: root.hasLiveAny ? Theme.mint : Theme.textMuted
                }
            }

            Rectangle {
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
        }

        // Pin Switcher (flat segmented strip)
        Rectangle {
            visible: root.pinsList.length > 1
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
                        readonly property bool active: pinTab.modelData.alias === root.activePinAlias
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 4
                        color: pinTab.active ? Theme.bgHover : (pinMouse.containsMouse ? "#1433ccff" : "transparent")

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
                            onClicked: root.refresh(pinTab.modelData.alias)
                        }
                    }
                }
            }
        }

        // Error / needsSync / initial loading state
        ColumnLayout {
            visible: !root.hasData
            Layout.fillWidth: true
            spacing: 8

            readonly property string statusErr: (root.widgetData && root.widgetData.error)
                ? root.widgetData.error
                : root.fallbackError

            Text {
                text: parent.statusErr !== ""
                    ? parent.statusErr
                    : (root.initialized && !root.loading ? "Unable to load departures" : "Loading departures…")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: (parent.statusErr !== "" || (root.initialized && !root.loading)) ? Theme.coral : Theme.textMuted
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
                    color: "#0e141b"
                }

                MouseArea {
                    id: syncMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.dismissed()
                        Quickshell.execDetached(["ghostty", "-e", root.taktBin, "sync"])
                    }
                }
            }
        }

        // Empty departures state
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

        // Scrollable, Clipped Departure Board + Alerts (never overflows 520px cap)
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

                // Departure rows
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
                                color: "#1f2b3b4e"
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 8

                                // Crisp rectangular line marker (tram = cyan, bus = violet)
                                Rectangle {
                                    implicitWidth: 40
                                    implicitHeight: 24
                                    radius: 6
                                    color: depRow.isTram ? "#2033ccff" : "#22bb9af7"
                                    border.width: 1
                                    border.color: depRow.isTram ? "#5533ccff" : "#55bb9af7"

                                    Text {
                                        anchors.centerIn: parent
                                        text: depRow.modelData.line || "?"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: depRow.isTram ? Theme.cyan : Theme.violet
                                    }
                                }

                                // Destination headsign
                                Text {
                                    text: depRow.modelData.direction || "—"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.strikeout: Boolean(depRow.modelData.cancelled)
                                    color: depRow.modelData.cancelled ? Theme.textMuted : Theme.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Bay identifier
                                Text {
                                    visible: Boolean(depRow.modelData.bay)
                                    text: "#" + (depRow.modelData.bay || "")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }

                                // Delay delta (only when non-zero)
                                Text {
                                    visible: depRow.dMin !== 0 && !depRow.modelData.cancelled
                                    text: root.delayLabel(depRow.dMin)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: depRow.dMin >= 4
                                    color: depRow.dMin >= 4 ? Theme.coral : (depRow.dMin > 0 ? Theme.amber : Theme.cyan)
                                }

                                // Countdown (bold = live GPS, ~regular = scheduled)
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

                                // Expected clock time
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

                // Service Alerts (only if active)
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
                            color: "#1ae5c07b"
                            border.width: 1
                            border.color: "#44e5c07b"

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

        // Footer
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
                        const target = root.activePinAlias !== "" ? root.activePinAlias : (root.widgetData.stopName || "")
                        if (target !== "") {
                            Quickshell.execDetached(["ghostty", "-e", root.taktBin, "watch", target])
                        } else {
                            Quickshell.execDetached(["ghostty", "-e", root.taktBin, "watch"])
                        }
                    }
                }
            }
        }
    }
}
