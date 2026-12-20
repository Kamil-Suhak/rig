import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../components"
import ".."

PanelWindow {
    id: root
    property bool open: false
    readonly property bool cardHovered: cardHover.hovered
    signal dismissed()

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var today: new Date()

    function resetToday() {
        var now = new Date()
        viewYear = now.getFullYear()
        viewMonth = now.getMonth()
    }

    function stepMonth(delta) {
        var m = viewMonth + delta
        if (m < 0) {
            viewMonth = 11
            viewYear -= 1
        } else if (m > 11) {
            viewMonth = 0
            viewYear += 1
        } else {
            viewMonth = m
        }
    }

    readonly property var calendarCells: {
        var first = new Date(viewYear, viewMonth, 1)
        var startDow = (first.getDay() + 6) % 7 // Monday = 0
        var daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate()
        var prevDays = new Date(viewYear, viewMonth, 0).getDate()
        var cells = []
        for (var i = startDow - 1; i >= 0; i--) {
            cells.push({ day: prevDays - i, inMonth: false, isToday: false })
        }
        for (var d = 1; d <= daysInMonth; d++) {
            var isT = (d === today.getDate() && viewMonth === today.getMonth() && viewYear === today.getFullYear())
            cells.push({ day: d, inMonth: true, isToday: isT })
        }
        while (cells.length % 7 !== 0) {
            cells.push({ day: cells.length - startDow - daysInMonth + 1, inMonth: false, isToday: false })
        }
        return cells
    }

    visible: open
    screen: Hyprland.focusedMonitor
        ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
        : Quickshell.screens[0]

    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: 44
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true
    color: "transparent"

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()
    }

    GlassSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 4
        width: 310
        height: calCol.implicitHeight + 28
        auroraBorder: true
        radius: Theme.radiusIsland

        HoverHandler {
            id: cardHover
        }

        MouseArea {
            anchors.fill: parent
            onClicked: (mouse) => { mouse.accepted = true }
        }

        ColumnLayout {
            id: calCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10
            focus: true
            Keys.onEscapePressed: root.dismissed()

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰅁"
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    color: Theme.cyan
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepMonth(-1)
                    }
                }
                Text {
                    text: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.textPrimary
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resetToday()
                    }
                }
                Text {
                    text: "󰅂"
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    color: Theme.cyan
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepMonth(1)
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 4
                rowSpacing: 4

                Repeater {
                    model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.cyan
                    }
                }

                Repeater {
                    model: root.calendarCells
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 6
                        color: modelData.isToday ? Theme.cyan : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: modelData.isToday
                            color: modelData.isToday ? Theme.bgDeep : (modelData.inMonth ? Theme.textPrimary : Theme.textMuted)
                            opacity: modelData.inMonth ? 1.0 : 0.45
                        }
                    }
                }
            }
        }
    }
}
