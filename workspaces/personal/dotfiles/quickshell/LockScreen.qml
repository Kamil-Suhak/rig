import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "components"

Scope {
    id: lockScope

    property bool locked: false
    property string password: ""
    property string errorMsg: ""

    IpcHandler {
        target: "lock"
        function lock(): void {
            lockScope.password = ""
            lockScope.errorMsg = ""
            lockScope.locked = true
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "login"
        user: "kamils"

        onResponseRequiredChanged: {
            if (responseRequired) {
                respond(lockScope.password)
                lockScope.password = ""
            }
        }

        onCompleted: (result) => {
            if (result === PamResult.Success) {
                lockScope.locked = false
                lockScope.errorMsg = ""
                lockScope.password = ""
            } else {
                lockScope.errorMsg = "Authentication failed"
                lockScope.password = ""
            }
        }
    }

    function submitUnlock() {
        if (pam.active || password === "") return
        errorMsg = ""
        pam.start()
    }

    WlSessionLock {
        id: sessionLock
        locked: lockScope.locked

        WlSessionLockSurface {
            Rectangle {
                anchors.fill: parent
                color: "#090d12"

                // Subtle aurora ambient glow (identical to greeter/shell.qml)
                Rectangle {
                    anchors.centerIn: parent
                    width: 620
                    height: 440
                    radius: 220
                    opacity: 0.14
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.auroraStart }
                        GradientStop { position: 1.0; color: Theme.auroraEnd }
                    }
                }

                GlassSurface {
                    anchors.centerIn: parent
                    width: 420
                    height: lockCol.implicitHeight + 48
                    auroraBorder: true
                    radius: Theme.radiusIsland

                    ColumnLayout {
                        id: lockCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 24
                        spacing: 16

                        Text {
                            text: Qt.formatDateTime(clock.date, "HH:mm")
                            font.family: Theme.fontFamily
                            font.pixelSize: 42
                            font.bold: true
                            color: Theme.textPrimary
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: Qt.formatDateTime(clock.date, "dddd, dd MMMM yyyy")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeBar
                            color: Theme.amber
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: "kamils"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Theme.radiusPill
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.cyan

                            TextInput {
                                anchors.fill: parent
                                anchors.margins: 10
                                echoMode: TextInput.Password
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.textPrimary
                                focus: true
                                text: lockScope.password
                                onTextChanged: lockScope.password = text
                                Keys.onReturnPressed: lockScope.submitUnlock()
                                Text {
                                    anchors.fill: parent
                                    text: "Password..."
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: Theme.textMuted
                                    visible: parent.text.length === 0
                                }
                            }
                        }

                        Text {
                            visible: lockScope.errorMsg !== ""
                            text: lockScope.errorMsg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.coral
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                }
            }
        }
    }
}
