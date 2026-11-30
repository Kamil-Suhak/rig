import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: palScope

    property bool open: false
    property string query: ""
    property int selectedIndex: 0

    signal openLauncher(string mode)
    signal openMath()
    signal openClipboard()
    signal openLock()
    signal openOverview()
    signal openBarPopover(string name)
    signal toggleNotifDrawer()

    IpcHandler {
        target: "palette"
        function toggle(): void {
            if (palScope.open) {
                palScope.open = false
                return
            }
            palScope.query = ""
            palScope.selectedIndex = 0
            palScope.open = true
            palInput.forceActiveFocus()
        }
    }

    readonly property var allActions: [
        { cat: "Picker", icon: "󰀻", label: "Apps Launcher", sub: "SUPER + R", fn: function() { palScope.openLauncher("apps") } },
        { cat: "Picker", icon: "󰸉", label: "Next Wallpaper", sub: "wallpaper-rotate", cmd: "python3 ~/code/projects/rig/configs/bin/wallpaper-rotate next" },
        { cat: "Picker", icon: "󰃬", label: "Math Scratchpad", sub: "SUPER + =", fn: function() { palScope.openMath() } },
        { cat: "Picker", icon: "󰚩", label: "Antigravity Sessions (agy / ask)", sub: "SUPER + CTRL + A", cmd: "~/code/projects/rig/configs/bin/agy-picker" },
        { cat: "Picker", icon: "󰉋", label: "Worksets", sub: "SUPER + CTRL + W", cmd: "~/code/projects/rig/configs/bin/workset-picker" },
        { cat: "Picker", icon: "󰨞", label: "VS Code Profiles", sub: "SUPER + CTRL + C", cmd: "~/.config/hypr/scripts/code-picker.sh" },
        { cat: "Picker", icon: "󰠮", label: "Raw Notes", sub: "SUPER + CTRL + N", cmd: "~/.config/hypr/scripts/note-picker.sh" },
        { cat: "Picker", icon: "󰎜", label: "Quick Note", sub: "SUPER + N", cmd: "~/.config/hypr/scripts/quick-note.sh" },
        { cat: "Picker", icon: "󰅌", label: "Clipboard History", sub: "SUPER + SHIFT + V", fn: function() { palScope.openClipboard() } },
        { cat: "Picker", icon: "󰌌", label: "Keybinds Cheat Sheet", sub: "SUPER + H", cmd: "~/.config/hypr/scripts/keybinds-help.sh" },
        { cat: "System", icon: "󰕾", label: "Audio Mixer", sub: "Bar Popover", fn: function() { palScope.openBarPopover("audio") } },
        { cat: "System", icon: "󰤨", label: "Network / Wi-Fi", sub: "Bar Popover", fn: function() { palScope.openBarPopover("wifi") } },
        { cat: "System", icon: "󰂯", label: "Bluetooth", sub: "Bar Popover", fn: function() { palScope.openBarPopover("bluetooth") } },
        { cat: "System", icon: "󰑐", label: "Power Mode", sub: "Auto / Low / High / Server", fn: function() { palScope.openBarPopover("power") } },
        { cat: "System", icon: "󰂚", label: "Notifications Drawer", sub: "History & DND", fn: function() { palScope.toggleNotifDrawer() } },
        { cat: "System", icon: "󰖲", label: "Workspace Overview", sub: "SUPER + Tab", fn: function() { palScope.openOverview() } },
        { cat: "System", icon: "󰌾", label: "Lock Screen", sub: "SUPER + L", fn: function() { palScope.openLock() } },
        { cat: "System", icon: "󰐥", label: "Power Menu", sub: "SUPER + Esc", cmd: "~/.config/hypr/scripts/powermenu.sh" },
        { cat: "System", icon: "󰚰", label: "Update System (aur-safe)", sub: "Ghostty", cmd: "ghostty -e ~/.local/bin/aur-safe" }
    ]

    readonly property var filtered: {
        var q = query.trim().toLowerCase()
        if (!q) return allActions
        var out = []
        for (var i = 0; i < allActions.length; i++) {
            var a = allActions[i]
            if ((a.label + " " + a.cat + " " + a.sub).toLowerCase().indexOf(q) !== -1) out.push(a)
        }
        return out
    }

    function runSelected() {
        if (filtered.length === 0) return
        var idx = Math.max(0, Math.min(filtered.length - 1, selectedIndex))
        var act = filtered[idx]
        open = false
        if (act.fn) {
            act.fn()
        } else if (act.cmd) {
            Qt.createQmlObject('import Quickshell.Io; Process { command: ["/bin/sh", "-c", ' + JSON.stringify(act.cmd) + ']; running: true }', palScope, "palCmd")
        }
    }

    PanelWindow {
        visible: palScope.open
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
            onClicked: palScope.open = false
        }

        GlassSurface {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 120
            width: 620
            height: 480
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
                            text: "󰌧"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: Theme.mint
                        }
                        TextInput {
                            id: palInput
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: Theme.textPrimary
                            text: palScope.query
                            onTextChanged: { palScope.query = text; palScope.selectedIndex = 0 }
                            Keys.onEscapePressed: palScope.open = false
                            Keys.onReturnPressed: palScope.runSelected()
                            Keys.onUpPressed: palScope.selectedIndex = Math.max(0, palScope.selectedIndex - 1)
                            Keys.onDownPressed: palScope.selectedIndex = Math.min(Math.max(0, palScope.filtered.length - 1), palScope.selectedIndex + 1)
                            Text {
                                anchors.fill: parent
                                text: "System palette — search any picker or action..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                color: Theme.textMuted
                                visible: parent.text.length === 0
                            }
                        }
                    }
                }

                ListView {
                    id: palList
                    Layout.fillWidth: true
                    Layout.maximumWidth: parent.width
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: palScope.filtered
                    currentIndex: palScope.selectedIndex

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === palScope.selectedIndex
                        width: palList.width
                        implicitHeight: 36
                        radius: Theme.radiusPill
                        color: isSel ? Theme.bgHover : (pMouse.containsMouse ? Theme.bgElevated : "transparent")
                        border.width: isSel ? 1 : 0
                        border.color: Theme.cyan

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10
                            Text {
                                text: modelData.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeIcon
                                color: isSel ? Theme.mint : Theme.cyan
                                Layout.preferredWidth: 22
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Text {
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeBar
                                color: isSel ? Theme.textPrimary : Theme.textMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.sub
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: palScope.selectedIndex = index
                            onClicked: {
                                palScope.selectedIndex = index
                                palScope.runSelected()
                            }
                        }
                    }
                }
            }
        }
    }
}
