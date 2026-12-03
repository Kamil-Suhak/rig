import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock

    anchors.fill: parent
    anchors.margins: 10
    spacing: 8

    // brief tabs header
    RowLayout {
        visible: dock.activeMode === "brief"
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
                readonly property bool active: dock.briefSource === modelData.id
                implicitWidth: brTabLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: active ? Theme.mint : Theme.bgElevated
                Text {
                    id: brTabLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: active
                    color: active ? "#0e141b" : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.briefSource = modelData.id
                        dock.selectedIndex = 0
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: dock.briefLoading ? "Refreshing..." : "Tab: source · Enter: open"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textMuted
        }

        Rectangle {
            implicitWidth: brRefLbl.implicitWidth + 12
            implicitHeight: 24
            radius: Theme.radiusPill
            color: brRefMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            Text {
                id: brRefLbl
                anchors.centerIn: parent
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.cyan
            }
            MouseArea {
                id: brRefMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.refreshBrief(true)
            }
        }
    }

    // agy | ask tabs header
    RowLayout {
        visible: dock.activeMode === "agy"
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [{ idx: 0, label: "agy" }, { idx: 1, label: "ask" }]
            delegate: Rectangle {
                required property var modelData
                readonly property bool active: dock.agyTabIdx === modelData.idx
                implicitWidth: agTabLbl.implicitWidth + 16
                implicitHeight: 24
                radius: Theme.radiusPill
                color: active ? Theme.cyan : Theme.bgElevated

                Text {
                    id: agTabLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: active
                    color: active ? "#0e141b" : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.agyTabIdx = modelData.idx
                        dock.selectedIndex = 0
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: "Tab: switch · Enter: open · Alt+D: delete"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textMuted
        }
    }

    // /agy quota usage strip (async, non-blocking)
    Rectangle {
        id: agyQuotaStrip
        visible: dock.activeMode === "agy"
        Layout.fillWidth: true
        implicitHeight: 28
        radius: 6
        color: Theme.bgElevated

        readonly property var u: dock.agyUsage
        readonly property int weeklyPct: u && u.weeklyPct !== null ? u.weeklyPct : 100
        readonly property int fiveHPct: u && u.fiveHPct !== null ? u.fiveHPct : 100
        readonly property color weeklyColor: weeklyPct < 20 ? Theme.coral : (weeklyPct < 50 ? Theme.amber : Theme.mint)
        readonly property color fiveHColor: fiveHPct < 20 ? Theme.coral : (fiveHPct < 50 ? Theme.amber : Theme.cyan)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Text {
                text: "Gemini"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: Theme.textPrimary
            }

            Text {
                visible: dock.agyUsage === null
                text: dock.agyUsageLoading ? "checking quota..." : (dock.agyUsageError || "—")
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted

                SequentialAnimation on opacity {
                    running: dock.activeMode === "agy" && dock.agyUsageLoading && dock.agyUsage === null
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.4; to: 1.0; duration: 700 }
                    NumberAnimation { from: 1.0; to: 0.4; duration: 700 }
                }
            }

            // Weekly quota bar + daily budget (expands to fill horizontal space)
            RowLayout {
                visible: dock.agyUsage !== null && dock.agyUsage.weeklyPct !== null
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "wk"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 80
                    implicitHeight: 6
                    radius: 3
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Rectangle {
                        height: parent.height
                        width: Math.max(0, Math.min(parent.width, parent.width * (agyQuotaStrip.weeklyPct / 100)))
                        radius: 3
                        color: agyQuotaStrip.weeklyColor
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    text: agyQuotaStrip.weeklyPct + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: agyQuotaStrip.weeklyColor
                }

                Text {
                    visible: dock.agyUsage !== null && dock.agyUsage.perDayPct !== null
                    text: dock.agyUsage && dock.agyUsage.perDayPct !== null
                        ? ("· ~" + dock.agyUsage.perDayPct + "%/d (" + dock.agyUsage.daysLeft + "d)")
                        : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }

            Rectangle {
                visible: dock.agyUsage !== null && dock.agyUsage.weeklyPct !== null && dock.agyUsage.fiveHPct !== null
                implicitWidth: 1
                implicitHeight: 12
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            // Smaller 5h rolling quota bar
            RowLayout {
                visible: dock.agyUsage !== null && dock.agyUsage.fiveHPct !== null
                spacing: 5

                Text {
                    text: "5h"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.textMuted
                }

                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 4
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Rectangle {
                        height: parent.height
                        width: Math.max(0, Math.min(parent.width, parent.width * (agyQuotaStrip.fiveHPct / 100)))
                        radius: 2
                        color: agyQuotaStrip.fiveHColor
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    text: agyQuotaStrip.fiveHPct + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: agyQuotaStrip.fiveHColor
                }
            }

            Text {
                visible: dock.agyUsageLoading && dock.agyUsage !== null
                text: "updating..."
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textMuted

                SequentialAnimation on opacity {
                    running: dock.activeMode === "agy" && dock.agyUsageLoading && dock.agyUsage !== null
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.35; to: 0.9; duration: 700 }
                    NumberAnimation { from: 0.9; to: 0.35; duration: 700 }
                }
            }
        }
    }

    // /n unified note hint
    RowLayout {
        visible: dock.activeMode === "note"
        Layout.fillWidth: true
        Text {
            text: "Type to filter raw/ notes · Ctrl+Enter to append text to raw/inbox.md"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textMuted
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    Text {
        visible: dock.items.length === 0
        text: "No matching results"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.textMuted
        Layout.margins: 6
    }

    ListView {
        id: dockList
        visible: dock.items.length > 0
        Layout.fillWidth: true
        Layout.maximumWidth: parent.width
        Layout.fillHeight: true
        clip: true
        spacing: 4
        model: dock.usesListPanel ? dock.items : []
        currentIndex: dock.selectedIndex

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isSel: index === dock.selectedIndex
            width: dockList.width
            implicitHeight: (modelData.thumb || "") !== "" ? 42 : 34
            radius: Theme.radiusPill
            color: isSel ? Theme.bgHover : (rowMouse.containsMouse ? Theme.bgElevated : "transparent")
            border.width: isSel ? 1 : 0
            border.color: Theme.cyan

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                Image {
                    visible: (modelData.thumb || "") !== ""
                    source: modelData.thumb || ""
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Image {
                    visible: (modelData.thumb || "") === "" && (modelData.icon || "") !== ""
                    source: modelData.icon ? ("image://icon/" + modelData.icon) : ""
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    sourceSize: Qt.size(20, 20)
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    visible: (modelData.thumb || "") === "" && (modelData.icon || "") === "" && (modelData.glyph || "") !== ""
                    text: modelData.glyph || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: modelData.accent || Theme.cyan
                }

                Text {
                    text: modelData.label || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeBar
                    color: isSel ? Theme.textPrimary : Theme.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: (modelData.sublabel || "") !== ""
                    text: modelData.sublabel || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: dock.selectedIndex = index
                onClicked: {
                    dock.selectedIndex = index
                    dock.activateItem("select")
                }
            }
        }
    }
}
