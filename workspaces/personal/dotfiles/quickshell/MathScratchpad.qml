import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: mathScope

    property bool open: false
    property string typedExpr: ""
    property var strokes: []
    property var currentStroke: []
    property bool solving: false
    property string parsedExpr: ""
    property string solvedResult: ""
    property string solvedSteps: ""
    property string solveError: ""
    property bool copiedFeedback: false

    readonly property string typedResult: evalCalc(typedExpr)

    IpcHandler {
        target: "math"
        function toggle(): void {
            mathScope.open = !mathScope.open
            if (mathScope.open) {
                exprInput.forceActiveFocus()
            }
        }
        function openPad(): void {
            mathScope.open = true
            exprInput.forceActiveFocus()
        }
    }

    function evalCalc(expr) {
        var clean = expr.replace(/^=\s*/, "").trim()
        if (!clean || !/^[0-9+\-*/().%\s^]+$/.test(clean)) return ""
        try {
            var jsExpr = clean.replace(/\^/g, "**")
            var res = Function('"use strict"; return (' + jsExpr + ')')()
            if (typeof res === "number" && isFinite(res)) return String(res)
        } catch (e) {}
        return ""
    }

    function copyText(txt) {
        if (!txt) return
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ["wl-copy", ' + JSON.stringify(txt) + ']; running: true }',
            mathScope,
            "copyMath"
        )
        copiedFeedback = true
        copiedTimer.restart()
    }

    function undoStroke() {
        if (strokes.length === 0) return
        strokes = strokes.slice(0, strokes.length - 1)
        doodleCanvas.requestPaint()
    }

    function clearCanvas() {
        strokes = []
        currentStroke = []
        parsedExpr = ""
        solvedResult = ""
        solvedSteps = ""
        solveError = ""
        doodleCanvas.requestPaint()
    }

    function solveDoodle() {
        if (strokes.length === 0 || solving) return
        solving = true
        solveError = ""
        doodleCanvas.grabToImage(function(res) {
            if (res && res.saveToFile("/tmp/qs-math-doodle.png")) {
                solverProc.running = true
            } else {
                mathScope.solving = false
                mathScope.solveError = "Failed to capture scratchpad image"
            }
        })
    }

    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: mathScope.copiedFeedback = false
    }

    Process {
        id: solverProc
        command: ["math-solve", "/tmp/qs-math-doodle.png"]
        stdout: StdioCollector {
            onStreamFinished: {
                mathScope.solving = false
                try {
                    var data = JSON.parse(this.text)
                    mathScope.parsedExpr = data.expression || ""
                    mathScope.solvedResult = data.result || ""
                    mathScope.solvedSteps = data.steps || ""
                    mathScope.solveError = data.error || ""
                } catch (e) {
                    mathScope.solveError = "Invalid solver response"
                }
            }
        }
    }

    PanelWindow {
        id: win
        visible: mathScope.open
        screen: Hyprland.focusedMonitor
            ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            : Quickshell.screens[0]

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: true
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: mathScope.open = false
        }

        GlassSurface {
            anchors.centerIn: parent
            width: 680
            height: 540
            clip: true
            auroraBorder: true
            radius: Theme.radiusIsland

            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => { mouse.accepted = true }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "󰃬"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: Theme.cyan
                    }

                    Text {
                        text: "Math Scratchpad"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    // Undo button
                    Rectangle {
                        implicitWidth: undoLbl.implicitWidth + 18
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: undoMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                        opacity: mathScope.strokes.length > 0 ? 1.0 : 0.45

                        Text {
                            id: undoLbl
                            anchors.centerIn: parent
                            text: "Undo"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            id: undoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mathScope.undoStroke()
                        }
                    }

                    // Clear button
                    Rectangle {
                        implicitWidth: clearLbl.implicitWidth + 18
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: clearMouse.containsMouse ? Theme.bgHover : Theme.bgElevated

                        Text {
                            id: clearLbl
                            anchors.centerIn: parent
                            text: "Clear"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mathScope.clearCanvas()
                        }
                    }

                    // Solve button
                    Rectangle {
                        implicitWidth: solveLbl.implicitWidth + 22
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: (mathScope.strokes.length > 0 && !mathScope.solving)
                            ? (solveMouse.containsMouse ? Theme.mint : Theme.cyan)
                            : Theme.bgElevated

                        Text {
                            id: solveLbl
                            anchors.centerIn: parent
                            text: mathScope.solving ? "Solving..." : "Solve Doodle"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: (mathScope.strokes.length > 0 && !mathScope.solving) ? Theme.bgDeep : Theme.textMuted
                        }
                        MouseArea {
                            id: solveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mathScope.solveDoodle()
                        }
                    }
                }

                // Quick typed expression bar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: Theme.radiusPill
                    color: Theme.bgElevated

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: "="
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                            color: Theme.cyan
                        }

                        TextInput {
                            id: exprInput
                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.textPrimary
                            text: mathScope.typedExpr
                            onTextChanged: mathScope.typedExpr = text
                            Keys.onEscapePressed: mathScope.open = false
                            Keys.onReturnPressed: {
                                if (mathScope.typedResult !== "") {
                                    mathScope.copyText(mathScope.typedResult)
                                } else if (mathScope.strokes.length > 0) {
                                    mathScope.solveDoodle()
                                }
                            }
                            Keys.onPressed: (ev) => {
                                if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_Z) {
                                    mathScope.undoStroke()
                                    ev.accepted = true
                                } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L) {
                                    mathScope.clearCanvas()
                                    ev.accepted = true
                                }
                            }

                            Text {
                                anchors.fill: parent
                                text: "Type quick math (e.g. 24 * 1.23) or doodle below..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.textMuted
                                visible: parent.text.length === 0
                            }
                        }

                        Rectangle {
                            visible: mathScope.typedResult !== ""
                            implicitWidth: typedValLbl.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: Theme.bgHover
                            border.width: 1
                            border.color: Theme.mint

                            Text {
                                id: typedValLbl
                                anchors.centerIn: parent
                                text: mathScope.copiedFeedback ? "Copied!" : ("= " + mathScope.typedResult)
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.mint
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mathScope.copyText(mathScope.typedResult)
                            }
                        }
                    }
                }

                // Drawing canvas
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusPill
                    color: Theme.bgDeep
                    border.width: 1
                    border.color: Theme.borderSubtle
                    clip: true

                    Canvas {
                        id: doodleCanvas
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.fillStyle = Theme.bgDeep
                            ctx.fillRect(0, 0, width, height)

                            // Subtle dot grid
                            ctx.fillStyle = "rgba(216, 226, 236, 0.08)"
                            for (var gx = 24; gx < width; gx += 24) {
                                for (var gy = 24; gy < height; gy += 24) {
                                    ctx.fillRect(gx, gy, 1.5, 1.5)
                                }
                            }

                            ctx.strokeStyle = Theme.textPrimary
                            ctx.lineWidth = 3.2
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            function drawPath(pts) {
                                if (!pts || pts.length === 0) return
                                ctx.beginPath()
                                ctx.moveTo(pts[0].x, pts[0].y)
                                if (pts.length === 1) {
                                    ctx.lineTo(pts[0].x + 0.1, pts[0].y + 0.1)
                                } else {
                                    for (var i = 1; i < pts.length; i++) {
                                        ctx.lineTo(pts[i].x, pts[i].y)
                                    }
                                }
                                ctx.stroke()
                            }

                            for (var s = 0; s < mathScope.strokes.length; s++) {
                                drawPath(mathScope.strokes[s])
                            }
                            drawPath(mathScope.currentStroke)
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: mathScope.strokes.length === 0 && mathScope.currentStroke.length === 0
                        text: "Draw equations, fractions, integrals, or quick diagrams here"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textMuted
                        opacity: 0.65
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.CrossCursor

                        onPressed: (mouse) => {
                            mathScope.currentStroke = [{ x: mouse.x, y: mouse.y }]
                            doodleCanvas.requestPaint()
                        }
                        onPositionChanged: (mouse) => {
                            if (!pressed) return
                            var next = mathScope.currentStroke.slice()
                            next.push({ x: mouse.x, y: mouse.y })
                            mathScope.currentStroke = next
                            doodleCanvas.requestPaint()
                        }
                        onReleased: {
                            if (mathScope.currentStroke.length > 0) {
                                var all = mathScope.strokes.slice()
                                all.push(mathScope.currentStroke)
                                mathScope.strokes = all
                                mathScope.currentStroke = []
                                doodleCanvas.requestPaint()
                            }
                        }
                    }
                }

                // Solution / status footer
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 68
                    radius: Theme.radiusPill
                    color: Theme.bgElevated
                    border.width: mathScope.solveError !== "" ? 1 : (mathScope.solvedResult !== "" ? 1 : 0)
                    border.color: mathScope.solveError !== "" ? Theme.coral : Theme.cyan

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: mathScope.solveError !== "" ? Theme.coral : (mathScope.solvedResult !== "" ? Theme.textPrimary : Theme.textMuted)
                                text: {
                                    if (mathScope.solving) return "Reading doodle with Gemini Vision..."
                                    if (mathScope.solveError !== "") return mathScope.solveError
                                    if (mathScope.parsedExpr !== "") return mathScope.parsedExpr + (mathScope.solvedResult !== "" ? ("  =  " + mathScope.solvedResult) : "")
                                    if (mathScope.solvedResult !== "") return "= " + mathScope.solvedResult
                                    return "Draw a problem and click Solve Doodle (or press Enter)"
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                visible: mathScope.solvedSteps !== "" || !mathScope.solving
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                                text: mathScope.solvedSteps !== ""
                                    ? mathScope.solvedSteps
                                    : "Ctrl+Z undo · Ctrl+L clear · Esc close"
                            }
                        }

                        Rectangle {
                            visible: mathScope.solvedResult !== ""
                            implicitWidth: copyResLbl.implicitWidth + 16
                            implicitHeight: 28
                            radius: Theme.radiusPill
                            color: copyResMouse.containsMouse ? Theme.bgHover : Theme.bgGlass
                            border.width: 1
                            border.color: Theme.mint

                            Text {
                                id: copyResLbl
                                anchors.centerIn: parent
                                text: mathScope.copiedFeedback ? "Copied!" : "Copy"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.mint
                            }
                            MouseArea {
                                id: copyResMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mathScope.copyText(mathScope.solvedResult)
                            }
                        }
                    }
                }
            }
        }
    }
}
