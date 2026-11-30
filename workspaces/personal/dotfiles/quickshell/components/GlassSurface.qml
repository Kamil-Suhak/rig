import QtQuick
import Qt5Compat.GraphicalEffects
import ".."

Item {
    id: root
    property bool auroraBorder: false
    property int radius: Theme.radiusIsland
    property color fillColor: Theme.bgGlass
    property int borderWidth: auroraBorder ? 2 : 1
    default property alias content: body.data

    implicitWidth: body.implicitWidth
    implicitHeight: body.implicitHeight

    // Base frosted glass container
    Rectangle {
        id: surface
        anchors.fill: parent
        radius: root.radius
        color: root.fillColor
        border.width: root.auroraBorder ? 0 : root.borderWidth
        border.color: Theme.borderSubtle

        Behavior on color {
            ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }
    }

    // Subtle top inner highlight
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: Theme.borderHighlight
        visible: !root.auroraBorder
    }

    // 45-degree Aurora gradient border when active
    Item {
        id: auroraFrame
        anchors.fill: parent
        visible: root.auroraBorder
        opacity: root.auroraBorder ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

        LinearGradient {
            id: gradFill
            anchors.fill: parent
            start: Qt.point(0, 0)
            end: Qt.point(width, height)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.auroraStart }
                GradientStop { position: 1.0; color: Theme.auroraEnd }
            }
            visible: false
        }

        Rectangle {
            id: borderMask
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.width: root.borderWidth
            border.color: "#ffffff"
            visible: false
        }

        OpacityMask {
            anchors.fill: parent
            source: gradFill
            maskSource: borderMask
        }
    }

    Item {
        id: body
        anchors.fill: parent
    }
}
