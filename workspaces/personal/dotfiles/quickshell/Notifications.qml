import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "components"

Scope {
    id: notifScope

    property bool dnd: false
    property bool drawerOpen: false
    readonly property int unreadCount: historyModel.count

    ListModel { id: toastModel }
    ListModel { id: historyModel }

    property var activeNotifs: ({})

    IpcHandler {
        target: "notifications"
        function toggleDrawer(): void { notifScope.drawerOpen = !notifScope.drawerOpen }
        function toggleDnd(): void { notifScope.dnd = !notifScope.dnd }
        function clearAll(): void {
            toastModel.clear()
            historyModel.clear()
            activeNotifs = ({})
        }
    }

    function isFocusedAgyWindow() {
        var w = Hyprland.activeToplevel
        if (!w) return false
        var cls = String((w.lastIpcObject && w.lastIpcObject.class) || (w.wayland && w.wayland.appId) || "").toLowerCase()
        var title = String(w.title || "").toLowerCase()
        return cls.indexOf("ghostty") !== -1 && (title.indexOf("agy") !== -1 || title.indexOf("antigravity") !== -1)
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true

        onNotification: (n) => {
            var isCrit = (n.urgency === NotificationUrgency.Critical)
            var appLower = String(n.appName || "").toLowerCase()
            var summaryLower = String(n.summary || "").toLowerCase()
            var bodyLower = String(n.body || "").toLowerCase()
            var isGhostty = appLower.indexOf("ghostty") !== -1 || summaryLower === "ghostty"
            var isAgy = summaryLower.indexOf("antigravity") !== -1 || summaryLower.indexOf("agy") !== -1
                || bodyLower.indexOf("antigravity") !== -1 || bodyLower.indexOf("agy") !== -1
            if (!isCrit && isGhostty && isAgy && notifScope.isFocusedAgyWindow()) {
                try { n.dismiss() } catch (e) {}
                return
            }

            n.tracked = true
            var nid = n.id
            activeNotifs[nid] = n

            var entry = {
                nid: nid,
                appName: n.appName || "Notification",
                summary: n.summary || "",
                body: n.body || "",
                critical: isCrit,
                timeStr: Qt.formatDateTime(new Date(), "HH:mm")
            }

            historyModel.insert(0, entry)
            while (historyModel.count > 30) {
                var evicted = historyModel.get(historyModel.count - 1)
                if (evicted) delete activeNotifs[evicted.nid]
                historyModel.remove(historyModel.count - 1)
            }

            if (!notifScope.dnd || isCrit) {
                toastModel.insert(0, entry)
                while (toastModel.count > 3) toastModel.remove(toastModel.count - 1)
            }
        }
    }

    function removeToastById(nid) {
        for (var i = 0; i < toastModel.count; i++) {
            if (toastModel.get(i).nid === nid) {
                toastModel.remove(i)
                break
            }
        }
    }

    function dismissNotif(nid) {
        removeToastById(nid)
        var n = activeNotifs[nid]
        if (n) {
            try { n.dismiss() } catch (e) {}
            delete activeNotifs[nid]
        }
    }

    // Active toast stack
    PanelWindow {
        id: toastWin
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]
        visible: toastModel.count > 0 && !notifScope.drawerOpen
        anchors {
            top: true
            right: true
        }
        margins {
            top: 50
            right: 10
        }
        implicitWidth: 360
        implicitHeight: Math.max(10, toastCol.implicitHeight)
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        color: "transparent"

        ColumnLayout {
            id: toastCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 8

            Repeater {
                model: toastModel
                delegate: GlassSurface {
                    required property int index
                    required property int nid
                    required property string appName
                    required property string summary
                    required property string body
                    required property bool critical
                    required property string timeStr

                    Layout.fillWidth: true
                    implicitHeight: cardCol.implicitHeight + 24
                    auroraBorder: critical
                    radius: Theme.radiusIsland

                    opacity: 0.0
                    scale: 0.96
                    Component.onCompleted: {
                        opacity = 1.0
                        scale = 1.0
                    }
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Timer {
                        interval: critical ? 12000 : 5000
                        running: true
                        repeat: false
                        onTriggered: notifScope.removeToastById(nid)
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: appName
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: critical ? Theme.coral : Theme.cyan
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: timeStr
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                            Text {
                                text: "✕"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.textMuted
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifScope.dismissNotif(nid)
                                }
                            }
                        }

                        Text {
                            visible: summary !== ""
                            text: summary
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeBar
                            font.bold: true
                            color: Theme.textPrimary
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: body !== ""
                            text: body
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                            wrapMode: Text.WordWrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }

    // Notification Center History Drawer
    PopoverWindow {
        id: drawer
        open: notifScope.drawerOpen
        panelWidth: 370
        panelHeight: 460
        onDismissed: notifScope.drawerOpen = false

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰂚  Notifications"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.cyan
                    Layout.fillWidth: true
                }
                Rectangle {
                    implicitWidth: 56
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: notifScope.dnd ? Theme.bgHover : Theme.bgElevated
                    border.width: 1
                    border.color: notifScope.dnd ? Theme.amber : Theme.borderSubtle
                    Text {
                        anchors.centerIn: parent
                        text: notifScope.dnd ? "DND" : "Active"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: notifScope.dnd ? Theme.amber : Theme.textMuted
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notifScope.dnd = !notifScope.dnd
                    }
                }
                Rectangle {
                    implicitWidth: 56
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: Theme.bgElevated
                    Text {
                        anchors.centerIn: parent
                        text: "Clear"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.coral
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            toastModel.clear()
                            historyModel.clear()
                            notifScope.activeNotifs = ({})
                        }
                    }
                }
            }

            Text {
                visible: historyModel.count === 0
                text: "No notifications"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 40
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: historyModel
                delegate: Rectangle {
                    required property int index
                    required property int nid
                    required property string appName
                    required property string summary
                    required property string body
                    required property bool critical
                    required property string timeStr

                    width: ListView.view.width
                    implicitHeight: hCol.implicitHeight + 16
                    radius: Theme.radiusPill
                    color: Theme.bgElevated
                    border.width: critical ? 1 : 0
                    border.color: Theme.coral

                    ColumnLayout {
                        id: hCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: appName
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: critical ? Theme.coral : Theme.cyan
                                Layout.fillWidth: true
                            }
                            Text {
                                text: timeStr
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                        Text {
                            visible: summary !== ""
                            text: summary
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                            color: Theme.textPrimary
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: body !== ""
                            text: body
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
