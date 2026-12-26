pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Live-watched JSON outside ~/.config/quickshell/ so theme switches update
    // colors in place without triggering a full shell hot-reload (which flashes
    // and recreates the lockscreen surface).
    FileView {
        id: themeFile
        path: Quickshell.env("HOME") + "/code/projects/rig/configs/theme/quickshell-theme.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: tokens
            property string bgDeep: "#0e141b"
            property string bgGlass: "#c70e141b"
            property string bgElevated: "#e0182230"
            property string bgPill: "#66182230"
            property string bgHover: "#2633ccff"
            property string bgHoverSubtle: "#1433ccff"
            property string borderSubtle: "#8c2b3b4e"
            property string borderHighlight: "#26d8e2ec"
            property string divider: "#1f2b3b4e"

            property string auroraStart: "#33ccff"
            property string auroraEnd: "#00ff99"

            property string textPrimary: "#d8e2ec"
            property string textMuted: "#6c7d91"

            property string cyan: "#33ccff"
            property string mint: "#00ff99"
            property string amber: "#e5c07b"
            property string coral: "#f7768e"
            property string violet: "#a78bfa"

            property string lockBgTop: "#0a0f14"
            property string lockBgBot: "#121c26"
            property string lockViolet: "#5c45a8"
            property string lockBlue: "#266eb3"
            property string lockCyan: "#33b3db"
            property string lockMint: "#1ac794"

            property string cyanTintBg: "#2033ccff"
            property string cyanTintBorder: "#5533ccff"
            property string violetTintBg: "#22a78bfa"
            property string violetTintBorder: "#55a78bfa"
            property string amberTintBg: "#1ae5c07b"
            property string amberTintBorder: "#44e5c07b"
            property string amberPillBg: "#26e5c07b"
            property string coralTintBg: "#26f7768e"
            property string coralPillBg: "#2ef7768e"

            property int radiusIsland: 10
            property int radiusPill: 8
        }
    }

    readonly property color bgDeep: tokens.bgDeep
    readonly property color bgGlass: tokens.bgGlass
    readonly property color bgElevated: tokens.bgElevated
    readonly property color bgPill: tokens.bgPill
    readonly property color bgHover: tokens.bgHover
    readonly property color bgHoverSubtle: tokens.bgHoverSubtle
    readonly property color borderSubtle: tokens.borderSubtle
    readonly property color borderHighlight: tokens.borderHighlight
    readonly property color divider: tokens.divider

    readonly property color auroraStart: tokens.auroraStart
    readonly property color auroraEnd: tokens.auroraEnd

    readonly property color textPrimary: tokens.textPrimary
    readonly property color textMuted: tokens.textMuted

    readonly property color cyan: tokens.cyan
    readonly property color mint: tokens.mint
    readonly property color amber: tokens.amber
    readonly property color coral: tokens.coral
    readonly property color violet: tokens.violet

    readonly property color lockBgTop: tokens.lockBgTop
    readonly property color lockBgBot: tokens.lockBgBot
    readonly property color lockViolet: tokens.lockViolet
    readonly property color lockBlue: tokens.lockBlue
    readonly property color lockCyan: tokens.lockCyan
    readonly property color lockMint: tokens.lockMint

    readonly property color cyanTintBg: tokens.cyanTintBg
    readonly property color cyanTintBorder: tokens.cyanTintBorder
    readonly property color violetTintBg: tokens.violetTintBg
    readonly property color violetTintBorder: tokens.violetTintBorder
    readonly property color amberTintBg: tokens.amberTintBg
    readonly property color amberTintBorder: tokens.amberTintBorder
    readonly property color amberPillBg: tokens.amberPillBg
    readonly property color coralTintBg: tokens.coralTintBg
    readonly property color coralPillBg: tokens.coralPillBg

    function accent(name) {
        switch (name) {
            case "mint": return mint
            case "amber": return amber
            case "coral": return coral
            case "violet": return violet
            case "cyan": return cyan
            default: return name || cyan
        }
    }

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSizeBar: 13
    readonly property int fontSizeIcon: 16
    readonly property int fontSizeSmall: 12

    readonly property int radiusIsland: tokens.radiusIsland
    readonly property int radiusPill: tokens.radiusPill

    readonly property int animFast: 140
    readonly property int animSpring: 240
}
