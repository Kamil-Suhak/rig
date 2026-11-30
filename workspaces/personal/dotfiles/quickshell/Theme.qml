pragma Singleton
import QtQuick

QtObject {
    // Aurora Slate palette (Atom One Dark + Tokyo Night + Solarized midnight + Hyprland border gradient)
    readonly property color bgGlass: "#c70e141b"
    readonly property color bgElevated: "#e0182230"
    readonly property color bgPill: "#66182230"
    readonly property color bgHover: "#2633ccff"
    readonly property color borderSubtle: "#8c2b3b4e"
    readonly property color borderHighlight: "#26d8e2ec"

    readonly property color auroraStart: "#33ccff"
    readonly property color auroraEnd: "#00ff99"

    readonly property color textPrimary: "#d8e2ec"
    readonly property color textMuted: "#6c7d91"

    readonly property color cyan: "#33ccff"
    readonly property color mint: "#00ff99"
    readonly property color amber: "#e5c07b"
    readonly property color coral: "#f7768e"
    readonly property color violet: "#bb9af7"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSizeBar: 13
    readonly property int fontSizeIcon: 16
    readonly property int fontSizeSmall: 12

    readonly property int radiusIsland: 12
    readonly property int radiusPill: 8

    readonly property int animFast: 140
    readonly property int animSpring: 240
}
