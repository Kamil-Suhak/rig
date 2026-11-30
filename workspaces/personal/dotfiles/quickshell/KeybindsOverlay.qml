import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: kbScope

    property bool open: false
    property var columnsData: [[], [], []]

    IpcHandler {
        target: "keybinds"
        function toggle(): void {
            if (!kbScope.open) parseProc.running = true
            kbScope.open = !kbScope.open
            if (kbScope.open) focusCatcher.forceActiveFocus()
        }
    }

    Process {
        id: parseProc
        command: ["/bin/sh", "-c", "~/.config/hypr/scripts/keybinds-help.sh --json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var rows = JSON.parse(this.text)
                    var cols = [[], [], []]
                    var perCol = Math.ceil(rows.length / 3)
                    for (var i = 0; i < rows.length; i++) {
                        cols[Math.min(2, Math.floor(i / Math.max(1, perCol)))].push(rows[i])
                    }
                    kbScope.columnsData = cols
                } catch (e) {}
            }
        }
    }

    PanelWindow {
        visible: kbScope.open
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: true
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: kbScope.open = false
        }

        GlassSurface {
            id: card
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 1260)
            height: Math.min(parent.height - 60, mainCol.implicitHeight + 32)
            auroraBorder: true
            radius: Theme.radiusIsland
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => { mouse.accepted = true }
            }

            ColumnLayout {
                id: mainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12
                focus: true
                Keys.onEscapePressed: kbScope.open = false

                Item {
                    id: focusCatcher
                    focus: true
                    Keys.onEscapePressed: kbScope.open = false
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "󰌌  Keybinds"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                        color: Theme.cyan
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "SUPER + H or Esc to close"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Layout.alignment: Qt.AlignTop

                    Repeater {
                        model: kbScope.columnsData
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: 5

                            Repeater {
                                model: modelData
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 26
                                    radius: 6
                                    color: Theme.bgElevated

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: modelData.key
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.cyan
                                            Layout.preferredWidth: 155
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: modelData.desc
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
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
}
