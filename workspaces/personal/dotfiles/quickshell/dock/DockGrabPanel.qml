import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock

    anchors.fill: parent
    anchors.margins: 12
    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: "󰩭"
            font.family: Theme.fontFamily
            font.pixelSize: 16
            color: Theme.cyan
        }

        Text {
            text: dock.grabImagePath !== ""
                ? ("Captured " + dock.grabWidth + "×" + dock.grabHeight + " · type question + Enter to Ask")
                : "Press Enter to select a screen region"
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.bold: true
            color: Theme.textPrimary
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Rectangle {
            visible: dock.grabImagePath !== ""
            implicitWidth: reGrabLbl.implicitWidth + 12
            implicitHeight: 24
            radius: Theme.radiusPill
            color: reGrabMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            Text {
                id: reGrabLbl
                anchors.centerIn: parent
                text: "Re-grab"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
            }
            MouseArea {
                id: reGrabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.startGrabCapture()
            }
        }

        Rectangle {
            visible: dock.grabImagePath !== ""
            implicitWidth: ocrBtnLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: ocrBtnMouse.containsMouse ? Theme.mint : Theme.cyan
            Text {
                id: ocrBtnLbl
                anchors.centerIn: parent
                text: "OCR"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: "#0e141b"
            }
            MouseArea {
                id: ocrBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.runGrabOcr()
            }
        }

        Rectangle {
            visible: dock.grabImagePath !== ""
            implicitWidth: cpImgLbl.implicitWidth + 12
            implicitHeight: 24
            radius: Theme.radiusPill
            color: cpImgMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            border.width: 1
            border.color: Theme.borderSubtle
            Text {
                id: cpImgLbl
                anchors.centerIn: parent
                text: "Copy PNG"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textPrimary
            }
            MouseArea {
                id: cpImgMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.spawnCmd(["/bin/sh", "-c", "wl-copy < " + JSON.stringify(dock.grabImagePath)])
            }
        }
    }

    // Preview + color swatches
    RowLayout {
        visible: dock.grabImagePath !== ""
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.minimumHeight: 92
        Layout.preferredHeight: 92
        Layout.maximumHeight: 92
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 160
            Layout.fillHeight: true
            radius: Theme.radiusPill
            color: "#0e141b"
            border.width: 1
            border.color: Theme.borderSubtle
            clip: true

            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: dock.grabImagePath !== "" ? ("file://" + dock.grabImagePath + "?v=" + dock.grabRev) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Text {
                text: dock.grabCopiedColor !== "" ? ("Copied " + dock.grabCopiedColor) : "Sampled palette (click to copy):"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: dock.grabCopiedColor !== "" ? Theme.mint : Theme.textMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: dock.grabColors
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: swRow.implicitWidth + 12
                        implicitHeight: 24
                        radius: Theme.radiusPill
                        color: swMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderSubtle

                        RowLayout {
                            id: swRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 12
                                height: 12
                                radius: 3
                                color: modelData
                                border.width: 1
                                border.color: Theme.borderHighlight
                            }
                            Text {
                                text: modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textPrimary
                            }
                        }
                        MouseArea {
                            id: swMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                dock.spawnCmd(["wl-copy", modelData])
                                dock.grabCopiedColor = modelData
                            }
                        }
                    }
                }
            }
        }
    }

    // Output area (OCR / Ask response)
    Rectangle {
        visible: dock.askLoading || dock.askOutput !== ""
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 140
        radius: Theme.radiusPill
        color: Theme.bgElevated
        border.width: 1
        border.color: Theme.borderSubtle

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: dock.askLoading ? "Analyzing region with Gemini Vision..." : (dock.askQuestion || "Result")
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: dock.askLoading ? Theme.cyan : Theme.mint
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: dock.askLoading
                    implicitWidth: stopGrabLbl.implicitWidth + 12
                    implicitHeight: 22
                    radius: Theme.radiusPill
                    color: stopGrabMouse.containsMouse ? Theme.bgHover : Theme.bgGlass
                    border.width: 1
                    border.color: Theme.coral
                    Text {
                        id: stopGrabLbl
                        anchors.centerIn: parent
                        text: "Stop"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.coral
                    }
                    MouseArea {
                        id: stopGrabMouse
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
                    visible: !dock.askLoading && dock.askOutput !== ""
                    implicitWidth: cpOcrLbl.implicitWidth + 12
                    implicitHeight: 22
                    radius: Theme.radiusPill
                    color: cpOcrMouse.containsMouse ? Theme.bgHover : Theme.bgGlass
                    border.width: 1
                    border.color: Theme.mint
                    Text {
                        id: cpOcrLbl
                        anchors.centerIn: parent
                        text: dock.askCopied ? "Copied!" : "Copy"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.mint
                    }
                    MouseArea {
                        id: cpOcrMouse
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

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: grabOutText.implicitHeight
                clip: true
                Text {
                    id: grabOutText
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: dock.askLoading ? "Thinking..." : dock.askOutput
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                }
            }
        }
    }
}
