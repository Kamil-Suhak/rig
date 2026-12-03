import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock

    anchors.fill: parent
    anchors.margins: 12
    spacing: 8

    readonly property bool readingEmail: dock.ggEmailBody !== "" || dock.ggEmailLoading

    // Header bar (tabs + status + refresh)
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [{ idx: 0, label: "Gmail" }, { idx: 1, label: "Drive" }]
            delegate: Rectangle {
                required property var modelData
                readonly property bool active: dock.ggTabIdx === modelData.idx && !readingEmail
                implicitWidth: ggTabLbl.implicitWidth + 16
                implicitHeight: 24
                radius: Theme.radiusPill
                color: active ? Theme.cyan : Theme.bgElevated

                Text {
                    id: ggTabLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: active
                    color: active ? "#0e141b" : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.ggEmailBody = ""
                        dock.ggEmailSubject = ""
                        dock.ggEmailUrl = ""
                        dock.ggTabIdx = modelData.idx
                        dock.selectedIndex = 0
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: {
                if (dock.ggStatusMsg !== "") return dock.ggStatusMsg
                if (dock.ggLoading) return "Loading..."
                return dock.ggTabIdx === 0 ? "Tab: Drive · Enter: read" : "Tab: Gmail · Enter: download & copy path"
            }
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: dock.ggStatusMsg.indexOf("Saved") === 0 ? Theme.mint : Theme.textMuted
        }

        Rectangle {
            implicitWidth: ggRefLbl.implicitWidth + 12
            implicitHeight: 24
            radius: Theme.radiusPill
            color: ggRefMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            Text {
                id: ggRefLbl
                anchors.centerIn: parent
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.cyan
            }
            MouseArea {
                id: ggRefMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.refreshGoogle()
            }
        }
    }

    // Error banner if not logged in / failed
    Text {
        visible: dock.ggError !== "" && !readingEmail
        text: dock.ggError
        font.family: Theme.fontFamily
        font.pixelSize: 11
        color: Theme.coral
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    // Inline Email Reader view
    ColumnLayout {
        visible: readingEmail
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                implicitWidth: backLbl.implicitWidth + 12
                implicitHeight: 24
                radius: Theme.radiusPill
                color: backMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                Text {
                    id: backLbl
                    anchors.centerIn: parent
                    text: "← Back"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textPrimary
                }
                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.ggEmailBody = ""
                        dock.ggEmailSubject = ""
                        dock.ggEmailUrl = ""
                    }
                }
            }

            Text {
                text: dock.ggEmailLoading ? "Loading email..." : dock.ggEmailSubject
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Rectangle {
                visible: dock.ggEmailUrl !== "" && !dock.ggEmailLoading
                implicitWidth: openWebLbl.implicitWidth + 12
                implicitHeight: 24
                radius: Theme.radiusPill
                color: openWebMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.width: 1
                border.color: Theme.cyan
                Text {
                    id: openWebLbl
                    anchors.centerIn: parent
                    text: "Open Web"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.cyan
                }
                MouseArea {
                    id: openWebMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.spawnCmd(["xdg-open", dock.ggEmailUrl])
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.radiusPill
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderSubtle

            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: emailBodyTxt.implicitHeight
                clip: true

                Text {
                    id: emailBodyTxt
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: dock.ggEmailLoading ? "Fetching thread..." : dock.ggEmailBody
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: dock.ggEmailLoading ? Theme.cyan : Theme.textPrimary
                }
            }
        }
    }

    // Searchable list (Gmail or Drive)
    Text {
        visible: !readingEmail && dock.items.length === 0 && dock.ggError === ""
        text: dock.ggLoading ? "Fetching Google Workspace..." : "No matching items"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.textMuted
        Layout.margins: 6
    }

    ListView {
        id: ggList
        visible: !readingEmail && dock.items.length > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 4
        model: dock.activeMode === "gg" ? dock.items : []
        currentIndex: dock.selectedIndex

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isSel: index === dock.selectedIndex
            width: ggList.width
            implicitHeight: 42
            radius: Theme.radiusPill
            color: isSel ? Theme.bgHover : (ggRowMouse.containsMouse ? Theme.bgElevated : "transparent")
            border.width: isSel ? 1 : 0
            border.color: Theme.cyan

            MouseArea {
                id: ggRowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: dock.selectedIndex = index
                onClicked: {
                    dock.selectedIndex = index
                    dock.activateItem("select")
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 10

                Text {
                    text: modelData.glyph || ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: modelData.accent || Theme.cyan
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: modelData.label || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: isSel
                        color: isSel ? Theme.textPrimary : Theme.textMuted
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

                Rectangle {
                    implicitWidth: actBtnLbl.implicitWidth + 14
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: actMouse.containsMouse ? Theme.mint : Theme.bgElevated
                    border.width: 1
                    border.color: actMouse.containsMouse ? Theme.mint : Theme.borderSubtle

                    Text {
                        id: actBtnLbl
                        anchors.centerIn: parent
                        text: dock.ggTabIdx === 0 ? "Open" : "Download"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: actMouse.containsMouse ? "#0e141b" : Theme.textPrimary
                    }

                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dock.selectedIndex = index
                            dock.activateItem("select")
                        }
                    }
                }
            }
        }
    }
}
