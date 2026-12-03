import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 280
    panelHeight: contentCol.implicitHeight + 28

    readonly property var bat: UPower.displayDevice
    readonly property int pct: bat ? Math.round(bat.percentage <= 1.0 ? bat.percentage * 100 : bat.percentage) : 100
    readonly property bool charging: bat ? (bat.state === UPowerDeviceState.Charging) : false
    readonly property bool full: bat ? (bat.state === UPowerDeviceState.FullyCharged) : false
    readonly property bool discharging: bat ? (bat.state === UPowerDeviceState.Discharging) : false
    readonly property color accent: {
        if (charging || full) return Theme.mint
        if (pct <= 12) return Theme.coral
        if (pct <= 25) return Theme.amber
        return Theme.cyan
    }

    property string cycleCount: ""
    property string healthPct: ""
    property string powerWatts: ""
    property string voltageVolts: ""

    function formatSeconds(sec) {
        if (!sec || sec <= 0) return ""
        var totalMin = Math.round(sec / 60)
        var h = Math.floor(totalMin / 60)
        var m = totalMin % 60
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }

    readonly property string timeStr: {
        if (!bat) return "—"
        if (charging && bat.timeToFull > 0) return formatSeconds(bat.timeToFull) + " to full"
        if (discharging && bat.timeToEmpty > 0) return formatSeconds(bat.timeToEmpty) + " left"
        if (full) return "Fully charged"
        return "AC connected"
    }

    readonly property string stateStr: {
        if (charging) return "Charging"
        if (full) return "Full"
        if (discharging) return "Discharging"
        return "On AC"
    }

    onOpenChanged: {
        if (open) sysfsProc.running = true
    }

    Process {
        id: sysfsProc
        command: ["/bin/sh", "-c", "cat /sys/class/power_supply/BAT0/cycle_count 2>/dev/null || echo ''; echo '---'; cat /sys/class/power_supply/BAT0/energy_full 2>/dev/null || cat /sys/class/power_supply/BAT0/charge_full 2>/dev/null || echo ''; echo '---'; cat /sys/class/power_supply/BAT0/energy_full_design 2>/dev/null || cat /sys/class/power_supply/BAT0/charge_full_design 2>/dev/null || echo ''; echo '---'; cat /sys/class/power_supply/BAT0/power_now 2>/dev/null || echo ''; echo '---'; cat /sys/class/power_supply/BAT0/voltage_now 2>/dev/null || echo ''"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = this.text.split("---")
                var cyc = (parts[0] || "").trim()
                var full = parseFloat((parts[1] || "").trim())
                var design = parseFloat((parts[2] || "").trim())
                var pwr = parseFloat((parts[3] || "").trim())
                var volt = parseFloat((parts[4] || "").trim())
                root.cycleCount = cyc
                root.healthPct = (full > 0 && design > 0) ? Math.min(100, Math.round((full / design) * 100)) + "%" : ""
                if (pwr > 0) {
                    root.powerWatts = (pwr / 1000000.0).toFixed(1) + " W"
                } else if (root.bat && root.bat.changeRate > 0) {
                    root.powerWatts = root.bat.changeRate.toFixed(1) + " W"
                } else {
                    root.powerWatts = ""
                }
                root.voltageVolts = (volt > 0) ? (volt / 1000000.0).toFixed(2) + " V" : ""
            }
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 12

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: (root.charging || root.full) ? "󰂄" : (root.pct <= 15 ? "󰁺" : (root.pct <= 35 ? "󰁼" : (root.pct <= 60 ? "󰁾" : (root.pct <= 85 ? "󰂀" : "󰁹"))))
                font.family: Theme.fontFamily
                font.pixelSize: 20
                color: root.accent
            }

            Text {
                text: "Battery"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: Theme.textPrimary
                Layout.fillWidth: true
            }

            Rectangle {
                implicitWidth: pctLbl.implicitWidth + 14
                implicitHeight: 22
                radius: Theme.radiusPill
                color: Theme.bgElevated
                border.width: 1
                border.color: root.accent

                Text {
                    id: pctLbl
                    anchors.centerIn: parent
                    text: root.pct + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.accent
                }
            }
        }

        // Charge bar
        Rectangle {
            Layout.fillWidth: true
            height: 8
            radius: 4
            color: Theme.bgPill

            Rectangle {
                height: parent.height
                width: Math.max(8, Math.min(parent.width, parent.width * (root.pct / 100.0)))
                radius: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.charging || root.full ? Theme.cyan : root.accent }
                    GradientStop { position: 1.0; color: root.accent }
                }
            }
        }

        // Metric rows
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Status"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted; Layout.fillWidth: true }
                Text { text: root.stateStr; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; font.bold: true; color: root.accent }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Estimate"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted; Layout.fillWidth: true }
                Text { text: root.timeStr; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textPrimary }
            }

            RowLayout {
                visible: root.powerWatts !== ""
                Layout.fillWidth: true
                Text { text: root.charging ? "Charge rate" : "Power draw"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted; Layout.fillWidth: true }
                Text { text: root.powerWatts; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textPrimary }
            }

            RowLayout {
                visible: root.healthPct !== "" || root.cycleCount !== ""
                Layout.fillWidth: true
                Text { text: "Health"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted; Layout.fillWidth: true }
                Text {
                    text: {
                        var parts = []
                        if (root.healthPct !== "") parts.push(root.healthPct)
                        if (root.cycleCount !== "") parts.push(root.cycleCount + " cycles")
                        return parts.join(" · ")
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textPrimary
                }
            }

            RowLayout {
                visible: root.voltageVolts !== ""
                Layout.fillWidth: true
                Text { text: "Voltage"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted; Layout.fillWidth: true }
                Text { text: root.voltageVolts; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSizeSmall; color: Theme.textMuted }
            }
        }
    }
}
