import QtQuick
import QtQuick.Layouts
import ".."

GridView {
    id: vsGrid
    required property var dock

    anchors.fill: parent
    anchors.margins: 10
    clip: true
    cellWidth: Math.floor(width / dock.tileColumns)
    cellHeight: 98
    model: dock.activeMode === "vs" ? dock.items : []
    currentIndex: dock.selectedIndex

    delegate: Item {
        required property var modelData
        required property int index
        readonly property bool isSel: index === dock.selectedIndex
        width: vsGrid.cellWidth
        height: vsGrid.cellHeight

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radiusPill
            color: isSel ? Theme.bgHover : (vsMouse.containsMouse ? Theme.bgElevated : Theme.bgPill)
            border.width: 1
            border.color: isSel ? (modelData.accent || Theme.cyan) : Theme.borderSubtle

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 12
                spacing: 6

                Text {
                    text: modelData.glyph || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 28
                    color: modelData.accent || Theme.cyan
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: modelData.label || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeBar
                    font.bold: isSel
                    color: isSel ? Theme.textPrimary : Theme.textMuted
                    Layout.alignment: Qt.AlignHCenter
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: vsMouse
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
