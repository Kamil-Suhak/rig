import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 370
    panelHeight: Math.min(600, Math.max(240, contentCol.implicitHeight + 36))

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    property var outputDevices: []
    property var inputDevices: []

    readonly property var appStreams: {
        var list = []
        var nodes = Pipewire.nodes ? Pipewire.nodes.values : []
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i]
            if (n && n.isSink && n.isStream && n.audio) list.push(n)
        }
        return list
    }

    PwObjectTracker {
        objects: Pipewire.nodes ? Pipewire.nodes.values : []
    }

    function friendlyDevice(dev, isInput) {
        var name = dev.name || ""
        var desc = dev.description || ""
        var props = dev.properties || {}
        var nick = props["node.nick"] || ""
        var profile = props["device.profile.description"] || ""

        if (name.indexOf("bluez_") === 0) {
            return { label: desc || nick || "Bluetooth Audio", icon: isInput ? "󰍬" : "󰂯" }
        }
        if (nick === "Speaker" || profile === "Speaker" || name.indexOf("__Speaker__") !== -1) {
            return { label: "Laptop Speakers", icon: "󰓃" }
        }
        if (nick === "Digital Microphone" || name.indexOf("__Mic1__") !== -1) {
            return { label: "Laptop Microphone", icon: "󰍬" }
        }
        if (nick === "Stereo Microphone" || name.indexOf("__Mic2__") !== -1) {
            return { label: "Headset / Line-In Mic", icon: "󰍬" }
        }
        if (nick.indexOf("HDMI") !== -1 || profile.indexOf("HDMI") !== -1 || profile.indexOf("DisplayPort") !== -1) {
            return { label: "External Monitor (" + (nick || profile) + ")", icon: "󰍹" }
        }
        var clean = desc.replace(/^Alder Lake PCH-P High Definition Audio Controller\s*/, "").trim()
        return { label: clean || nick || name, icon: isInput ? "󰍬" : "󰓃" }
    }

    function friendlyNodeLabel(node, fallback, isInput) {
        if (!node) return fallback
        return friendlyDevice({
            name: node.name || "",
            description: node.description || "",
            properties: node.properties || {}
        }, isInput).label
    }

    function isPortAvailable(dev) {
        var ports = dev.ports || []
        if (ports.length === 0) return true
        for (var i = 0; i < ports.length; i++) {
            if (ports[i].availability !== "not available") return true
        }
        return false
    }

    function refreshDevices() {
        sinkListProc.running = true
        sourceListProc.running = true
    }

    onOpenChanged: {
        if (open) refreshDevices()
    }

    onSinkChanged: if (open) refreshDevices()
    onSourceChanged: if (open) refreshDevices()

    Process {
        id: sinkListProc
        command: ["pactl", "-f", "json", "list", "sinks"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var arr = JSON.parse(this.text)
                    var out = []
                    var curName = root.sink ? root.sink.name : ""
                    for (var i = 0; i < arr.length; i++) {
                        var d = arr[i]
                        if (!root.isPortAvailable(d) && d.name !== curName) continue
                        var f = root.friendlyDevice(d, false)
                        out.push({ name: d.name, label: f.label, icon: f.icon })
                    }
                    root.outputDevices = out
                } catch (e) {}
            }
        }
    }

    Process {
        id: sourceListProc
        command: ["pactl", "-f", "json", "list", "sources"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var arr = JSON.parse(this.text)
                    var out = []
                    var curName = root.source ? root.source.name : ""
                    for (var i = 0; i < arr.length; i++) {
                        var d = arr[i]
                        var props = d.properties || {}
                        if (props["device.class"] === "monitor") continue
                        if (!root.isPortAvailable(d) && d.name !== curName) continue
                        var f = root.friendlyDevice(d, true)
                        out.push({ name: d.name, label: f.label, icon: f.icon })
                    }
                    root.inputDevices = out
                } catch (e) {}
            }
        }
    }

    function setDefaultSink(sinkName) {
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ["pactl", "set-default-sink", ' + JSON.stringify(sinkName) + ']; running: true }',
            root,
            "setDefSink"
        )
        refreshTimer.restart()
    }

    function setDefaultSource(sourceName) {
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ["pactl", "set-default-source", ' + JSON.stringify(sourceName) + ']; running: true }',
            root,
            "setDefSource"
        )
        refreshTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 150
        onTriggered: root.refreshDevices()
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 11

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰕾  Volume Mixer"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.bold: true
                color: Theme.cyan
                Layout.fillWidth: true
            }
            Text {
                text: "Esc"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
            }
        }

        // Master output
        SliderRow {
            Layout.fillWidth: true
            icon: root.sink && root.sink.audio && root.sink.audio.muted ? "󰖁" : "󰕾"
            label: root.friendlyNodeLabel(root.sink, "Master Output", false)
            muted: root.sink && root.sink.audio ? root.sink.audio.muted : false
            value: root.sink && root.sink.audio ? Math.min(1.0, root.sink.audio.volume) : 0
            onMoved: (v) => { if (root.sink && root.sink.audio) root.sink.audio.volume = v }
            onIconClicked: { if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted }
        }

        // Master mic
        SliderRow {
            Layout.fillWidth: true
            visible: root.source && root.source.audio
            icon: root.source && root.source.audio && root.source.audio.muted ? "󰍭" : "󰍬"
            label: root.friendlyNodeLabel(root.source, "Microphone", true)
            muted: root.source && root.source.audio ? root.source.audio.muted : false
            value: root.source && root.source.audio ? Math.min(1.0, root.source.audio.volume) : 0
            onMoved: (v) => { if (root.source && root.source.audio) root.source.audio.volume = v }
            onIconClicked: { if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted }
        }

        // Output device switcher
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
            visible: root.outputDevices.length > 0
        }

        Text {
            text: "OUTPUT"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.textMuted
            visible: root.outputDevices.length > 0
        }

        Repeater {
            model: root.outputDevices
            delegate: Rectangle {
                required property var modelData
                readonly property bool isDefault: root.sink && modelData.name === root.sink.name
                Layout.fillWidth: true
                implicitHeight: 30
                radius: Theme.radiusPill
                color: isDefault ? Theme.bgHover : (outMouse.containsMouse ? Theme.bgElevated : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        text: isDefault ? "󰄬" : modelData.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeBar
                        color: isDefault ? Theme.mint : Theme.textMuted
                    }
                    Text {
                        text: modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: isDefault ? Theme.textPrimary : Theme.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                MouseArea {
                    id: outMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setDefaultSink(modelData.name)
                }
            }
        }

        // Input device switcher
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
            visible: root.inputDevices.length > 0
        }

        Text {
            text: "INPUT"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.textMuted
            visible: root.inputDevices.length > 0
        }

        Repeater {
            model: root.inputDevices
            delegate: Rectangle {
                required property var modelData
                readonly property bool isDefault: root.source && modelData.name === root.source.name
                Layout.fillWidth: true
                implicitHeight: 30
                radius: Theme.radiusPill
                color: isDefault ? Theme.bgHover : (inMouse.containsMouse ? Theme.bgElevated : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        text: isDefault ? "󰄬" : modelData.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeBar
                        color: isDefault ? Theme.mint : Theme.textMuted
                    }
                    Text {
                        text: modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: isDefault ? Theme.textPrimary : Theme.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                MouseArea {
                    id: inMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setDefaultSource(modelData.name)
                }
            }
        }

        // Per-app volume mixer
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        Text {
            text: "APPLICATIONS"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: Theme.textMuted
        }

        Text {
            visible: root.appStreams.length === 0
            text: "No active audio streams"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }

        Repeater {
            model: root.appStreams
            delegate: SliderRow {
                required property var modelData
                readonly property string appName: (modelData.properties && (modelData.properties["application.name"] || modelData.properties["node.name"])) || modelData.nickname || modelData.name || "App"
                readonly property string mediaName: (modelData.properties && modelData.properties["media.name"]) || ""
                Layout.fillWidth: true
                icon: modelData.audio && modelData.audio.muted ? "󰖁" : "󰎆"
                label: (mediaName && mediaName !== appName) ? (appName + " · " + mediaName) : appName
                muted: modelData.audio ? modelData.audio.muted : false
                value: modelData.audio ? Math.min(1.0, modelData.audio.volume) : 0
                onMoved: (v) => { if (modelData.audio) modelData.audio.volume = v }
                onIconClicked: { if (modelData.audio) modelData.audio.muted = !modelData.audio.muted }
            }
        }
    }
}
