import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock
    readonly property var det: dock.detectedInfo

    anchors.fill: parent
    anchors.margins: 14
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            visible: !!(det && det.swatch)
            width: 28
            height: 28
            radius: Theme.radiusPill
            color: (det && det.swatch) ? det.swatch : "transparent"
            border.width: 1
            border.color: Theme.borderHighlight
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: det ? (det.title || "") : ""
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                visible: !!(det && det.subtitle)
                text: det ? (det.subtitle || "") : ""
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: (det && det.type === "jwt") ? Theme.accent(det.accent || "violet") : Theme.textMuted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Rectangle {
            implicitWidth: cpLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: cpMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            border.width: 1
            border.color: Theme.mint

            Text {
                id: cpLbl
                anchors.centerIn: parent
                text: dock.calcCopied ? "Copied!" : "Copy"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.mint
            }
            MouseArea {
                id: cpMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.activateItem("select")
            }
        }
    }

    Flickable {
        visible: !!(det && det.body && det.body !== "")
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: detBodyText.implicitHeight
        clip: true

        Text {
            id: detBodyText
            width: parent.width
            wrapMode: Text.Wrap
            text: det ? (det.body || "") : ""
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textPrimary
        }
    }
}
