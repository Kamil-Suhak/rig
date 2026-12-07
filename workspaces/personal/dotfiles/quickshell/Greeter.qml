import QtQuick
import Quickshell
import Quickshell.Services.Greetd
import "components"

ShellRoot {
    id: greeterRoot

    property string username: "kamils"
    property string password: ""
    property bool authenticating: false
    readonly property var sessionCmd: ["start-hyprland"]

    Timer {
        id: authSafetyTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (greeterRoot.authenticating) {
                greeterRoot.authenticating = false
                try { Greetd.cancelSession() } catch (e) {}
            }
        }
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                Greetd.respond(greeterRoot.password)
                greeterRoot.password = ""
            }
        }
        function onReadyToLaunch() {
            authSafetyTimer.stop()
            greeterRoot.authenticating = false
            greeterRoot.password = ""
            Greetd.launch(greeterRoot.sessionCmd)
        }
        function onAuthFailure(message) {
            authSafetyTimer.stop()
            greeterRoot.authenticating = false
            greeterRoot.password = ""
            try { Greetd.cancelSession() } catch (e) {}
            authSurface.triggerFail()
        }
    }

    function submitLogin() {
        if (authenticating || password.length === 0 || !Greetd.available) return
        authenticating = true
        authSafetyTimer.restart()
        Greetd.createSession(username)
    }

    FloatingWindow {
        visible: true
        title: "Greeter"
        color: "#0b101b"

        AuthLockSurface {
            id: authSurface
            anchors.fill: parent
            password: greeterRoot.password
            authenticating: greeterRoot.authenticating
            onPasswordChanged: {
                if (greeterRoot.password !== password) greeterRoot.password = password
            }
            onSubmit: greeterRoot.submitLogin()
        }
    }
}
