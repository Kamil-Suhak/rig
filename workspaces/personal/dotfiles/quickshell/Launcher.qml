import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: launcherScope

    property bool open: false
    property string mode: "apps" // "apps" | "dmenu"
    property string query: ""
    property int selectedIndex: 0

    // dmenu state
    property var dmenuTabs: []
    property int dmenuTabIdx: 0
    property string dmenuPrompt: "Search"
    property string dmenuMessage: ""
    property string dmenuResultPath: ""
    property bool dmenuFreeText: false
    property string dmenuPreset: "default"
    property string lastDmenuPrompt: ""

    readonly property bool isRow: mode === "dmenu" && dmenuPreset === "row"
    readonly property bool isTiles: mode === "dmenu" && (dmenuPreset === "tiles" || dmenuPreset === "row")
    readonly property int tileColumns: isRow ? Math.max(1, filteredItems.length) : 4

    readonly property int cardWidth: {
        if (mode !== "dmenu") return 680
        if (dmenuPreset === "compact") return 340
        if (dmenuPreset === "input") return 540
        if (dmenuPreset === "tiles") return 540
        if (dmenuPreset === "row") return Math.min(760, Math.max(460, filteredItems.length * 124 + 32))
        if (dmenuPreset === "wide") return 820
        return 680
    }

    readonly property int cardHeight: {
        if (mode !== "dmenu") return 460
        if (dmenuPreset === "input") return 118
        if (dmenuPreset === "row") return 182
        if (dmenuPreset === "tiles") return Math.min(480, 128 + Math.ceil(Math.max(1, filteredItems.length) / tileColumns) * 106)
        if (dmenuPreset === "compact") return Math.min(420, 140 + Math.max(1, filteredItems.length) * 40)
        if (dmenuPreset === "wide") return Math.min(540, 140 + Math.max(1, filteredItems.length) * 40)
        return Math.min(480, 140 + Math.max(1, filteredItems.length) * 40)
    }

    IpcHandler {
        target: "launcher"
        function open(targetMode: string): void {
            var m = targetMode || "apps"
            if (launcherScope.open && launcherScope.mode === m) {
                launcherScope.closeModal()
                return
            }
            launcherScope.mode = m
            launcherScope.query = ""
            launcherScope.selectedIndex = 0
            launcherScope.open = true
            searchInput.forceActiveFocus()
        }
        function dmenu(specPath: string, resultPath: string): void {
            launcherScope.dmenuResultPath = resultPath
            specReader.command = ["cat", specPath]
            specReader.running = true
        }
    }

    Process {
        id: specReader
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var spec = JSON.parse(this.text)
                    var nextPrompt = spec.prompt || "Pick"
                    if (launcherScope.open && launcherScope.mode === "dmenu" && nextPrompt === launcherScope.lastDmenuPrompt) {
                        var newOut = launcherScope.dmenuResultPath
                        launcherScope.dmenuResultPath = ""
                        launcherScope.open = false
                        if (newOut) {
                            Qt.createQmlObject(
                                'import Quickshell.Io; Process { command: ["python3", "-c", "import sys, pathlib; pathlib.Path(sys.argv[1]).write_text(\'{\\"action\\":\\"cancel\\"}\')", '
                                + JSON.stringify(newOut) + ']; running: true }',
                                launcherScope,
                                "cancelSecond"
                            )
                        }
                        return
                    }
                    launcherScope.lastDmenuPrompt = nextPrompt
                    launcherScope.dmenuPrompt = nextPrompt
                    launcherScope.dmenuMessage = spec.message || ""
                    launcherScope.dmenuFreeText = !!spec.freeText
                    launcherScope.dmenuPreset = spec.preset || (launcherScope.dmenuFreeText ? "input" : "default")
                    launcherScope.dmenuTabs = spec.tabs || [{ id: "default", label: spec.prompt || "Items", items: spec.items || [] }]
                    launcherScope.dmenuTabIdx = spec.initialTab || 0
                    launcherScope.mode = "dmenu"
                    launcherScope.query = ""
                    launcherScope.selectedIndex = 0
                    launcherScope.open = true
                    searchInput.forceActiveFocus()
                } catch (e) {}
            }
        }
    }

    function writeDmenuResult(payload) {
        if (!dmenuResultPath) return
        var jsonStr = JSON.stringify(payload)
        var outPath = dmenuResultPath
        dmenuResultPath = ""
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ["python3", "-c", "import sys, pathlib; pathlib.Path(sys.argv[1]).write_text(sys.argv[2])", '
            + JSON.stringify(outPath) + ', ' + JSON.stringify(jsonStr) + ']; running: true }',
            launcherScope,
            "resultWriter"
        )
    }

    function closeModal() {
        if (mode === "dmenu" && dmenuResultPath !== "") {
            writeDmenuResult({ action: "cancel" })
        }
        open = false
    }

    readonly property var filteredItems: {
        var q = query.trim().toLowerCase()
        var out = []
        if (mode === "apps") {
            var apps = DesktopEntries.applications ? DesktopEntries.applications.values : []
            for (var i = 0; i < apps.length; i++) {
                var a = apps[i]
                if (!a || a.noDisplay) continue
                var text = ((a.name || "") + " " + (a.genericName || "") + " " + (a.keywords || "")).toLowerCase()
                if (!q || text.indexOf(q) !== -1) {
                    out.push({ label: a.name, sublabel: a.genericName || "", icon: a.icon || "", entry: a })
                }
            }
            out.sort(function(x, y) { return x.label.localeCompare(y.label) })
            return out.slice(0, 40)
        }
        if (mode === "dmenu") {
            var tab = dmenuTabs[dmenuTabIdx]
            var items = tab ? (tab.items || []) : []
            for (var k = 0; k < items.length; k++) {
                var it = items[k]
                var hay = ((it.label || "") + " " + (it.sublabel || "")).toLowerCase()
                if (!q || hay.indexOf(q) !== -1) {
                    out.push({
                        label: it.label || "",
                        sublabel: it.sublabel || "",
                        icon: it.icon || "",
                        glyph: it.glyph || "",
                        accent: it.accent || "",
                        info: it.info || "",
                        origIndex: k
                    })
                }
            }
            return out
        }
        return []
    }

    function activateItem(actionName) {
        if (mode === "dmenu" && dmenuFreeText && (filteredItems.length === 0 || actionName === "select")) {
            var qText = query.trim()
            if (qText !== "") {
                writeDmenuResult({ action: "select", tab: "default", index: 0, info: qText, label: qText })
                open = false
            }
            return
        }
        if (filteredItems.length === 0) return
        var idx = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex))
        var item = filteredItems[idx]
        if (mode === "apps" && item.entry) {
            item.entry.execute()
            open = false
        } else if (mode === "dmenu") {
            var tab = dmenuTabs[dmenuTabIdx]
            writeDmenuResult({
                action: actionName || "select",
                tab: tab ? tab.id : "default",
                index: item.origIndex,
                info: item.info,
                label: item.label
            })
            open = false
        }
    }

    function cycleTab(dir) {
        if (mode === "dmenu" && dmenuTabs.length > 1) {
            dmenuTabIdx = (dmenuTabIdx + dir + dmenuTabs.length) % dmenuTabs.length
            selectedIndex = 0
        }
    }

    PanelWindow {
        id: win
        visible: launcherScope.open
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
            onClicked: launcherScope.closeModal()
        }

        GlassSurface {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 140
            width: launcherScope.cardWidth
            height: launcherScope.cardHeight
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
                spacing: launcherScope.isRow ? 8 : 12

                // Search bar (visually collapsed in row preset, kept active for keyboard nav)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: launcherScope.isRow ? 0 : 42
                    Layout.maximumHeight: launcherScope.isRow ? 0 : 42
                    opacity: launcherScope.isRow ? 0 : 1
                    clip: true
                    radius: Theme.radiusPill
                    color: Theme.bgElevated

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeIcon
                            color: Theme.cyan
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: Theme.textPrimary
                            text: launcherScope.query
                            onTextChanged: {
                                launcherScope.query = text
                                launcherScope.selectedIndex = 0
                            }
                            Keys.onEscapePressed: launcherScope.closeModal()
                            Keys.onReturnPressed: launcherScope.activateItem("select")
                            Keys.onUpPressed: {
                                var step = launcherScope.isTiles ? launcherScope.tileColumns : 1
                                launcherScope.selectedIndex = Math.max(0, launcherScope.selectedIndex - step)
                            }
                            Keys.onDownPressed: {
                                var step = launcherScope.isTiles ? launcherScope.tileColumns : 1
                                launcherScope.selectedIndex = Math.min(Math.max(0, launcherScope.filteredItems.length - 1), launcherScope.selectedIndex + step)
                            }
                            Keys.onLeftPressed: (ev) => {
                                if (launcherScope.isTiles && (launcherScope.isRow || searchInput.cursorPosition === 0)) {
                                    launcherScope.selectedIndex = Math.max(0, launcherScope.selectedIndex - 1)
                                    ev.accepted = true
                                }
                            }
                            Keys.onRightPressed: (ev) => {
                                if (launcherScope.isTiles && (launcherScope.isRow || searchInput.cursorPosition === searchInput.text.length)) {
                                    launcherScope.selectedIndex = Math.min(Math.max(0, launcherScope.filteredItems.length - 1), launcherScope.selectedIndex + 1)
                                    ev.accepted = true
                                }
                            }
                            Keys.onTabPressed: {
                                if (launcherScope.isRow && launcherScope.dmenuTabs.length <= 1) {
                                    launcherScope.selectedIndex = (launcherScope.selectedIndex + 1) % Math.max(1, launcherScope.filteredItems.length)
                                } else {
                                    launcherScope.cycleTab(1)
                                }
                            }
                            Keys.onBacktabPressed: {
                                if (launcherScope.isRow && launcherScope.dmenuTabs.length <= 1) {
                                    var len = Math.max(1, launcherScope.filteredItems.length)
                                    launcherScope.selectedIndex = (launcherScope.selectedIndex - 1 + len) % len
                                } else {
                                    launcherScope.cycleTab(-1)
                                }
                            }
                            Keys.onPressed: (ev) => {
                                if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_D && launcherScope.mode === "dmenu") {
                                    launcherScope.activateItem("delete")
                                    ev.accepted = true
                                } else if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_G && launcherScope.mode === "dmenu") {
                                    launcherScope.activateItem("gh")
                                    ev.accepted = true
                                }
                            }

                            Text {
                                anchors.fill: parent
                                text: launcherScope.mode === "dmenu" ? (launcherScope.dmenuPrompt + "...") : "Search apps..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                color: Theme.textMuted
                                visible: parent.text.length === 0
                            }
                        }
                    }
                }

                // Results list
                ListView {
                    id: resultsList
                    visible: !(launcherScope.mode === "dmenu" && (launcherScope.dmenuPreset === "input" || launcherScope.isTiles))
                    Layout.fillWidth: true
                    Layout.maximumWidth: parent.width
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: launcherScope.filteredItems
                    currentIndex: launcherScope.selectedIndex

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === launcherScope.selectedIndex
                        width: resultsList.width
                        implicitHeight: 36
                        radius: Theme.radiusPill
                        color: isSel ? Theme.bgHover : (itemMouse.containsMouse ? Theme.bgElevated : "transparent")
                        border.width: isSel ? 1 : 0
                        border.color: Theme.cyan

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Image {
                                visible: modelData.icon !== ""
                                source: modelData.icon ? ("image://icon/" + modelData.icon) : ""
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                Layout.maximumWidth: 20
                                Layout.maximumHeight: 20
                                sourceSize: Qt.size(20, 20)
                                fillMode: Image.PreserveAspectFit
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
                                visible: modelData.sublabel !== ""
                                text: modelData.sublabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: launcherScope.selectedIndex = index
                            onClicked: {
                                launcherScope.selectedIndex = index
                                launcherScope.activateItem("select")
                            }
                        }
                    }
                }

                // Tiled grid view
                GridView {
                    id: tilesGrid
                    visible: launcherScope.isTiles
                    Layout.fillWidth: true
                    Layout.maximumWidth: parent.width
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: Math.floor(width / launcherScope.tileColumns)
                    cellHeight: launcherScope.isRow ? 116 : 106
                    model: launcherScope.filteredItems
                    currentIndex: launcherScope.selectedIndex

                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === launcherScope.selectedIndex
                        width: tilesGrid.cellWidth
                        height: tilesGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: Theme.radiusPill
                            color: isSel ? Theme.bgHover : (tileMouse.containsMouse ? Theme.bgElevated : Theme.bgPill)
                            border.width: isSel ? 1.5 : 1
                            border.color: isSel ? (modelData.accent || Theme.cyan) : Theme.borderSubtle
                            scale: (launcherScope.isRow && isSel) ? 1.04 : 1.0

                            Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.35 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - 14
                                spacing: launcherScope.isRow ? 10 : 8

                                Text {
                                    visible: (modelData.glyph || "") !== ""
                                    text: modelData.glyph || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: launcherScope.isRow ? 34 : 30
                                    color: modelData.accent || Theme.cyan
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Image {
                                    visible: (modelData.glyph || "") === "" && (modelData.icon || "") !== ""
                                    source: modelData.icon ? ("image://icon/" + modelData.icon) : ""
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    sourceSize: Qt.size(28, 28)
                                    fillMode: Image.PreserveAspectFit
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeBar
                                    font.bold: isSel
                                    color: isSel ? Theme.textPrimary : Theme.textMuted
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.maximumWidth: parent.width
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcherScope.selectedIndex = index
                                onClicked: {
                                    launcherScope.selectedIndex = index
                                    launcherScope.activateItem("select")
                                }
                            }
                        }
                    }
                }

                // Footer: Tabs + hint
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: (launcherScope.mode === "dmenu" && launcherScope.dmenuTabs.length > 1) ? launcherScope.dmenuTabs : []
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool activeTab: index === launcherScope.dmenuTabIdx
                            implicitWidth: tabLbl.implicitWidth + 18
                            implicitHeight: 26
                            radius: Theme.radiusPill
                            color: activeTab ? Theme.cyan : Theme.bgElevated

                            Text {
                                id: tabLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: activeTab
                                color: activeTab ? "#0e141b" : Theme.textMuted
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    launcherScope.dmenuTabIdx = index
                                    launcherScope.selectedIndex = 0
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: launcherScope.mode === "dmenu" && launcherScope.dmenuMessage !== ""
                            ? launcherScope.dmenuMessage
                            : (launcherScope.isTiles
                                ? "Arrows: navigate · Enter: open · Esc: close"
                                : ((launcherScope.mode === "dmenu" && launcherScope.dmenuPreset === "compact")
                                    ? "Enter · Esc"
                                    : ((launcherScope.mode === "dmenu" && launcherScope.dmenuTabs.length > 1)
                                        ? "Tab: switch · Enter: open · Esc: close"
                                        : "Enter: open · Esc: close")))
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
