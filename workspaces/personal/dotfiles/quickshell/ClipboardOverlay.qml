import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: clipScope

    property bool open: false
    property string query: ""
    property int selectedIndex: 0
    property var entries: []

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (clipScope.open) {
                clipScope.open = false
                return
            }
            clipScope.query = ""
            clipScope.selectedIndex = 0
            histReader.running = true
            clipScope.open = true
            clipSearch.forceActiveFocus()
        }
    }

    Process {
        id: histReader
        command: ["/bin/sh", "-c", "cat ~/.config/clipse/clipboard_history.json 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text)
                    clipScope.entries = (data.clipboardHistory || []).slice(0, 60)
                } catch (e) {
                    clipScope.entries = []
                }
            }
        }
    }

    readonly property var filtered: {
        var q = query.trim().toLowerCase()
        var out = []
        for (var i = 0; i < entries.length; i++) {
            var it = entries[i]
            var val = String(it.value || "")
            if (!q || val.toLowerCase().indexOf(q) !== -1) {
                out.push(it)
            }
        }
        return out
    }

    function copySelected() {
        if (filtered.length === 0) return
        var idx = Math.max(0, Math.min(filtered.length - 1, selectedIndex))
        var item = filtered[idx]
        var fp = String(item.filePath || "")
        if (fp !== "" && fp !== "null") {
            Qt.createQmlObject('import Quickshell.Io; Process { command: ["/bin/sh", "-c", "wl-copy < " + ' + JSON.stringify(fp) + ']; running: true }', clipScope, "copyImg")
        } else {
            Qt.createQmlObject('import Quickshell.Io; Process { command: ["wl-copy", ' + JSON.stringify(String(item.value || "")) + ']; running: true }', clipScope, "copyTxt")
        }
        open = false
    }

    PanelWindow {
        visible: clipScope.open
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
            onClicked: clipScope.open = false
        }

        GlassSurface {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 120
            width: 700
            height: 500
            clip: true
            auroraBorder: true
            radius: Theme.radiusIsland

            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => { mouse.accepted = true }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Theme.radiusPill
                    color: Theme.bgElevated
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        Text {
                            text: "󰅌"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: Theme.cyan
                        }
                        TextInput {
                            id: clipSearch
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: Theme.textPrimary
                            text: clipScope.query
                            onTextChanged: { clipScope.query = text; clipScope.selectedIndex = 0 }
                            Keys.onEscapePressed: clipScope.open = false
                            Keys.onReturnPressed: clipScope.copySelected()
                            Keys.onUpPressed: clipScope.selectedIndex = Math.max(0, clipScope.selectedIndex - 1)
                            Keys.onDownPressed: clipScope.selectedIndex = Math.min(Math.max(0, clipScope.filtered.length - 1), clipScope.selectedIndex + 1)
                            Text {
                                anchors.fill: parent
                                text: "Search clipboard history..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                color: Theme.textMuted
                                visible: parent.text.length === 0
                            }
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: clipScope.filtered
                    currentIndex: clipScope.selectedIndex

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === clipScope.selectedIndex
                        readonly property string imgPath: String(modelData.filePath || "")
                        readonly property bool hasImg: imgPath !== "" && imgPath !== "null"

                        width: ListView.view.width
                        implicitHeight: hasImg ? 64 : 44
                        radius: Theme.radiusPill
                        color: isSel ? Theme.bgHover : (cMouse.containsMouse ? Theme.bgElevated : "transparent")
                        border.width: isSel ? 1 : 0
                        border.color: Theme.cyan

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 10

                            Image {
                                visible: hasImg
                                source: hasImg ? ("file://" + imgPath) : ""
                                Layout.preferredWidth: 48
                                Layout.preferredHeight: 48
                                Layout.maximumWidth: 48
                                Layout.maximumHeight: 48
                                sourceSize: Qt.size(64, 64)
                                fillMode: Image.PreserveAspectCrop
                            }

                            Text {
                                text: String(modelData.value || "").replace(/\s+/g, " ").trim()
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: isSel ? Theme.textPrimary : Theme.textMuted
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            Text {
                                text: String(modelData.recorded || "").slice(11, 16)
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: cMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: clipScope.selectedIndex = index
                            onClicked: {
                                clipScope.selectedIndex = index
                                clipScope.copySelected()
                            }
                        }
                    }
                }

                Text {
                    text: "Enter: copy · Esc: close"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    Layout.alignment: Qt.AlignRight
                }
            }
        }
    }
}
