import QtQuick
import QtQuick.Layouts
import Quickshell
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
                    color: active ? Theme.bgDeep : Theme.textMuted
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
            text: dock.briefLoading ? "Refreshing..." : ""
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

    // /clipboard tabs header (Images | Text)
    RowLayout {
        visible: dock.activeMode === "cb"
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [{ idx: 0, label: "Images" }, { idx: 1, label: "Text" }]
            delegate: Rectangle {
                required property var modelData
                readonly property bool active: dock.cbTabIdx === modelData.idx
                implicitWidth: cbTabLbl.implicitWidth + 16
                implicitHeight: 24
                radius: Theme.radiusPill
                color: active ? Theme.mint : Theme.bgElevated

                Text {
                    id: cbTabLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: active
                    color: active ? Theme.bgDeep : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.cbTabIdx = modelData.idx
                        dock.selectedIndex = 0
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: dock.cbTabIdx === 0
            text: "c image · C path · Tab switch"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.textMuted
        }
        Text {
            visible: dock.cbTabIdx === 1
            text: "Enter copy · Tab switch"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.textMuted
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
                    color: active ? Theme.bgDeep : Theme.textMuted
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

        // Subtle agy-update -c version check (click to update if available, or re-check)
        Rectangle {
            visible: dock.agyUpdateLoading || dock.agyUpdateText !== ""
            implicitWidth: updRow.implicitWidth + 12
            implicitHeight: 24
            radius: Theme.radiusPill
            color: updMouse.containsMouse
                ? Theme.bgHover
                : (dock.agyUpdateAvailable ? Qt.rgba(0.20, 0.80, 1.0, 0.12) : "transparent")

            Row {
                id: updRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    id: updSpin
                    visible: dock.agyUpdateLoading
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰑐"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.cyan

                    RotationAnimation on rotation {
                        running: dock.agyUpdateLoading
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 900
                    }
                }

                Text {
                    id: updLbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: dock.agyUpdateLoading && dock.agyUpdateText === ""
                        ? "checking..."
                        : (dock.agyUpdateAvailable ? ("↑ " + dock.agyUpdateText) : dock.agyUpdateText)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: dock.agyUpdateAvailable ? Theme.cyan : Theme.textMuted
                    opacity: dock.agyUpdateLoading ? 0.65 : 1.0
                }
            }

            MouseArea {
                id: updMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (dock.agyUpdateAvailable) {
                        dock.agyUpdateAvailable = false
                        dock.agyUpdateText = ""
                        dock.spawnCmd(["ghostty", "-e", "/bin/sh", "-c", "\"$1\"; printf '\\n[Press Enter to close] '; read -r _", "sh", Quickshell.env("HOME") + "/.local/bin/agy-update"])
                        dock.closeDock()
                    } else {
                        dock.refreshAgyUpdate()
                    }
                }
            }
        }

        // Remote-control daemon status pill (click to restart)
        Rectangle {
            id: rcPill
            readonly property string st: dock.agyRcStatus || ""
            readonly property color dotColor: st === "active"
                ? Theme.mint
                : (st === "activating" || st === "restarting" || dock.agyRcLoading ? Theme.amber : Theme.coral)

            implicitWidth: rcRow.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: rcMouse.containsMouse ? Theme.bgHover : Theme.bgElevated

            RowLayout {
                id: rcRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    color: rcPill.dotColor
                }

                Text {
                    text: dock.agyRcLoading && rcPill.st === ""
                        ? "rc: ..."
                        : ("rc: " + (rcPill.st || "unknown"))
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textPrimary
                }
            }

            MouseArea {
                id: rcMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.restartAgyRc()
            }
        }

        Item { Layout.fillWidth: true }
    }

    // /theme header controls (tab switcher + theme actions or wallpaper folders)
    ColumnLayout {
        visible: dock.activeMode === "theme"
        Layout.fillWidth: true
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // Segmented tabs: Themes | Wallpapers (Tab key toggles)
            Repeater {
                model: [{ idx: 0, label: "󰏘 Themes" }, { idx: 1, label: "󰸉 Wallpapers" }]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: dock.themeTabIdx === modelData.idx
                    implicitWidth: tTabLbl.implicitWidth + 14
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: active ? Theme.violet : (tTabMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    Text {
                        id: tTabLbl
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: active
                        color: active ? Theme.bgDeep : Theme.textMuted
                    }
                    MouseArea {
                        id: tTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dock.themeTabIdx = modelData.idx
                            dock.selectedIndex = 0
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Theme-tab actions
            Rectangle {
                visible: dock.themeTabIdx === 0
                readonly property bool on: !!(dock.themeCycle && dock.themeCycle.enabled)
                readonly property int mins: dock.themeCycle && dock.themeCycle.intervalSec ? Math.round(dock.themeCycle.intervalSec / 60) : 60
                implicitWidth: cycleLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: on ? Theme.mint : (cycleMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                Text {
                    id: cycleLbl
                    anchors.centerIn: parent
                    text: parent.on ? ("󰑐 " + parent.mins + "m") : "󰑐 Off"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: parent.on
                    color: parent.on ? Theme.bgDeep : Theme.textMuted
                }
                MouseArea {
                    id: cycleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runThemeAction("toggleCycle", "")
                }
            }

            Rectangle {
                visible: dock.themeTabIdx === 0
                implicitWidth: themeNextLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: themeNextMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: themeNextLbl
                    anchors.centerIn: parent
                    text: "󰒭 Next"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.cyan
                }
                MouseArea {
                    id: themeNextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runThemeAction("next", "")
                }
            }

            Rectangle {
                visible: dock.themeTabIdx === 0
                implicitWidth: guiLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: guiMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: guiLbl
                    anchors.centerIn: parent
                    text: "󰏫 GUI"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.violet
                }
                MouseArea {
                    id: guiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runThemeAction("gui", "")
                }
            }

            // Wallpaper-tab actions
            Rectangle {
                visible: dock.themeTabIdx === 1
                implicitWidth: wpNextLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: wpNextMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: wpNextLbl
                    anchors.centerIn: parent
                    text: "󰒭 Next"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.cyan
                }
                MouseArea {
                    id: wpNextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runWpAction("next", "")
                }
            }

            Rectangle {
                visible: dock.themeTabIdx === 1
                implicitWidth: wpFavLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: wpFavMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: wpFavLbl
                    anchors.centerIn: parent
                    text: dock.wpData.currentFav ? "󰓎" : "󰓒"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: dock.wpData.currentFav ? Theme.amber : Theme.textMuted
                }
                MouseArea {
                    id: wpFavMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runWpAction("fav", "")
                }
            }

            Rectangle {
                visible: dock.themeTabIdx === 1
                implicitWidth: wpPauseLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: wpPauseMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: wpPauseLbl
                    anchors.centerIn: parent
                    text: dock.wpData.paused ? "󰐊" : "󰏤"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: dock.wpData.paused ? Theme.amber : Theme.mint
                }
                MouseArea {
                    id: wpPauseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.runWpAction("toggle", "")
                }
            }
        }

        // Wallpaper folder pills (only on Wallpapers tab)
        RowLayout {
            visible: dock.themeTabIdx === 1
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: dock.wpData.folders || ["all"]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: (dock.wpData.folder || "all") === modelData
                    implicitWidth: wpFldLbl.implicitWidth + 14
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: active ? Theme.violet : Theme.bgElevated
                    Text {
                        id: wpFldLbl
                        anchors.centerIn: parent
                        text: modelData
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: active
                        color: active ? Theme.bgDeep : Theme.textMuted
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dock.runWpAction("setFolder", modelData)
                    }
                }
            }
        }
    }

    // /agy quota usage strip (async, non-blocking; click to refresh)
    Rectangle {
        id: agyQuotaStrip
        visible: dock.activeMode === "agy"
        Layout.fillWidth: true
        implicitHeight: 28
        radius: 6
        color: agyQuotaMouse.containsMouse ? Theme.bgHover : Theme.bgElevated

        MouseArea {
            id: agyQuotaMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dock.refreshAgyUsage()
        }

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
            text: "Ctrl+Enter: save to inbox.md"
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

    // /theme preset list with live gradient swatch bars
    ListView {
        id: themeList
        visible: dock.activeMode === "theme" && dock.themeTabIdx === 0 && dock.items.length > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: dock.activeMode === "theme" && dock.themeTabIdx === 0 ? dock.items : []
        currentIndex: dock.selectedIndex
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isSel: index === dock.selectedIndex
            readonly property bool isActive: !!modelData.isActiveTheme
            width: themeList.width
            height: 48
            radius: Theme.radiusPill
            color: isSel ? Theme.bgHover : Theme.bgElevated
            border.width: isSel || isActive ? 1 : 0
            border.color: isActive ? Theme.mint : Theme.cyan

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 12
                spacing: 12

                // 4-stop gradient swatch bar
                Row {
                    spacing: 0
                    clip: true
                    Repeater {
                        model: modelData.swatches || []
                        delegate: Rectangle {
                            required property var modelData
                            width: 14
                            height: 22
                            color: modelData
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: modelData.label || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: isActive || isSel
                        color: isActive ? Theme.mint : Theme.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: modelData.sublabel || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Text {
                    visible: isActive
                    text: "ACTIVE"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.mint
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: dock.selectedIndex = index
                onClicked: {
                    dock.selectedIndex = index
                    dock.runThemeAction("use", modelData.slug)
                }
            }
        }
    }

    // /theme Wallpapers tab: folder-filtered thumbnail grid
    GridView {
        id: wpGrid
        visible: dock.activeMode === "theme" && dock.themeTabIdx === 1 && dock.items.length > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / 3)
        cellHeight: 112
        model: dock.activeMode === "theme" && dock.themeTabIdx === 1 ? dock.items : []
        currentIndex: dock.selectedIndex
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

        delegate: Item {
            required property var modelData
            required property int index
            width: wpGrid.cellWidth
            height: wpGrid.cellHeight
            readonly property bool isSel: index === dock.selectedIndex

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Theme.radiusPill
                clip: true
                color: Theme.bgElevated
                border.width: isSel || modelData.isCurrent ? 2 : 1
                border.color: isSel ? Theme.cyan : (modelData.isCurrent ? Theme.mint : Theme.borderSubtle)

                Image {
                    anchors.fill: parent
                    source: modelData.thumb || ""
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: (isSel || modelData.isCurrent) ? 1.0 : 0.78
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 24
                    color: Theme.bgGlass

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 4
                        Text {
                            text: modelData.label || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: !!modelData.isFav
                            text: "★"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.amber
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    z: 2
                    radius: parent.radius
                    color: "transparent"
                    border.width: (isSel || modelData.isCurrent) ? 2 : 1
                    border.color: isSel ? Theme.cyan : (modelData.isCurrent ? Theme.mint : Theme.borderSubtle)
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: dock.selectedIndex = index
                    onClicked: (mouse) => {
                        dock.selectedIndex = index
                        if (mouse.button === Qt.RightButton) dock.runWpAction("fav", modelData.wpPath)
                        else dock.runWpAction("set", modelData.wpPath)
                    }
                }
            }
        }
    }

    // /clipboard Images tab: 2-column tiled thumbnail grid
    GridView {
        id: cbGrid
        visible: dock.activeMode === "cb" && dock.cbTabIdx === 0 && dock.items.length > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / 2)
        cellHeight: 260
        model: dock.activeMode === "cb" && dock.cbTabIdx === 0 ? dock.items : []
        currentIndex: dock.selectedIndex
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

        delegate: Item {
            required property var modelData
            required property int index
            width: cbGrid.cellWidth
            height: cbGrid.cellHeight
            readonly property bool isSel: index === dock.selectedIndex

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Theme.radiusPill
                clip: true
                color: Theme.bgElevated
                border.width: isSel ? 2 : 1
                border.color: isSel ? Theme.mint : Theme.borderSubtle

                Image {
                    anchors.fill: parent
                    source: modelData.thumb || ""
                    sourceSize: Qt.size(800, 480)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: isSel ? 1.0 : 0.72
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 22
                    color: Theme.bgGlass

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 4
                        Text {
                            text: modelData.label || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textPrimary
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.sublabel || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    z: 2
                    radius: parent.radius
                    color: "transparent"
                    border.width: isSel ? 2 : 1
                    border.color: isSel ? Theme.mint : Theme.borderSubtle
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: dock.selectedIndex = index
                    onClicked: (mouse) => {
                        dock.selectedIndex = index
                        dock.activateItem(mouse.button === Qt.RightButton ? "copy_path" : "select")
                    }
                }
            }
        }
    }

    ListView {
        id: dockList
        visible: dock.activeMode !== "theme" && !(dock.activeMode === "cb" && dock.cbTabIdx === 0) && dock.items.length > 0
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

                Rectangle {
                    visible: (modelData.shortcutKey || "") !== ""
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 5
                    color: isSel ? Qt.rgba(0.20, 0.80, 1.0, 0.16) : Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                    border.color: isSel ? Qt.rgba(0.20, 0.80, 1.0, 0.45) : Qt.rgba(1, 1, 1, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: modelData.shortcutKey || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: isSel ? Theme.cyan : Theme.textMuted
                    }
                }

                Image {
                    visible: (modelData.thumb || "") !== ""
                    source: modelData.thumb || ""
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Image {
                    id: rowIconImg
                    readonly property string resolvedIcon: (modelData.thumb || "") === "" && (modelData.icon || "") !== ""
                        ? Quickshell.iconPath(modelData.icon, true)
                        : ""
                    visible: resolvedIcon !== "" && status !== Image.Error
                    source: resolvedIcon
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    sourceSize: Qt.size(20, 20)
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    visible: (modelData.thumb || "") === "" && !rowIconImg.visible && ((modelData.glyph || "") !== "" || (modelData.icon || "") !== "")
                    text: (modelData.glyph || "") !== "" ? modelData.glyph : "󰀻"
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
