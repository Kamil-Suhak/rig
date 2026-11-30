import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: greeterRoot

    readonly property color bgGlass: "#d60e141b"
    readonly property color bgElevated: "#e0182230"
    readonly property color auroraStart: "#33ccff"
    readonly property color auroraEnd: "#00ff99"
    readonly property color textPrimary: "#d8e2ec"
    readonly property color textMuted: "#6c7d91"
    readonly property color amber: "#e5c07b"
    readonly property color coral: "#f7768e"
    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    property string username: "kamils"
    property string password: ""
    property string errorMsg: ""
    property int sessionIdx: 0
    readonly property var sessions: [
        { label: "Hyprland", cmd: ["start-hyprland"] },
        { label: "Zsh (TTY)", cmd: ["/usr/bin/zsh", "-l"] }
    ]

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) greeterRoot.errorMsg = message
            if (responseRequired) {
                Greetd.respond(greeterRoot.password)
                greeterRoot.password = ""
            }
        }
        function onReadyToLaunch() {
            Greetd.launch(greeterRoot.sessions[greeterRoot.sessionIdx].cmd)
        }
        function onAuthFailure(message) {
            greeterRoot.errorMsg = message || "Authentication failed"
            greeterRoot.password = ""
        }
    }

    function submitLogin() {
        errorMsg = ""
        if (!Greetd.available) {
            errorMsg = "Greetd socket not available (preview mode)"
            return
        }
        Greetd.createSession(username)
    }

    FloatingWindow {
        visible: true
        title: "Greeter"
        implicitWidth: 1280
        implicitHeight: 720
        color: "#090d12"

            // Subtle aurora ambient glow
            Rectangle {
                anchors.centerIn: parent
                width: 620
                height: 440
                radius: 220
                opacity: 0.14
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: greeterRoot.auroraStart }
                    GradientStop { position: 1.0; color: greeterRoot.auroraEnd }
                }
            }

            Item {
                anchors.centerIn: parent
                width: 420
                height: cardCol.implicitHeight + 48

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: greeterRoot.bgGlass
                }

                LinearGradient {
                    id: gradFill
                    anchors.fill: parent
                    start: Qt.point(0, 0)
                    end: Qt.point(width, height)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: greeterRoot.auroraStart }
                        GradientStop { position: 1.0; color: greeterRoot.auroraEnd }
                    }
                    visible: false
                }
                Rectangle {
                    id: borderMask
                    anchors.fill: parent
                    radius: 12
                    color: "transparent"
                    border.width: 2
                    border.color: "#ffffff"
                    visible: false
                }
                OpacityMask {
                    anchors.fill: parent
                    source: gradFill
                    maskSource: borderMask
                }

                ColumnLayout {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 24
                    spacing: 16

                    Text {
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 42
                        font.bold: true
                        color: greeterRoot.textPrimary
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: Qt.formatDateTime(clock.date, "dddd, dd MMMM yyyy")
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 13
                        color: greeterRoot.amber
                        Layout.alignment: Qt.AlignHCenter
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Repeater {
                            model: greeterRoot.sessions
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool active: index === greeterRoot.sessionIdx
                                implicitWidth: sLbl.implicitWidth + 18
                                implicitHeight: 26
                                radius: 8
                                color: active ? greeterRoot.auroraStart : greeterRoot.bgElevated
                                Text {
                                    id: sLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: greeterRoot.fontFamily
                                    font.pixelSize: 11
                                    font.bold: active
                                    color: active ? "#0e141b" : greeterRoot.textMuted
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: greeterRoot.sessionIdx = index
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 8
                        color: greeterRoot.bgElevated
                        TextInput {
                            anchors.fill: parent
                            anchors.margins: 10
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 13
                            color: greeterRoot.textPrimary
                            text: greeterRoot.username
                            onTextChanged: greeterRoot.username = text
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 8
                        color: greeterRoot.bgElevated
                        border.width: 1
                        border.color: greeterRoot.auroraStart
                        TextInput {
                            id: passInput
                            anchors.fill: parent
                            anchors.margins: 10
                            echoMode: TextInput.Password
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 13
                            color: greeterRoot.textPrimary
                            focus: true
                            text: greeterRoot.password
                            onTextChanged: greeterRoot.password = text
                            Keys.onReturnPressed: greeterRoot.submitLogin()
                            Text {
                                anchors.fill: parent
                                text: "Password..."
                                font.family: greeterRoot.fontFamily
                                font.pixelSize: 13
                                color: greeterRoot.textMuted
                                visible: parent.text.length === 0
                            }
                        }
                    }

                    Text {
                        visible: greeterRoot.errorMsg !== ""
                        text: greeterRoot.errorMsg
                        font.family: greeterRoot.fontFamily
                        font.pixelSize: 12
                        color: greeterRoot.coral
                        Layout.alignment: Qt.AlignHCenter
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 16
                        Text {
                            text: "󰜉 Reboot"
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 12
                            color: greeterRoot.textMuted
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.createQmlObject('import Quickshell.Io; Process { command: ["systemctl", "reboot"]; running: true }', greeterRoot, "reboot")
                            }
                        }
                        Text {
                            text: "󰐥 Shutdown"
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 12
                            color: greeterRoot.coral
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.createQmlObject('import Quickshell.Io; Process { command: ["systemctl", "poweroff"]; running: true }', greeterRoot, "poweroff")
                            }
                        }
                    }
                }
            }
        }
    }
