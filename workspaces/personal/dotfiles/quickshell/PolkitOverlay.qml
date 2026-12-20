import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import "components"

Scope {
    id: polkitScope

    property string passInputText: ""

    PolkitAgent {
        id: agent
        onFlowChanged: {
            polkitScope.passInputText = ""
            if (flow) passField.forceActiveFocus()
        }
    }

    readonly property var flow: agent.flow
    readonly property bool open: agent.isActive && flow !== null && !flow.isCompleted

    function submitAuth() {
        if (!flow || !flow.isResponseRequired) return
        flow.submit(passInputText)
        passInputText = ""
    }

    PanelWindow {
        visible: polkitScope.open
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: true
        color: "#80090d12"

        GlassSurface {
            anchors.centerIn: parent
            width: 420
            height: cardCol.implicitHeight + 40
            auroraBorder: true
            radius: Theme.radiusIsland

            ColumnLayout {
                id: cardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        text: "󰌾"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: Theme.cyan
                    }
                    Text {
                        text: "Authentication Required"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                        color: Theme.textPrimary
                        Layout.fillWidth: true
                    }
                }

                Text {
                    text: polkitScope.flow ? polkitScope.flow.message : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: Theme.radiusPill
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.cyan
                    visible: polkitScope.flow && polkitScope.flow.isResponseRequired

                    TextInput {
                        id: passField
                        anchors.fill: parent
                        anchors.margins: 10
                        echoMode: polkitScope.flow && polkitScope.flow.responseVisible ? TextInput.Normal : TextInput.Password
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textPrimary
                        text: polkitScope.passInputText
                        onTextChanged: polkitScope.passInputText = text
                        Keys.onReturnPressed: polkitScope.submitAuth()
                        Keys.onEscapePressed: {
                            if (polkitScope.flow) polkitScope.flow.cancelAuthenticationRequest()
                        }
                        Text {
                            anchors.fill: parent
                            text: polkitScope.flow && polkitScope.flow.inputPrompt ? polkitScope.flow.inputPrompt : "Password..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.textMuted
                            visible: parent.text.length === 0
                        }
                    }
                }

                Text {
                    visible: polkitScope.flow && (polkitScope.flow.failed || polkitScope.flow.supplementaryMessage !== "")
                    text: polkitScope.flow && polkitScope.flow.supplementaryMessage !== ""
                        ? polkitScope.flow.supplementaryMessage
                        : "Authentication failed"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: polkitScope.flow && (polkitScope.flow.failed || polkitScope.flow.supplementaryIsError) ? Theme.coral : Theme.amber
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 80
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: Theme.bgElevated
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (polkitScope.flow) polkitScope.flow.cancelAuthenticationRequest() }
                        }
                    }

                    Rectangle {
                        implicitWidth: 112
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: Theme.cyan
                        Text {
                            anchors.centerIn: parent
                            text: "Authenticate"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                            color: Theme.bgDeep
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: polkitScope.submitAuth()
                        }
                    }
                }
            }
        }
    }
}
