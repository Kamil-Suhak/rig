import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: switcherScope

    property bool open: false
    property int selectedIndex: 0
    property var mruAddrs: []
    property var windowList: []

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            var top = Hyprland.activeToplevel
            if (!top || !top.address) return
            var addr = String(top.address)
            var next = [addr]
            for (var i = 0; i < switcherScope.mruAddrs.length; i++) {
                if (switcherScope.mruAddrs[i] !== addr) next.push(switcherScope.mruAddrs[i])
            }
            switcherScope.mruAddrs = next
        }
    }

    function rebuildList() {
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : []
        var byAddr = {}
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i]
            if (w && w.address) byAddr[String(w.address)] = w
        }
        var ordered = []
        var seen = {}
        for (var j = 0; j < mruAddrs.length; j++) {
            var a = mruAddrs[j]
            if (byAddr[a] && !seen[a]) {
                ordered.push(byAddr[a])
                seen[a] = true
            }
        }
        for (var k = 0; k < wins.length; k++) {
            var wk = wins[k]
            if (!wk || !wk.address) continue
            var ak = String(wk.address)
            if (!seen[ak]) {
                ordered.push(wk)
                seen[ak] = true
            }
        }
        windowList = ordered
    }

    function step(dir) {
        if (!open) {
            rebuildList()
            if (windowList.length === 0) return
            selectedIndex = windowList.length > 1 ? (dir > 0 ? 1 : windowList.length - 1) : 0
            open = true
            focusCatcher.forceActiveFocus()
            return
        }
        if (windowList.length === 0) {
            open = false
            return
        }
        selectedIndex = (selectedIndex + dir + windowList.length) % windowList.length
    }

    function commit() {
        var idx = selectedIndex
        open = false
        if (idx >= 0 && idx < windowList.length) {
            var w = windowList[idx]
            var addr = w && w.address ? String(w.address) : ""
            if (addr) {
                if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + addr + "' })")
                else Hyprland.dispatch("focuswindow address:" + addr)
            } else if (w && w.wayland) w.wayland.activate()
        }
    }

    IpcHandler {
        target: "alttab"
        function next(): void { switcherScope.step(1) }
        function prev(): void { switcherScope.step(-1) }
        function commit(): void { switcherScope.commit() }
    }

    PanelWindow {
        visible: switcherScope.open || switcherCard.opacity > 0.01
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: switcherScope.open
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: switcherScope.open = false
        }

        GlassSurface {
            id: switcherCard
            anchors.centerIn: parent
            width: Math.min(parent.width - 100, 600)
            height: Math.min(parent.height - 140, 24 + switcherList.count * 44)
            auroraBorder: true
            radius: Theme.radiusIsland
            clip: true

            opacity: switcherScope.open ? 1.0 : 0.0
            scale: switcherScope.open ? 1.0 : 0.96
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Item {
                id: focusCatcher
                anchors.fill: parent
                focus: true
                Keys.onTabPressed: (ev) => {
                    switcherScope.step((ev.modifiers & Qt.ShiftModifier) ? -1 : 1)
                    ev.accepted = true
                }
                Keys.onBacktabPressed: (ev) => {
                    switcherScope.step(-1)
                    ev.accepted = true
                }
                Keys.onDownPressed: switcherScope.step(1)
                Keys.onUpPressed: switcherScope.step(-1)
                Keys.onReturnPressed: switcherScope.commit()
                Keys.onEscapePressed: switcherScope.open = false
                Keys.onReleased: (ev) => {
                    if (ev.key === Qt.Key_Alt || ev.key === Qt.Key_AltGr) {
                        switcherScope.commit()
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => { mouse.accepted = true }
            }

            ListView {
                id: switcherList
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4
                clip: true
                model: switcherScope.windowList
                currentIndex: switcherScope.selectedIndex
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === switcherScope.selectedIndex
                    width: switcherList.width
                    height: 40
                    radius: Theme.radiusPill
                    color: isSel ? Theme.bgHover : (rowMouse.containsMouse ? Theme.bgElevated : "transparent")
                    border.width: isSel ? 1 : 0
                    border.color: Theme.cyan

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: "󰖲"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: isSel ? Theme.cyan : Theme.textMuted
                        }

                        Text {
                            text: (modelData && modelData.title) ? modelData.title : "Window"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeBar
                            font.bold: isSel
                            color: isSel ? Theme.textPrimary : Theme.textMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            implicitWidth: wsLbl.implicitWidth + 10
                            implicitHeight: 20
                            radius: 6
                            color: Theme.bgElevated
                            Text {
                                id: wsLbl
                                anchors.centerIn: parent
                                text: "ws " + (modelData && modelData.workspace ? modelData.workspace.id : "?")
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: switcherScope.selectedIndex = index
                        onClicked: {
                            switcherScope.selectedIndex = index
                            switcherScope.commit()
                        }
                    }
                }
            }
        }
    }
}
