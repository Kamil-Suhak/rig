import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 320
    panelHeight: contentCol.implicitHeight + 28

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string billableBin: homeDir + "/.local/bin/billable"

    property var statusData: ({ configured: false, state: "unconfigured" })
    property bool initialized: false
    property bool busy: false
    property bool confirmClockOut: false
    property string actionError: ""
    property string selectedLocation: "remote"
    property int selectedTargetHours: 8 // 0 = open, 4, 6, 8
    property double tickNowMs: Date.now()

    signal statusUpdated(var data)
    signal toggleRequested()

    readonly property bool isConfigured: Boolean(statusData && statusData.configured)
    readonly property bool isOffline: Boolean(statusData && statusData.offline)
    readonly property bool isClockedIn: isConfigured && !isOffline && statusData.state === "clocked_in"
    readonly property bool hasTarget: isClockedIn && Boolean(statusData && statusData.targetClockOutUtc)

    readonly property int liveElapsedSeconds: {
        if (!isClockedIn || !statusData.activeSince) return 0
        const startMs = Date.parse(statusData.activeSince)
        if (isNaN(startMs)) return statusData.elapsedSeconds || 0
        return Math.max(0, Math.floor((tickNowMs - startMs) / 1000))
    }

    readonly property bool targetDeltaValid: {
        if (!hasTarget) return false
        return !isNaN(Date.parse(statusData.targetClockOutUtc))
    }

    // Signed seconds until target clock-out (negative = overtime)
    readonly property int liveTargetDeltaSeconds: {
        if (!targetDeltaValid) return 0
        const targetMs = Date.parse(statusData.targetClockOutUtc)
        return Math.floor((targetMs - tickNowMs) / 1000)
    }

    readonly property real liveTargetProgress: {
        if (!hasTarget || !statusData.activeSince) return -1
        const startMs = Date.parse(statusData.activeSince)
        const targetMs = Date.parse(statusData.targetClockOutUtc)
        if (isNaN(startMs) || isNaN(targetMs) || targetMs <= startMs) return -1
        return Math.max(0.0, Math.min(1.0, (tickNowMs - startMs) / (targetMs - startMs)))
    }

    readonly property string effectivePaceStatus: {
        if (!isClockedIn) return "idle"
        if (targetDeltaValid && liveTargetDeltaSeconds < 0) return "overtime"
        if (statusData && statusData.paceStatus === "overtime") return "overtime"
        if (targetDeltaValid && liveTargetDeltaSeconds <= 1800) return "near_target"
        return (statusData && statusData.paceStatus) ? statusData.paceStatus : "on_track"
    }

    readonly property color accent: {
        if (!isConfigured) return Theme.textMuted
        if (isOffline) return Theme.coral
        if (!isClockedIn) return Theme.cyan
        if (effectivePaceStatus === "overtime") return Theme.coral
        if (effectivePaceStatus === "near_target") return Theme.amber
        return Theme.mint
    }

    function formatHms(totalSec) {
        const s = Math.max(0, Math.floor(totalSec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const rem = s % 60
        return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0") + ":" + String(rem).padStart(2, "0")
    }

    function formatHm(totalSec) {
        const s = Math.max(0, Math.floor(totalSec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }

    function formatLocalTime(iso) {
        if (!iso) return "—"
        const d = new Date(iso)
        if (isNaN(d.getTime())) return "—"
        return Qt.formatDateTime(d, "HH:mm")
    }

    function refresh(preserveError) {
        if (statusProc.running) return
        if (!preserveError) actionError = ""
        statusProc.command = [root.billableBin, "status", "--json"]
        statusProc.running = true
    }

    function runMutation(args) {
        if (busy || actionProc.running) return
        busy = true
        confirmClockOut = false
        actionError = ""
        actionProc.command = [root.billableBin].concat(args)
        actionProc.running = true
    }

    IpcHandler {
        target: "billable"
        function toggle(): void { root.toggleRequested() }
    }

    onOpenChanged: {
        if (open) {
            tickNowMs = Date.now()
            refresh(false)
        } else {
            confirmClockOut = false
        }
    }

    Timer {
        id: confirmResetTimer
        interval: 4000
        repeat: false
        onTriggered: root.confirmClockOut = false
    }

    // 1s ticker when popover is open (HH:MM:SS); 15s when closed (bar HH:MM)
    Timer {
        interval: root.open ? 1000 : 15000
        running: root.isClockedIn
        repeat: true
        onTriggered: root.tickNowMs = Date.now()
    }

    // Background 60s poll to keep Bar.qml live across devices
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()

    Process {
        id: statusProc
        property bool gotValidPayload: false
        onRunningChanged: {
            if (running) {
                gotValidPayload = false
            } else {
                root.initialized = true
                if (!gotValidPayload && (!root.statusData || !root.statusData.configured || root.statusData.offline)) {
                    root.statusData = { configured: true, offline: true, error: "Billable CLI unavailable" }
                }
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.initialized = true
                const raw = this.text.trim()
                if (raw === "") return
                try {
                    const parsed = JSON.parse(raw)
                    statusProc.gotValidPayload = true
                    root.statusData = parsed
                    root.tickNowMs = Date.now()
                    root.statusUpdated(parsed)
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false
                let hadError = false
                try {
                    const res = JSON.parse(this.text.trim())
                    if (res && res.ok === false) {
                        root.actionError = res.error || res.code || "Action failed"
                        hadError = true
                    } else {
                        root.actionError = ""
                    }
                } catch (e) {
                    root.actionError = "Invalid response from Billable CLI"
                    hadError = true
                }
                root.refresh(hadError)
            }
        }
        onRunningChanged: {
            if (!running && root.busy) {
                root.busy = false
                root.actionError = "Billable CLI exited unexpectedly"
                root.refresh(true)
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

            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: root.accent
                SequentialAnimation on opacity {
                    running: root.isClockedIn && root.open
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.35; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                }
            }

            Text {
                text: "Billable"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: Theme.textPrimary
                Layout.fillWidth: true
            }

            Text {
                visible: root.initialized && (root.isOffline || (root.isClockedIn && Boolean(root.statusData.activeLocation)))
                text: root.isOffline
                    ? "Offline"
                    : (root.statusData.activeLocation === "in-office" ? "In-Office" : "Remote")
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: root.isOffline ? Theme.coral : Theme.textMuted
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
                    color: statusProc.running ? Theme.cyan : Theme.textMuted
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

        // Initial loading state (prevents unconfigured flash on shell boot)
        Text {
            visible: !root.initialized
            text: "Syncing…"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
            Layout.fillWidth: true
        }

        // Unconfigured view
        ColumnLayout {
            visible: root.initialized && !root.isConfigured
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: "Token not configured"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Theme.radiusPill
                color: setupBtnMouse.containsMouse ? Qt.lighter(Theme.cyan, 1.12) : Theme.cyan

                Text {
                    anchors.centerIn: parent
                    text: "Configure Token"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: true
                    color: "#0e141b"
                }

                MouseArea {
                    id: setupBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.dismissed()
                        Quickshell.execDetached(["ghostty", "-e", root.billableBin, "config", "set-token"])
                    }
                }
            }
        }

        // Offline / error view
        ColumnLayout {
            visible: root.initialized && root.isConfigured && root.isOffline
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: (root.statusData && root.statusData.error) ? root.statusData.error : "Unable to reach Billable API"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.coral
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Theme.radiusPill
                color: retryMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "Retry"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: true
                    color: Theme.textPrimary
                }

                MouseArea {
                    id: retryMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refresh()
                }
            }
        }

        // Online live status view
        ColumnLayout {
            visible: root.initialized && root.isConfigured && !root.isOffline
            Layout.fillWidth: true
            spacing: 12

            // Primary focal block: Active Shift Hero + Target Progress
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: root.isClockedIn ? root.formatHms(root.liveElapsedSeconds) : "Off the clock"
                        font.family: Theme.fontFamily
                        font.pixelSize: root.isClockedIn ? 26 : 18
                        font.bold: true
                        color: root.isClockedIn ? Theme.textPrimary : Theme.textMuted
                    }

                    Text {
                        visible: root.isClockedIn && root.targetDeltaValid
                        text: root.liveTargetDeltaSeconds >= 0
                            ? ("Target " + root.formatLocalTime(root.statusData.targetClockOutUtc) + " · " + root.formatHm(root.liveTargetDeltaSeconds) + " left")
                            : ("Target " + root.formatLocalTime(root.statusData.targetClockOutUtc) + " · +" + root.formatHm(-root.liveTargetDeltaSeconds) + " over")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: root.effectivePaceStatus === "overtime" ? Theme.coral : (root.effectivePaceStatus === "near_target" ? Theme.amber : Theme.textMuted)
                    }

                    Text {
                        visible: root.isClockedIn && !root.targetDeltaValid
                        text: "Started " + root.formatLocalTime(root.statusData.activeSince) + " · open shift"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                    }
                }

                // Shift Target Progress (primary 6px bar, only when target is set)
                ColumnLayout {
                    visible: root.isClockedIn && root.liveTargetProgress >= 0
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Shift target"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                            Layout.fillWidth: true
                        }
                        Text {
                            text: Math.round(root.liveTargetProgress * 100) + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: root.accent
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Theme.bgPill
                        clip: true

                        Rectangle {
                            visible: root.liveTargetProgress > 0.005
                            height: parent.height
                            width: Math.min(parent.width, parent.width * Math.max(0, root.liveTargetProgress))
                            radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.cyan }
                                GradientStop { position: 1.0; color: root.accent }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.borderSubtle
            }

            // Secondary summary block: Today → Monthly Contract Pace
            ColumnLayout {
                id: summaryCol
                Layout.fillWidth: true
                spacing: 8

                readonly property real monthHours: ((root.statusData.monthSeconds || 0) / 3600.0)
                readonly property real goalHours: (root.statusData.monthlyGoalHours || 80)
                readonly property real monthPct: Math.max(0.0, Math.min(1.0, (root.statusData.monthProgress !== undefined && root.statusData.monthProgress !== null) ? root.statusData.monthProgress : (monthHours / Math.max(1, goalHours))))

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Today"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.formatHm(root.statusData.todaySeconds || 0)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Month"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                            Layout.fillWidth: true
                        }
                        Text {
                            text: summaryCol.monthHours.toFixed(1) + " / " + summaryCol.goalHours + "h · " + Math.round(summaryCol.monthPct * 100) + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Theme.bgPill
                        clip: true

                        Rectangle {
                            visible: summaryCol.monthPct > 0.005
                            height: parent.height
                            width: Math.min(parent.width, parent.width * summaryCol.monthPct)
                            radius: 2
                            color: Theme.cyan
                        }
                    }
                }
            }

            // Mutation error line
            Text {
                visible: root.actionError !== ""
                text: root.actionError
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.coral
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.borderSubtle
            }

            // Clock-Out Controls (when clocked in)
            ColumnLayout {
                visible: root.isClockedIn
                Layout.fillWidth: true
                spacing: 12

                // Target Adjustment Strip (only when an active target exists)
                RowLayout {
                    visible: root.hasTarget
                    Layout.fillWidth: true
                    spacing: 8
                    opacity: root.busy ? 0.5 : 1.0

                    Text {
                        text: "Target"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }

                    Rectangle {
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
                                model: [
                                    { label: "−30m", arg: "-30" },
                                    { label: "+30m", arg: "+30" },
                                    { label: "+1h",  arg: "+60" },
                                    { label: "Off",  arg: "clear" }
                                ]
                                delegate: Rectangle {
                                    id: extSeg
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 4
                                    color: extMouse.containsMouse ? Theme.bgHover : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: extSeg.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: extMouse.containsMouse ? Theme.cyan : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: extMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !root.busy
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.runMutation(["extend", extSeg.modelData.arg, "--json"])
                                    }
                                }
                            }
                        }
                    }
                }

                // Single Primary CTA (2-click inline confirmation prevents accidental clock-out)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Theme.radiusPill
                    color: root.busy
                        ? Theme.bgElevated
                        : (root.confirmClockOut
                            ? (outBtnMouse.containsMouse ? Qt.lighter(Theme.amber, 1.1) : Theme.amber)
                            : (outBtnMouse.containsMouse ? Qt.lighter(Theme.coral, 1.12) : Theme.coral))

                    Text {
                        anchors.centerIn: parent
                        text: root.busy
                            ? "Clocking out…"
                            : (root.confirmClockOut ? "Click again to Clock Out" : "Clock Out")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: true
                        color: root.busy ? Theme.textMuted : "#0e141b"
                    }

                    MouseArea {
                        id: outBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.confirmClockOut) {
                                root.confirmClockOut = true
                                confirmResetTimer.restart()
                            } else {
                                confirmResetTimer.stop()
                                root.confirmClockOut = false
                                root.runMutation(["out", "--source", "desktop_widget", "--json"])
                            }
                        }
                    }
                }
            }

            // Clock-In Controls (when clocked out)
            ColumnLayout {
                visible: !root.isClockedIn
                Layout.fillWidth: true
                spacing: 8

                // Segmented Location Selector
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderSubtle
                    opacity: root.busy ? 0.5 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 2

                        Repeater {
                            model: [
                                { id: "remote",    label: "Remote" },
                                { id: "in-office", label: "In-Office" }
                            ]
                            delegate: Rectangle {
                                id: locSeg
                                required property var modelData
                                readonly property bool active: root.selectedLocation === locSeg.modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 4
                                color: locSeg.active ? Theme.bgHover : (locMouse.containsMouse ? "#1433ccff" : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: locSeg.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: locSeg.active
                                    color: locSeg.active ? Theme.cyan : Theme.textMuted
                                }

                                MouseArea {
                                    id: locMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.busy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedLocation = locSeg.modelData.id
                                }
                            }
                        }
                    }
                }

                // Unified Flat Segmented Target Selector
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    opacity: root.busy ? 0.5 : 1.0

                    Text {
                        text: "Target"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }

                    Rectangle {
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
                                model: [
                                    { hours: 0, label: "Open" },
                                    { hours: 4, label: "4h" },
                                    { hours: 6, label: "6h" },
                                    { hours: 8, label: "8h" }
                                ]
                                delegate: Rectangle {
                                    id: targetSeg
                                    required property var modelData
                                    readonly property bool active: root.selectedTargetHours === targetSeg.modelData.hours
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 4
                                    color: targetSeg.active ? Theme.bgHover : (targetMouse.containsMouse ? "#1433ccff" : "transparent")

                                    Text {
                                        anchors.centerIn: parent
                                        text: targetSeg.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: targetSeg.active
                                        color: targetSeg.active ? Theme.cyan : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: targetMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !root.busy
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedTargetHours = targetSeg.modelData.hours
                                    }
                                }
                            }
                        }
                    }
                }

                // Single Primary CTA
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Theme.radiusPill
                    color: root.busy ? Theme.bgElevated : (inBtnMouse.containsMouse ? Qt.lighter(Theme.mint, 1.12) : Theme.mint)

                    Text {
                        anchors.centerIn: parent
                        text: root.busy ? "Clocking in…" : "Clock In"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: true
                        color: root.busy ? Theme.textMuted : "#0e141b"
                    }

                    MouseArea {
                        id: inBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const args = ["in", root.selectedLocation === "in-office" ? "--office" : "--remote", "--source", "desktop_widget", "--json"]
                            if (root.selectedTargetHours > 0) {
                                args.push("--target")
                                args.push(String(root.selectedTargetHours * 60))
                            }
                            root.runMutation(args)
                        }
                    }
                }
            }
        }
    }
}
