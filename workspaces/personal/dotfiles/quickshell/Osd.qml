import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "components"

Scope {
    id: osdScope

    property bool showing: false
    property string osdMode: "volume" // "volume" | "brightness" | "kbd" | "media"
    property real brightnessVal: 0.5
    property int kbdStage: 0 // cycles 0 (Off) -> 1 (Low) -> 2 (High)
    readonly property real kbdVal: kbdStage === 0 ? 0.0 : (kbdStage === 1 ? 0.5 : 1.0)
    property string mediaAction: ""
    property string mediaStatus: ""
    property string mediaTitle: ""
    property real lastVol: -1
    property bool lastMuted: false
    property bool initialized: false
    property int lastLedState: -1

    readonly property var sink: Pipewire.defaultAudioSink

    function syncMuteLed(isMuted) {
        var target = isMuted ? 1 : 0
        if (target === lastLedState) return
        lastLedState = target
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ["brightnessctl", "-q", "-d", "hda::mute", "set", "' + target + '"]; running: true }',
            osdScope,
            "muteLedSync"
        )
    }

    onSinkChanged: {
        if (sink && sink.audio) syncMuteLed(sink.audio.muted)
    }

    PwObjectTracker {
        objects: osdScope.sink ? [osdScope.sink] : []
    }

    IpcHandler {
        target: "osd"
        function brightness(): void {
            brightProc.running = true
        }
        function kbdBrightness(): void {
            osdScope.kbdStage = (osdScope.kbdStage + 1) % 3
            osdScope.osdMode = "kbd"
            osdScope.showing = true
            hideTimer.restart()
        }
        function media(action: string): void {
            osdScope.mediaAction = action || "toggle"
            mediaDelayTimer.restart()
        }
    }

    Timer {
        id: mediaDelayTimer
        interval: 80
        onTriggered: mediaProc.running = true
    }

    Process {
        id: mediaProc
        command: ["playerctl", "metadata", "--format", "{{status}}\t{{artist}}\t{{title}}"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim()
                var parts = raw.split("\t")
                osdScope.mediaStatus = (parts[0] || "").trim()
                var artist = (parts[1] || "").trim()
                var title = (parts[2] || "").trim()
                osdScope.mediaTitle = (artist && title) ? (artist + " — " + title) : (title || artist || "No active player")
                osdScope.osdMode = "media"
                osdScope.showing = true
                hideTimer.restart()
            }
        }
    }

    Process {
        id: brightProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = this.text.trim().split(",")
                if (parts.length >= 4) {
                    var pct = parseInt(parts[3].replace("%", ""), 10)
                    if (!isNaN(pct)) {
                        osdScope.brightnessVal = Math.max(0, Math.min(1.0, pct / 100.0))
                        osdScope.osdMode = "brightness"
                        osdScope.showing = true
                        hideTimer.restart()
                    }
                }
            }
        }
    }

    Connections {
        target: osdScope.sink && osdScope.sink.audio ? osdScope.sink.audio : null
        function onVolumeChanged() { osdScope.triggerVolume() }
        function onMutedChanged() { osdScope.triggerVolume() }
    }

    function triggerVolume() {
        if (!sink || !sink.audio) return
        syncMuteLed(sink.audio.muted)
        if (!initialized) {
            lastVol = sink.audio.volume
            lastMuted = sink.audio.muted
            initialized = true
            return
        }
        if (Math.abs(sink.audio.volume - lastVol) < 0.001 && sink.audio.muted === lastMuted) return
        lastVol = sink.audio.volume
        lastMuted = sink.audio.muted
        osdMode = "volume"
        showing = true
        hideTimer.restart()
    }

    Timer {
        id: hideTimer
        interval: 1600
        onTriggered: osdScope.showing = false
    }

    PanelWindow {
        id: osdWin
        screen: Hyprland.focusedMonitor ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0] : Quickshell.screens[0]
        visible: osdScope.showing
        anchors {
            right: true
        }
        margins {
            right: 16
        }
        implicitWidth: osdScope.osdMode === "media" ? 250 : 54
        implicitHeight: osdScope.osdMode === "media" ? 64 : 230
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        color: "transparent"

        GlassSurface {
            id: osdCard
            anchors.fill: parent
            auroraBorder: true
            radius: Theme.radiusIsland

            readonly property bool isMuted: osdScope.osdMode === "volume" && osdScope.sink && osdScope.sink.audio ? osdScope.sink.audio.muted : false
            readonly property real rawVal: {
                if (osdScope.osdMode === "brightness") return osdScope.brightnessVal
                if (osdScope.osdMode === "kbd") return osdScope.kbdVal
                return osdScope.sink && osdScope.sink.audio ? osdScope.sink.audio.volume : 0
            }
            readonly property real fillVal: Math.max(0, Math.min(1.0, rawVal))
            readonly property int pct: Math.round(rawVal * 100)

            // Media playback layout (right-anchored compact card)
            RowLayout {
                visible: osdScope.osdMode === "media"
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text {
                    text: {
                        if (osdScope.mediaAction === "next") return "󰒭"
                        if (osdScope.mediaAction === "prev") return "󰒮"
                        return osdScope.mediaStatus === "Playing" ? "󰐊" : "󰏤"
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 22
                    color: osdScope.mediaStatus === "Playing" ? Theme.mint : Theme.cyan
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: {
                            if (osdScope.mediaAction === "next") return "Next Track"
                            if (osdScope.mediaAction === "prev") return "Previous Track"
                            return osdScope.mediaStatus || "Media"
                        }
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.cyan
                    }

                    Text {
                        Layout.fillWidth: true
                        text: osdScope.mediaTitle
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }
                }
            }

            // Vertical bar layout (volume / brightness / keyboard brightness)
            ColumnLayout {
                visible: osdScope.osdMode !== "media"
                anchors.fill: parent
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 10

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (osdScope.osdMode === "kbd") {
                            return osdScope.kbdStage === 0 ? "off" : (osdScope.kbdStage === 1 ? "low" : "high")
                        }
                        return osdCard.isMuted ? "mute" : (osdCard.pct + "%")
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: (osdCard.isMuted || (osdScope.osdMode === "kbd" && osdScope.kbdStage === 0)) ? Theme.textMuted : Theme.textPrimary
                }

                Item {
                    id: vTrackWrap
                    Layout.fillHeight: true
                    Layout.fillWidth: true

                    Rectangle {
                        id: vTrack
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 8
                        radius: 4
                        color: Theme.bgElevated
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.max(0, Math.min(parent.height, parent.height * (osdCard.isMuted ? 0 : osdCard.fillVal)))
                            radius: 4
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Theme.auroraEnd }
                                GradientStop { position: 1.0; color: Theme.auroraStart }
                            }
                            Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyY(yPos) {
                            if (osdScope.osdMode !== "volume" || !osdScope.sink || !osdScope.sink.audio) return
                            var ratio = 1.0 - Math.max(0, Math.min(1, yPos / Math.max(1, height)))
                            osdScope.sink.audio.volume = ratio
                        }
                        onPressed: (mouse) => applyY(mouse.y)
                        onPositionChanged: (mouse) => { if (pressed) applyY(mouse.y) }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (osdScope.osdMode === "brightness") return "󰃟"
                        if (osdScope.osdMode === "kbd") return "󰌌"
                        return osdCard.isMuted ? "󰖁" : (osdCard.pct < 33 ? "󰕿" : (osdCard.pct < 66 ? "󰖀" : "󰕾"))
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: osdCard.isMuted ? Theme.textMuted : Theme.cyan
                }
            }
        }
    }
}
