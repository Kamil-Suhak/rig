import QtQuick
import ".."

Item {
    id: root

    property string password: ""
    property bool authenticating: false
    property bool failed: false
    property bool unlocking: false
    property bool entered: false
    readonly property bool showContent: entered && !unlocking

    Component.onCompleted: entered = true

    signal submit()

    function focusInput() {
        hiddenInput.forceActiveFocus()
    }

    function triggerFail() {
        failed = true
        shakeAnim.restart()
        failResetTimer.restart()
    }

    Timer {
        id: failResetTimer
        interval: 650
        onTriggered: root.failed = false
    }

    // GPU fragment shader Aurora waves (colors bound live from Theme.qml uniforms — no .qsb cache lag)
    ShaderEffect {
        id: auroraBg
        anchors.fill: parent
        property real uTime: 0
        property real uAspect: width / Math.max(1, height)
        property color uBgTop: Theme.lockBgTop
        property color uBgBot: Theme.lockBgBot
        property color uViolet: Theme.lockViolet
        property color uBlue: Theme.lockBlue
        property color uCyan: Theme.lockCyan
        property color uMint: Theme.lockMint
        fragmentShader: "../shaders/aurora.frag.qsb"

        opacity: root.showContent ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        NumberAnimation on uTime {
            running: root.visible && root.showContent
            from: 0
            to: 628.31853
            duration: 628319
            loops: Animation.Infinite
        }
    }

    // Hidden input capturing keystrokes with zero visible box or text
    TextInput {
        id: hiddenInput
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        text: root.password
        onTextChanged: {
            if (text !== root.password) root.password = text
        }
        Keys.onReturnPressed: root.submit()
        Keys.onEnterPressed: root.submit()
        Keys.onEscapePressed: {
            root.password = ""
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.focusInput()
    }

    // Centered Arch logo + password dots underneath (scales proportionally to display height)
    Item {
        id: centerCluster
        anchors.centerIn: parent
        readonly property real uiScale: Math.max(0.75, root.height / 810.0)
        readonly property real logoSize: Math.round(84 * uiScale)
        width: parent.width
        height: logoSize + Math.round(76 * uiScale)

        opacity: root.showContent ? 1.0 : 0.0
        scale: root.showContent ? 1.0 : 0.96
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        property real shakeX: 0

        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: centerCluster; property: "shakeX"; to: -14; duration: 45 }
            NumberAnimation { target: centerCluster; property: "shakeX"; to: 14; duration: 45 }
            NumberAnimation { target: centerCluster; property: "shakeX"; to: -10; duration: 45 }
            NumberAnimation { target: centerCluster; property: "shakeX"; to: 10; duration: 45 }
            NumberAnimation { target: centerCluster; property: "shakeX"; to: -5; duration: 40 }
            NumberAnimation { target: centerCluster; property: "shakeX"; to: 0; duration: 40 }
        }

        // Vector Arch Linux emblem
        Canvas {
            id: archLogo
            width: centerCluster.logoSize
            height: centerCluster.logoSize
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: centerCluster.shakeX
            anchors.top: parent.top
            anchors.topMargin: Math.round(12 * centerCluster.uiScale)
            opacity: root.authenticating ? 0.72 : 1.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            onWidthChanged: requestPaint()
            Connections {
                target: Theme
                function onTextPrimaryChanged() { archLogo.requestPaint() }
            }

            onPaint: {
                var ctx = getContext("2d")
                var s = width / 100.0
                ctx.clearRect(0, 0, width, height)
                ctx.save()
                ctx.scale(s, s)

                ctx.shadowColor = "rgba(14, 20, 27, 0.35)"
                ctx.shadowBlur = 14
                ctx.fillStyle = Theme.textPrimary.toString()

                // Official Arch Linux silhouette (normalized 0..100)
                ctx.beginPath()
                ctx.moveTo(50.0, 5.0)
                ctx.bezierCurveTo(46.0, 14.8, 43.6, 21.2, 39.2, 30.6)
                ctx.bezierCurveTo(41.9, 33.5, 45.2, 36.8, 50.6, 40.6)
                ctx.bezierCurveTo(44.8, 38.2, 40.9, 35.8, 37.9, 33.3)
                ctx.bezierCurveTo(32.3, 45.0, 23.5, 61.6, 5.6, 93.8)
                ctx.bezierCurveTo(19.6, 85.7, 30.5, 80.7, 40.7, 78.8)
                ctx.bezierCurveTo(40.3, 76.9, 40.0, 74.8, 40.0, 72.7)
                ctx.lineTo(40.0, 72.2)
                ctx.bezierCurveTo(40.2, 63.3, 44.8, 56.5, 50.3, 57.0)
                ctx.bezierCurveTo(55.8, 57.5, 60.0, 65.1, 59.8, 74.0)
                ctx.bezierCurveTo(59.8, 75.7, 59.6, 77.3, 59.3, 78.8)
                ctx.bezierCurveTo(69.3, 80.8, 80.1, 85.8, 94.0, 93.8)
                ctx.bezierCurveTo(91.3, 88.8, 88.9, 84.3, 86.5, 80.0)
                ctx.bezierCurveTo(82.8, 77.2, 79.0, 73.5, 71.2, 69.5)
                ctx.bezierCurveTo(76.6, 70.9, 80.4, 72.5, 83.4, 74.3)
                ctx.bezierCurveTo(59.7, 30.2, 57.8, 24.3, 50.0, 5.0)
                ctx.closePath()
                ctx.fill()
                ctx.restore()
            }
        }

        // Incremental ListModel so existing dots never recreate/flash on new characters
        ListModel {
            id: dotsModel
        }

        Connections {
            target: root
            function onPasswordChanged() {
                var targetCount = Math.min(root.password.length, 28)
                while (dotsModel.count < targetCount) {
                    dotsModel.append({})
                }
                while (dotsModel.count > targetCount) {
                    dotsModel.remove(dotsModel.count - 1)
                }
            }
        }

        // Password dots under the Arch logo (centered container so every dot animates smoothly on count change)
        Item {
            id: dotsContainer
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: centerCluster.shakeX
            anchors.top: archLogo.bottom
            anchors.topMargin: Math.round(28 * centerCluster.uiScale)
            width: parent.width
            height: Math.round(14 * centerCluster.uiScale)
            visible: dotsModel.count > 0

            readonly property real dotSize: Math.round(8 * centerCluster.uiScale)
            readonly property real dotSpacing: Math.round(10 * centerCluster.uiScale)
            readonly property real stride: dotSize + dotSpacing
            readonly property real totalWidth: dotsModel.count > 0 ? (dotsModel.count * stride - dotSpacing) : 0
            readonly property real startX: (width - totalWidth) / 2

            Repeater {
                model: dotsModel
                delegate: Rectangle {
                    required property int index
                    width: dotsContainer.dotSize
                    height: dotsContainer.dotSize
                    radius: dotsContainer.dotSize / 2
                    y: (dotsContainer.height - height) / 2
                    x: dotsContainer.startX + index * dotsContainer.stride
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    color: root.failed
                        ? Theme.coral
                        : (root.authenticating ? Theme.cyan : Theme.textPrimary)
                    Behavior on color { ColorAnimation { duration: 140 } }

                    scale: 0.15
                    opacity: 0.0
                    Component.onCompleted: {
                        scale = 1.0
                        opacity = 1.0
                    }
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }
            }
        }
    }
}
