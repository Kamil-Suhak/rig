import QtQuick
import Quickshell

Scope {
    id: cornerScope

    signal topLeftTriggered()

    property bool cooldown: false

    Timer {
        id: cooldownTimer
        interval: 800
        onTriggered: cornerScope.cooldown = false
    }

    Variants {
        model: Quickshell.screens

        Item {
            required property var modelData

            // Top-left hot corner -> Workspace Overview
            PanelWindow {
                screen: modelData
                anchors { top: true; left: true }
                implicitWidth: 8
                implicitHeight: 8
                exclusionMode: ExclusionMode.Ignore
                aboveWindows: true
                color: "transparent"

                Timer {
                    id: tlDwell
                    interval: 130
                    onTriggered: {
                        if (!cornerScope.cooldown) {
                            cornerScope.cooldown = true
                            cooldownTimer.restart()
                            cornerScope.topLeftTriggered()
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: tlDwell.start()
                    onExited: tlDwell.stop()
                }
            }
        }
    }
}
