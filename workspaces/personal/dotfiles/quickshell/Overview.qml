import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "components"

Scope {
    id: ovScope

    property bool open: false

    IpcHandler {
        target: "overview"
        function toggle(): void {
            ovScope.open = !ovScope.open
            if (ovScope.open) focusCatcher.forceActiveFocus()
        }
    }

    readonly property var workspacesList: {
        if (!ovScope.open) return []
        var wsRaw = Hyprland.workspaces ? Hyprland.workspaces.values : []
        var winsRaw = Hyprland.toplevels ? Hyprland.toplevels.values : []
        var out = []
        for (var i = 0; i < wsRaw.length; i++) {
            var ws = wsRaw[i]
            if (!ws || ws.id <= 0) continue
            var wsWins = []
            for (var j = 0; j < winsRaw.length; j++) {
                var w = winsRaw[j]
                if (w && w.workspace && w.workspace.id === ws.id) wsWins.push(w)
            }
            out.push({
                ws: ws,
                id: ws.id,
                name: ws.name || String(ws.id),
                active: !!ws.active,
                monName: ws.monitor ? ws.monitor.name : "",
                windows: wsWins,
                previewWin: wsWins.length > 0 ? wsWins[0] : null
            })
        }
        out.sort(function(a, b) { return a.id - b.id })
        return out
    }

    PanelWindow {
        visible: ovScope.open || ovContainer.opacity > 0.01
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: ovScope.open
        color: "#a8090d12"

        Item {
            id: focusCatcher
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: ovScope.open = false
        }

        MouseArea {
            anchors.fill: parent
            onClicked: ovScope.open = false
        }

        ColumnLayout {
            id: ovContainer
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1180)
            spacing: 16

            opacity: ovScope.open ? 1.0 : 0.0
            scale: ovScope.open ? 1.0 : 0.96
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰖲  Workspaces"
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.bold: true
                    color: Theme.cyan
                    Layout.fillWidth: true
                }
                Text {
                    text: ovScope.workspacesList.length + " active"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: Math.max(1, Math.min(4, ovScope.workspacesList.length))
                columnSpacing: 16
                rowSpacing: 16

                Repeater {
                    model: ovScope.workspacesList
                    delegate: GlassSurface {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 270
                        Layout.preferredHeight: 204
                        clip: true
                        auroraBorder: tileMouse.containsMouse || modelData.active
                        radius: Theme.radiusIsland

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    implicitWidth: wsBadge.implicitWidth + 12
                                    implicitHeight: 22
                                    radius: 6
                                    color: modelData.active ? Theme.cyan : Theme.bgHover
                                    Text {
                                        id: wsBadge
                                        anchors.centerIn: parent
                                        text: "ws " + modelData.id
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: modelData.active ? Theme.bgDeep : Theme.cyan
                                    }
                                }

                                Text {
                                    text: modelData.monName
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: modelData.windows.length + (modelData.windows.length === 1 ? " win" : " wins")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                ScreencopyView {
                                    visible: ovScope.open && modelData.previewWin && modelData.previewWin.wayland
                                    anchors.fill: parent
                                    captureSource: (ovScope.open && modelData.previewWin && modelData.previewWin.wayland) ? modelData.previewWin.wayland : null
                                    live: ovScope.open
                                }

                                Text {
                                    visible: !modelData.previewWin
                                    anchors.centerIn: parent
                                    text: "Empty workspace"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textMuted
                                }
                            }

                            RowLayout {
                                visible: modelData.windows.length > 0
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: modelData.windows.slice(0, 3)
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: 22
                                        radius: 6
                                        color: winChipMouse.containsMouse ? Theme.bgHover : Theme.bgElevated

                                        Text {
                                            anchors.fill: parent
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            verticalAlignment: Text.AlignVCenter
                                            text: (modelData && modelData.title) ? modelData.title : "Window"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: winChipMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            id: winChipMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                var addr = modelData && modelData.address ? String(modelData.address) : ""
                                                if (!addr) return
                                                if (mouse.button === Qt.MiddleButton) {
                                                    if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + addr + "' })")
                                                    else Hyprland.dispatch("closewindow address:" + addr)
                                                } else {
                                                    if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + addr + "' })")
                                                    else Hyprland.dispatch("focuswindow address:" + addr)
                                                    ovScope.open = false
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                mouse.accepted = true
                                var wsId = modelData.id
                                if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })")
                                else Hyprland.dispatch("workspace " + wsId)
                                ovScope.open = false
                            }
                        }
                    }
                }
            }
        }
    }
}
