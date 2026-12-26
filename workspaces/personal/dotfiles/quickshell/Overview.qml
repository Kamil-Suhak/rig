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
    property int selectedIndex: 0
    property var mruWsIds: []
    property var cycleOrder: []

    function recordWorkspace(wsId) {
        if (!wsId || wsId <= 0) return
        var next = [wsId]
        for (var i = 0; i < ovScope.mruWsIds.length; i++) {
            if (ovScope.mruWsIds[i] !== wsId) next.push(ovScope.mruWsIds[i])
        }
        ovScope.mruWsIds = next
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            var ws = Hyprland.focusedWorkspace
            if (ws && ws.id > 0) ovScope.recordWorkspace(ws.id)
        }
    }

    Component.onCompleted: {
        var ws = Hyprland.focusedWorkspace
        if (ws && ws.id > 0) ovScope.recordWorkspace(ws.id)
    }

    function compareWsNumeric(a, b) {
        if (a === 9) return 1
        if (b === 9) return -1
        return a - b
    }

    function switchWorkspace(wsId) {
        if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })")
        else Hyprland.dispatch("workspace " + wsId)
    }

    function cycleNumeric(dir) {
        var wsRaw = Hyprland.workspaces ? Hyprland.workspaces.values : []
        var ids = []
        for (var i = 0; i < wsRaw.length; i++) {
            var ws = wsRaw[i]
            if (ws && ws.id > 0) ids.push(ws.id)
        }
        if (ids.length === 0) return
        ids.sort(ovScope.compareWsNumeric)
        var focused = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
        var idx = ids.indexOf(focused)
        if (idx === -1) idx = 0
        var target = ids[(idx + dir + ids.length) % ids.length]
        ovScope.switchWorkspace(target)
    }

    function buildMruOrder() {
        var wsRaw = Hyprland.workspaces ? Hyprland.workspaces.values : []
        var liveIds = []
        for (var i = 0; i < wsRaw.length; i++) {
            var ws = wsRaw[i]
            if (ws && ws.id > 0) liveIds.push(ws.id)
        }
        liveIds.sort(ovScope.compareWsNumeric)
        var activeId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
        var ordered = []
        var seen = {}
        for (var j = 0; j < ovScope.mruWsIds.length; j++) {
            var id = ovScope.mruWsIds[j]
            if (id !== activeId && liveIds.indexOf(id) !== -1 && !seen[id]) {
                ordered.push(id)
                seen[id] = true
            }
        }
        for (var k = 0; k < liveIds.length; k++) {
            var lk = liveIds[k]
            if (lk !== activeId && !seen[lk]) {
                ordered.push(lk)
                seen[lk] = true
            }
        }
        if (activeId > 0 && liveIds.indexOf(activeId) !== -1) ordered.push(activeId)
        return ordered
    }

    function step(dir) {
        if (!ovScope.open) {
            ovScope.cycleOrder = ovScope.buildMruOrder()
            if (ovScope.cycleOrder.length === 0) return
            ovScope.selectedIndex = dir < 0 ? ovScope.cycleOrder.length - 1 : 0
            ovScope.open = true
            Qt.callLater(function() { if (ovScope.open) focusCatcher.forceActiveFocus() })
            return
        }
        var len = ovScope.workspacesList.length
        if (len === 0) {
            ovScope.open = false
            return
        }
        ovScope.selectedIndex = (ovScope.selectedIndex + dir + len) % len
    }

    function commit() {
        var list = ovScope.workspacesList
        var idx = ovScope.selectedIndex
        ovScope.open = false
        if (idx >= 0 && idx < list.length) {
            ovScope.switchWorkspace(list[idx].id)
        }
    }

    onOpenChanged: {
        if (open) {
            Qt.callLater(function() { if (ovScope.open) focusCatcher.forceActiveFocus() })
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void {
            if (!ovScope.open) {
                ovScope.cycleOrder = ovScope.buildMruOrder()
                ovScope.selectedIndex = 0
                ovScope.open = true
            } else {
                ovScope.open = false
            }
        }
        function next(): void { ovScope.step(1) }
        function prev(): void { ovScope.step(-1) }
        function commit(): void { ovScope.commit() }
        function cycleNext(): void { ovScope.cycleNumeric(1) }
        function cyclePrev(): void { ovScope.cycleNumeric(-1) }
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
        var order = ovScope.cycleOrder || []
        out.sort(function(a, b) {
            var ia = order.indexOf(a.id)
            var ib = order.indexOf(b.id)
            if (ia !== -1 && ib !== -1) return ia - ib
            if (ia !== -1) return -1
            if (ib !== -1) return 1
            return ovScope.compareWsNumeric(a.id, b.id)
        })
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
            Keys.onTabPressed: (ev) => {
                ovScope.step((ev.modifiers & Qt.ShiftModifier) ? -1 : 1)
                ev.accepted = true
            }
            Keys.onBacktabPressed: (ev) => {
                ovScope.step(-1)
                ev.accepted = true
            }
            Keys.onRightPressed: ovScope.step(1)
            Keys.onLeftPressed: ovScope.step(-1)
            Keys.onReturnPressed: ovScope.commit()
            Keys.onEnterPressed: ovScope.commit()
            Keys.onEscapePressed: ovScope.open = false
            Keys.onReleased: (ev) => {
                if (ev.key === Qt.Key_Super_L || ev.key === Qt.Key_Super_R || ev.key === Qt.Key_Meta) {
                    ovScope.commit()
                }
            }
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
                        required property int index
                        readonly property bool isSelected: index === ovScope.selectedIndex
                        Layout.fillWidth: true
                        Layout.preferredWidth: 270
                        Layout.preferredHeight: 204
                        clip: true
                        auroraBorder: isSelected || tileMouse.containsMouse
                        opacity: (isSelected || tileMouse.containsMouse) ? 1.0 : 0.78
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
                                    color: isSelected ? Theme.cyan : (modelData.active ? Theme.bgElevated : Theme.bgHover)
                                    Text {
                                        id: wsBadge
                                        anchors.centerIn: parent
                                        text: modelData.id === 9 ? "\uf109" : ("ws " + modelData.id)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: isSelected ? Theme.bgDeep : Theme.cyan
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
                                ovScope.switchWorkspace(modelData.id)
                                ovScope.open = false
                            }
                        }
                    }
                }
            }
        }
    }
}
