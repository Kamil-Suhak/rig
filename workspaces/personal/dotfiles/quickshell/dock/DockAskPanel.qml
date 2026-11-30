import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock

    anchors.fill: parent
    anchors.margins: 14
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: dock.activeMode === "shell" ? "󰆍" : "󰚩"
            font.family: Theme.fontFamily
            font.pixelSize: 16
            color: dock.activeMode === "shell" ? Theme.amber : Theme.cyan
        }
        Text {
            text: {
                if (dock.askLoading) return (dock.activeMode === "shell" ? "Running: " : "Asking Gemini: ") + dock.askQuestion
                if (dock.askOutput !== "") return dock.askQuestion
                return dock.activeMode === "shell" ? "Run shell command inline" : "Ask Gemini inline"
            }
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
            color: Theme.textPrimary
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Rectangle {
            visible: dock.askLoading
            implicitWidth: stopAskLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: stopAskMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            border.width: 1
            border.color: Theme.coral

            Text {
                id: stopAskLbl
                anchors.centerIn: parent
                text: "Stop"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.coral
            }
            MouseArea {
                id: stopAskMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    dock.cancelRunningProc()
                    dock.askOutput = "[Stopped]"
                }
            }
        }
        Rectangle {
            visible: dock.askOutput !== "" && !dock.askLoading
            implicitWidth: copyAskLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: copyAskMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            border.width: 1
            border.color: Theme.mint

            Text {
                id: copyAskLbl
                anchors.centerIn: parent
                text: dock.askCopied ? "Copied!" : "Copy"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.mint
            }
            MouseArea {
                id: copyAskMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    dock.spawnCmd(["wl-copy", dock.askOutput])
                    dock.askCopied = true
                    dock.triggerCopiedReset()
                }
            }
        }
    }

    Text {
        visible: !dock.askLoading && dock.askOutput === ""
        text: {
            if (dock.activeMode === "shell") {
                return dock.activeFilter.trim() === ""
                    ? "Type a shell command after ! and press Enter (!!cmd for Ghostty)"
                    : "Press Enter to run: " + dock.activeFilter
            }
            return dock.activeFilter.trim() === ""
                ? "Type your question after /ask and press Enter"
                : "Press Enter to ask: " + dock.activeFilter
        }
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.textMuted
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    Flickable {
        visible: dock.askLoading || dock.askOutput !== ""
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: askBodyText.implicitHeight
        clip: true

        Text {
            id: askBodyText
            width: parent.width
            wrapMode: Text.Wrap
            text: dock.askLoading ? "Thinking..." : dock.askOutput
            font.family: Theme.fontFamily
            font.pixelSize: 12
            color: dock.askLoading ? Theme.cyan : Theme.textPrimary
        }
    }
}
