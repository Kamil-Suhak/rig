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

    visible: open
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
    focusable: true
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

        Behavior on width { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }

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
