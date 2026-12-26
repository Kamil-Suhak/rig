import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 350
    panelHeight: Math.min(520, Math.max(220, headerCol.implicitHeight + (Networking.wifiEnabled ? Math.min(340, apCol.implicitHeight) : 0) + 46))

    property var pendingNet: null
    property string pskInput: ""
    property string connectivity: ""
    property bool connChecking: false

    function refreshConnectivity(forceProbe) {
        if (connProc.running) return
        connChecking = true
        connProc.command = forceProbe
            ? ["nmcli", "networking", "connectivity", "check"]
            : ["nmcli", "networking", "connectivity"]
        connProc.running = true
    }

    onOpenChanged: {
        if (open) {
            refreshConnectivity(false)
        } else {
            scanStopTimer.stop()
            if (root.wifiDev) root.wifiDev.scannerEnabled = false
        }
    }

    Timer {
        id: scanStopTimer
        interval: 6000
        repeat: false
        onTriggered: if (root.wifiDev) root.wifiDev.scannerEnabled = false
    }

    Process {
        id: connProc
        command: ["nmcli", "networking", "connectivity"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.connChecking = false
                var val = (this.text || "").trim().toLowerCase()
                if (val !== "") root.connectivity = val
            }
        }
    }

    readonly property var wiredDevs: {
        var list = []
        var devs = Networking.devices ? Networking.devices.values : []
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wired) list.push(devs[i])
        }
        return list
    }

    readonly property var wifiDev: {
        var devs = Networking.devices ? Networking.devices.values : []
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) return devs[i]
        }
        return null
    }

    readonly property var wifiNetworks: {
        if (!wifiDev || !wifiDev.networks) return []
        var seen = {}
        var list = []
        var raw = wifiDev.networks.values
        for (var i = 0; i < raw.length; i++) {
            var n = raw[i]
            if (!n || !n.name || seen[n.name]) continue
            seen[n.name] = true
            list.push(n)
        }
        list.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            return (b.signalStrength || 0) - (a.signalStrength || 0)
        })
        return list.slice(0, 12)
    }

    function wifiIcon(strength) {
        var pct = strength <= 1.0 ? strength * 100 : strength
        if (pct >= 75) return "󰤨"
        if (pct >= 50) return "󰤥"
        if (pct >= 25) return "󰤢"
        return "󰤟"
    }

    ColumnLayout {
        id: contentCol
        anchors.fill: parent
        spacing: 10

        ColumnLayout {
            id: headerCol
            Layout.fillWidth: true
            spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰤨  Network"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.bold: true
                color: Theme.mint
                Layout.fillWidth: true
            }
            // Subtle internet reachability indicator (click to force NM connectivity check)
            Rectangle {
                id: connPill
                visible: root.connectivity !== "" || root.connChecking
                readonly property string st: root.connectivity
                readonly property color dotColor: root.connChecking
                    ? Theme.cyan
                    : (st === "full" ? Theme.mint : (st === "limited" || st === "portal" ? Theme.amber : Theme.coral))
                readonly property string labelText: root.connChecking
                    ? "Checking..."
                    : (st === "full" ? "Online" : (st === "limited" ? "No Internet" : (st === "portal" ? "Portal" : (st === "none" ? "Offline" : st))))
                implicitWidth: connRow.implicitWidth + 12
                implicitHeight: 22
                radius: Theme.radiusPill
                color: connMouse.containsMouse ? Theme.bgElevated : "transparent"

                Row {
                    id: connRow
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: connPill.dotColor
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: connPill.labelText
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: connPill.st === "full" && !root.connChecking ? Theme.textMuted : connPill.dotColor
                    }
                }

                MouseArea {
                    id: connMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refreshConnectivity(true)
                }
            }
            // Wi-Fi toggle pill
            Rectangle {
                implicitWidth: 74
                implicitHeight: 24
                radius: Theme.radiusPill
                color: Networking.wifiEnabled ? Theme.bgHover : Theme.bgElevated
                border.width: 1
                border.color: Networking.wifiEnabled ? Theme.mint : Theme.borderSubtle
                Text {
                    anchors.centerIn: parent
                    text: Networking.wifiEnabled ? "Wi-Fi ON" : "Wi-Fi OFF"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Networking.wifiEnabled ? Theme.mint : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }
        }

        // Wired / Ethernet devices (always shown even when Wi-Fi is off)
        Repeater {
            model: root.wiredDevs
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 32
                radius: Theme.radiusPill
                color: Theme.bgElevated

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8
                    Text {
                        text: modelData.connected ? "󰈀" : "󰈂"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeIcon
                        color: modelData.connected ? Theme.mint : Theme.textMuted
                    }
                    Text {
                        text: modelData.name + (modelData.connected ? " (connected)" : " (unplugged)")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: modelData.connected ? Theme.textPrimary : Theme.textMuted
                        Layout.fillWidth: true
                    }
                }
            }
        }

        // Wi-Fi list
        RowLayout {
            Layout.fillWidth: true
            visible: Networking.wifiEnabled
            Text {
                text: "WI-FI NETWORKS"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: Theme.textMuted
                Layout.fillWidth: true
            }
            Text {
                text: root.wifiDev && root.wifiDev.scannerEnabled ? "Scanning..." : "󰑐 Rescan"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.cyan
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.wifiDev) {
                            root.wifiDev.scannerEnabled = true
                            scanStopTimer.restart()
                        }
                        root.refreshConnectivity(true)
                    }
                }
            }
        }

        // Inline PSK prompt
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: Theme.radiusPill
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.cyan
            visible: root.pendingNet !== null

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                Text {
                    text: "󰌾"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeBar
                    color: Theme.cyan
                }
                TextInput {
                    id: pskBox
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textPrimary
                    text: root.pskInput
                    onTextChanged: root.pskInput = text
                    Keys.onReturnPressed: {
                        if (root.pendingNet && text.length > 0) {
                            root.pendingNet.connectWithPsk(text)
                            root.pendingNet = null
                            root.pskInput = ""
                        }
                    }
                    Keys.onEscapePressed: {
                        root.pendingNet = null
                        root.pskInput = ""
                    }
                    Text {
                        anchors.fill: parent
                        text: root.pendingNet ? ("Password for " + root.pendingNet.name + "...") : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                        visible: parent.text.length === 0
                    }
                }
            }
        }
        }

        Flickable {
            id: apFlick
            visible: Networking.wifiEnabled
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: apCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            ColumnLayout {
                id: apCol
                width: apFlick.width
                spacing: 4

                Repeater {
                    model: Networking.wifiEnabled ? root.wifiNetworks : []
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isOpen: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: Theme.radiusPill
                        color: modelData.connected ? Theme.bgHover : (rowMouse.containsMouse ? Theme.bgElevated : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8
                            Text {
                                text: root.wifiIcon(modelData.signalStrength || 0)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: modelData.connected ? Theme.mint : Theme.textPrimary
                            }
                            Text {
                                text: modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: modelData.connected ? Theme.textPrimary : Theme.textMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: !isOpen ? "󰌾" : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.textMuted
                            }
                            Text {
                                text: modelData.connected ? "✓" : (modelData.known ? "saved" : "")
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: modelData.connected ? Theme.mint : Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.connected) {
                                    modelData.disconnect()
                                } else if (modelData.known || isOpen) {
                                    modelData.connect()
                                } else {
                                    root.pendingNet = modelData
                                    root.pskInput = ""
                                    pskBox.forceActiveFocus()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
