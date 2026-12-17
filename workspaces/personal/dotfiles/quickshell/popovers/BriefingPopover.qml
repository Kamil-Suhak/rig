import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../components"
import ".."

PanelWindow {
    id: root
    readonly property string homeDir: Quickshell.env("HOME")
    property bool open: false
    signal dismissed()
    signal toggleRequested()

    property string activeSource: "all"
    property var feedItems: []
    property bool loading: false

    IpcHandler {
        target: "briefing"
        function toggle(): void { root.toggleRequested() }
    }

    onOpenChanged: {
        if (open) {
            if (feedItems.length === 0) refresh(false)
            focusCatcher.forceActiveFocus()
        }
    }

    function refresh(force) {
        if (loading) return
        loading = true
        fetchProc.command = ["python3", root.homeDir + "/code/projects/rig/configs/bin/briefing-fetch"].concat(force ? ["--force"] : [])
        fetchProc.running = true
    }

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    var parsed = JSON.parse(this.text)
                    root.feedItems = parsed.items || []
                } catch (e) {}
            }
        }
    }

    readonly property var visibleItems: {
        if (activeSource === "all") return feedItems
        var out = []
        for (var i = 0; i < feedItems.length; i++) {
            if (feedItems[i].sourceId === activeSource) out.push(feedItems[i])
        }
        return out
    }

    function cycleSource(dir) {
        var order = ["all", "arch", "deepmind", "poe2"]
        var idx = order.indexOf(activeSource)
        if (idx < 0) idx = 0
        activeSource = order[(idx + dir + order.length) % order.length]
    }

    visible: open || briefCard.opacity > 0.01
    screen: Hyprland.focusedMonitor
        ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
        : Quickshell.screens[0]

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: open
    color: "#78090d12"

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()
    }

    GlassSurface {
        id: briefCard
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 840)
        height: Math.min(parent.height - 120, 620)
        clip: true
        auroraBorder: true
        radius: Theme.radiusIsland

        opacity: root.open ? 1.0 : 0.0
        scale: root.open ? 1.0 : 0.96
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: (mouse) => { mouse.accepted = true }
        }

        ColumnLayout {
            id: focusCatcher
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            focus: true
            Keys.onEscapePressed: root.dismissed()
            Keys.onTabPressed: root.cycleSource(1)
            Keys.onBacktabPressed: root.cycleSource(-1)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰖟  Briefing"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.cyan
                    Layout.fillWidth: true
                }
                Text {
                    text: root.loading ? "Syncing..." : "󰑐 Refresh"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.mint
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refresh(true)
                    }
                }
            }

            // Source filter chips
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "all", label: "All" },
                        { id: "arch", label: "Arch" },
                        { id: "deepmind", label: "DeepMind" },
                        { id: "poe2", label: "PoE 2" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: root.activeSource === modelData.id
                        implicitWidth: chipLbl.implicitWidth + 16
                        implicitHeight: 24
                        radius: Theme.radiusPill
                        color: sel ? Theme.cyan : Theme.bgElevated
                        Text {
                            id: chipLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: sel
                            color: sel ? "#0e141b" : Theme.textMuted
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeSource = modelData.id
                        }
                    }
                }
            }

            ListView {
                id: feedList
                Layout.fillWidth: true
                Layout.maximumWidth: parent.width
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: root.visibleItems

                delegate: Rectangle {
                    required property var modelData
                    width: feedList.width
                    implicitHeight: itemCol.implicitHeight + 16
                    radius: Theme.radiusPill
                    color: bMouse.containsMouse ? Theme.bgHover : Theme.bgElevated

                    ColumnLayout {
                        id: itemCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: modelData.sourceLabel
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: modelData.sourceId === "arch" ? Theme.cyan : (modelData.sourceId === "deepmind" ? Theme.mint : Theme.amber)
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.date || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            text: modelData.title
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textPrimary
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        id: bMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Qt.createQmlObject(
                                'import Quickshell.Io; Process { command: ["xdg-open", ' + JSON.stringify(modelData.url) + ']; running: true }',
                                root,
                                "openFeedUrl"
                            )
                        }
                    }
                }
            }
        }
    }
}
