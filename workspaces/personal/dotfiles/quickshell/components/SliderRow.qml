import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import ".."

Item {
    id: root
    property string icon: ""
    property string label: ""
    property real value: 0.0
    property real maxValue: 1.0
    property bool muted: false
    signal moved(real newValue)
    signal iconClicked()

    implicitHeight: 34
    implicitWidth: 240

    RowLayout {
        anchors.fill: parent
        spacing: 10

        Text {
            text: root.icon
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeIcon
            color: root.muted ? Theme.textMuted : Theme.cyan
            Layout.preferredWidth: 22
            horizontalAlignment: Text.AlignHCenter

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.iconClicked()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                visible: root.label !== ""
                Text {
                    text: root.label
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(root.value * 100) + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }
            }

            Item {
                id: trackArea
                Layout.fillWidth: true
                implicitHeight: 14

                Rectangle {
                    id: trackBg
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Theme.bgElevated
                }

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, Math.min(1, root.value / root.maxValue)) * trackBg.width
                    height: 6
                    clip: true

                    Behavior on width {
                        NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
                    }

                    LinearGradient {
                        width: trackBg.width
                        height: 6
                        start: Qt.point(0, 0)
                        end: Qt.point(width, 0)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: root.muted ? Theme.textMuted : Theme.auroraStart }
                            GradientStop { position: 1.0; color: root.muted ? Theme.textMuted : Theme.auroraEnd }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function updateAt(xPos) {
                        var ratio = Math.max(0, Math.min(1, xPos / width))
                        root.moved(ratio * root.maxValue)
                    }
                    onPressed: (mouse) => updateAt(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) updateAt(mouse.x) }
                    onWheel: (wheel) => {
                        var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                        root.moved(Math.max(0, Math.min(root.maxValue, root.value + delta)))
                    }
                }
            }
        }
    }
}
