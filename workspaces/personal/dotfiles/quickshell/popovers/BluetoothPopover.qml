import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 330
    panelHeight: Math.min(480, Math.max(180, contentCol.implicitHeight + 36))

    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property var pairedDevices: {
        var list = []
        var devs = Bluetooth.devices ? Bluetooth.devices.values : []
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i]
            if (d && (d.paired || d.connected)) list.push(d)
        }
        list.sort(function(a, b) { return a.connected === b.connected ? 0 : (a.connected ? -1 : 1) })
        return list
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰂯  Bluetooth"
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
                color: root.adapter && root.adapter.enabled ? Theme.bgHover : Theme.bgElevated
                border.width: 1
                border.color: root.adapter && root.adapter.enabled ? Theme.cyan : Theme.borderSubtle
                Text {
                    anchors.centerIn: parent
                    text: root.adapter && root.adapter.enabled ? "ON" : "OFF"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: root.adapter && root.adapter.enabled ? Theme.cyan : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (root.adapter) root.adapter.enabled = !root.adapter.enabled }
                }
            }
        }

        Text {
            visible: root.adapter && root.adapter.enabled && root.pairedDevices.length === 0
            text: "No paired devices"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }

        Repeater {
            model: root.adapter && root.adapter.enabled ? root.pairedDevices : []
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Theme.radiusPill
                color: modelData.connected ? Theme.bgHover : (btRowMouse.containsMouse ? Theme.bgElevated : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        text: modelData.connected ? "󰂱" : "󰂯"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeIcon
                        color: modelData.connected ? Theme.cyan : Theme.textMuted
                    }
                    Text {
                        text: modelData.deviceName || modelData.name || modelData.address
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: modelData.connected ? Theme.textPrimary : Theme.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: modelData.batteryAvailable
                        text: Math.round((modelData.battery <= 1.0 ? modelData.battery * 100 : modelData.battery)) + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.mint
                    }
                }

                MouseArea {
                    id: btRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData.connected) modelData.disconnect()
                        else modelData.connect()
                    }
                }
            }
        }
    }
}
