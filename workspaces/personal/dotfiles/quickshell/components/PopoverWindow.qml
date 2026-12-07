import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

PanelWindow {
    id: root
    property bool open: false
    property int panelWidth: 340
    property int panelHeight: 380
    property int topMargin: 48
    property int rightMargin: 10
    readonly property bool cardHovered: cardHover.hovered
    default property alias content: innerContainer.data
    signal dismissed()

    visible: open || card.opacity > 0.01
    screen: Hyprland.focusedMonitor
        ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
        : Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: 44
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: open
    color: "transparent"

    // Click anywhere outside card to dismiss (never assign root.open = false; emit dismissed() instead)
    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()
    }

    GlassSurface {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Math.max(4, root.topMargin - 44)
        anchors.rightMargin: root.rightMargin
        width: root.panelWidth
        height: root.panelHeight
        auroraBorder: true
        radius: Theme.radiusIsland

        HoverHandler {
            id: cardHover
        }

        opacity: root.open ? 1.0 : 0.0
        scale: root.open ? 1.0 : 0.96
        transformOrigin: Item.TopRight

        Behavior on anchors.rightMargin { SpringAnimation { spring: 4.5; damping: 0.34; epsilon: 0.5 } }
        Behavior on width { SpringAnimation { spring: 4.5; damping: 0.34; epsilon: 0.5 } }
        Behavior on height { SpringAnimation { spring: 4.5; damping: 0.34; epsilon: 0.5 } }
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.36; epsilon: 0.005 } }

        MouseArea {
            anchors.fill: parent
            onClicked: (mouse) => { mouse.accepted = true }
        }

        Item {
            id: innerContainer
            anchors.fill: parent
            anchors.margins: 14
            focus: true
            Keys.onEscapePressed: root.dismissed()
        }
    }
}
