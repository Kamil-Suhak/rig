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
