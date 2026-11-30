import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: root.confirmServer ? 224 : 78
    panelHeight: contentCol.implicitHeight + 28
    property string currentClass: "auto"
    property bool confirmServer: false
    signal modeSelected(string mode)
    signal modeChanged()

    Behavior on panelWidth {
        NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint }
    }

    readonly property var modes: [
        { id: "auto",   icon: "󰑐", accent: Theme.cyan },
        { id: "low",    icon: "󰌪", accent: Theme.mint },
        { id: "high",   icon: "󰗑", accent: Theme.amber },
        { id: "server", icon: "󰒍", accent: Theme.violet }
    ]

    readonly property int activeIndex: {
        for (var i = 0; i < modes.length; i++) {
            if (modes[i].id === root.currentClass) return i
        }
        return 0
    }

    function applyMode(mode) {
        confirmServer = false
        modeSelected(mode)
        setProc.command = ["/bin/sh", "-c", "~/.config/hypr/scripts/power-mode.sh set " + mode]
        setProc.running = true
    }

    onOpenChanged: {
        if (!open) confirmServer = false
    }

    Process {
        id: setProc
        onRunningChanged: {
            if (!running) {
                root.modeChanged()
            }
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        // Vertical pill icon-only switcher
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 50
            height: 5 * 2 + root.modes.length * 40 + (root.modes.length - 1) * 6
            radius: 25
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderSubtle

            // Sliding active circle indicator
            Rectangle {
                id: activePill
                x: 5
                y: 5 + root.activeIndex * 46
                width: 40
                height: 40
                radius: 20
                color: root.modes[root.activeIndex].accent

                Behavior on y {
                    NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                }
                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 6

                Repeater {
                    model: root.modes
                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: index === root.activeIndex
                        width: 40
                        height: 40

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: isCurrent ? "#0e141b" : (pmMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                            scale: pmMouse.containsMouse && !isCurrent ? 1.15 : 1.0

                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                        }

                        MouseArea {
                            id: pmMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "server") {
                                    root.confirmServer = !root.confirmServer
                                } else {
                                    root.applyMode(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Inline Server confirmation (expands cleanly only when Server icon is clicked)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Theme.radiusPill
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.violet
            visible: root.confirmServer

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 8
                Text {
                    text: "DPMS off?"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 24
                    radius: 6
                    color: Theme.violet
                    Text {
                        anchors.centerIn: parent
                        text: "Yes"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: "#0e141b"
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.applyMode("server")
                            Qt.createQmlObject('import Quickshell.Io; Process { command: ["/bin/sh", "-c", "sleep 0.7 && hyprctl dispatch dpms off >/dev/null 2>&1 || true"]; running: true }', root, "dpmsOff")
                        }
                    }
                }
            }
        }
    }
}
