import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    required property var dock

    anchors.fill: parent
    anchors.margins: 12
    spacing: 10

    Connections {
        target: dockScope
        function onMathRepaintRequested() {
            dockDoodleCanvas.requestPaint()
        }
        function onMathCaptureRequested() {
            dockDoodleCanvas.grabToImage(function(res) {
                if (res && res.saveToFile("/tmp/qs-dock-doodle.png")) {
                    dock.startMathSolveProc()
                } else {
                    dock.mathSolving = false
                    dock.mathError = "Failed to capture canvas"
                }
            })
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: "󰃬"
            font.family: Theme.fontFamily
            font.pixelSize: 16
            color: Theme.cyan
        }
        Text {
            readonly property string typedRes: dock.evalCalc(dock.activeFilter)
            text: typedRes !== "" ? ("= " + typedRes) : "Math Scratchpad"
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.bold: true
            color: typedRes !== "" ? Theme.mint : Theme.textPrimary
            Layout.fillWidth: true
        }
        Rectangle {
            implicitWidth: dockUndoLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: dockUndoMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            opacity: dock.mathStrokes.length > 0 ? 1.0 : 0.45
            Text {
                id: dockUndoLbl
                anchors.centerIn: parent
                text: "Undo"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textPrimary
            }
            MouseArea {
                id: dockUndoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.mathUndo()
            }
        }
        Rectangle {
            implicitWidth: dockClrLbl.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusPill
            color: dockClrMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
            Text {
                id: dockClrLbl
                anchors.centerIn: parent
                text: "Clear"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
            }
            MouseArea {
                id: dockClrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.mathClear()
            }
        }
        Rectangle {
            implicitWidth: dockSlvLbl.implicitWidth + 16
            implicitHeight: 24
            radius: Theme.radiusPill
            color: (dock.mathStrokes.length > 0 && !dock.mathSolving)
                ? (dockSlvMouse.containsMouse ? Theme.mint : Theme.cyan)
                : Theme.bgElevated
            Text {
                id: dockSlvLbl
                anchors.centerIn: parent
                text: dock.mathSolving ? "Solving..." : "Solve"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: (dock.mathStrokes.length > 0 && !dock.mathSolving) ? Theme.bgDeep : Theme.textMuted
            }
            MouseArea {
                id: dockSlvMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.mathSolveDoodle()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Theme.radiusPill
        color: Theme.bgDeep
        border.width: 1
        border.color: Theme.borderSubtle
        clip: true

        Canvas {
            id: dockDoodleCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative

            Component.onCompleted: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.fillStyle = Theme.bgDeep
                ctx.fillRect(0, 0, width, height)
                ctx.fillStyle = "rgba(216, 226, 236, 0.08)"
                for (var gx = 24; gx < width; gx += 24) {
                    for (var gy = 24; gy < height; gy += 24) {
                        ctx.fillRect(gx, gy, 1.5, 1.5)
                    }
                }
                ctx.strokeStyle = Theme.textPrimary
                ctx.lineWidth = 3.0
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                function drawP(pts) {
                    if (!pts || pts.length === 0) return
                    ctx.beginPath()
                    ctx.moveTo(pts[0].x, pts[0].y)
                    if (pts.length === 1) ctx.lineTo(pts[0].x + 0.1, pts[0].y + 0.1)
                    else for (var k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y)
                    ctx.stroke()
                }
                for (var s = 0; s < dock.mathStrokes.length; s++) drawP(dock.mathStrokes[s])
                drawP(dock.mathCurStroke)
            }
        }

        Text {
            anchors.centerIn: parent
            visible: dock.mathStrokes.length === 0 && dock.mathCurStroke.length === 0
            text: "Draw math here (or type after /math) · Ctrl+Z undo · Enter solve"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textMuted
            opacity: 0.7
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.CrossCursor
            onPressed: (mouse) => {
                dock.mathCurStroke = [{ x: mouse.x, y: mouse.y }]
                dockDoodleCanvas.requestPaint()
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return
                var next = dock.mathCurStroke.slice()
                next.push({ x: mouse.x, y: mouse.y })
                dock.mathCurStroke = next
                dockDoodleCanvas.requestPaint()
            }
            onReleased: {
                if (dock.mathCurStroke.length > 0) {
                    var all = dock.mathStrokes.slice()
                    all.push(dock.mathCurStroke)
                    dock.mathStrokes = all
                    dock.mathCurStroke = []
                    dockDoodleCanvas.requestPaint()
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 54
        radius: Theme.radiusPill
        color: Theme.bgElevated
        border.width: (dock.mathError !== "" || dock.mathResult !== "") ? 1 : 0
        border.color: dock.mathError !== "" ? Theme.coral : Theme.cyan

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    color: dock.mathError !== "" ? Theme.coral : (dock.mathResult !== "" ? Theme.textPrimary : Theme.textMuted)
                    text: {
                        if (dock.mathSolving) return "Reading doodle with Gemini Vision..."
                        if (dock.mathError !== "") return dock.mathError
                        if (dock.mathExpr !== "") return dock.mathExpr + (dock.mathResult !== "" ? ("  =  " + dock.mathResult) : "")
                        if (dock.mathResult !== "") return "= " + dock.mathResult
                        return "Draw an equation and click Solve (or press Enter)"
                    }
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    visible: dock.mathSteps !== ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    text: dock.mathSteps
                }
            }

            Rectangle {
                visible: dock.mathResult !== ""
                implicitWidth: dockMathCpLbl.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: dockMathCpMouse.containsMouse ? Theme.bgHover : Theme.bgGlass
                border.width: 1
                border.color: Theme.mint
                Text {
                    id: dockMathCpLbl
                    anchors.centerIn: parent
                    text: dock.mathCopied ? "Copied!" : "Copy"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.mint
                }
                MouseArea {
                    id: dockMathCpMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        dock.spawnCmd(["wl-copy", dock.mathResult])
                        dock.mathCopied = true
                        dock.triggerCopiedReset()
                    }
                }
            }
        }
    }
}
