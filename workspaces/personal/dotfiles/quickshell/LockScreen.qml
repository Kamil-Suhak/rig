import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "components"

Scope {
    id: lockScope

    PersistentProperties {
        id: lockState
        reloadableId: "lockScreenState"
        property bool locked: false
    }

    property alias locked: lockState.locked
    property bool unlocking: false
    property string password: ""
    property bool explicitSubmit: false
    property bool pendingAutoCheck: false

    signal authFailed()

    IpcHandler {
        target: "lock"
        function lock(): void {
            autoCheckTimer.stop()
            unlockTimer.stop()
            lockScope.unlocking = false
            lockScope.pendingAutoCheck = false
            lockScope.explicitSubmit = false
            lockScope.password = ""
            lockScope.locked = true
        }
    }

    onPasswordChanged: {
        if (!locked) return
        if (password.length === 0) {
            autoCheckTimer.stop()
            pendingAutoCheck = false
            return
        }
        if (pam.active) {
            pendingAutoCheck = true
        } else {
            autoCheckTimer.restart()
        }
    }

    Timer {
        id: autoCheckTimer
        interval: 220
        repeat: false
        onTriggered: lockScope.runPamCheck(false)
    }

    Timer {
        id: unlockTimer
        interval: 280
        repeat: false
        onTriggered: {
            lockScope.locked = false
            lockScope.unlocking = false
            lockScope.password = ""
        }
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "login"
        user: "kamils"

        onResponseRequiredChanged: {
            if (responseRequired) {
                respond(lockScope.password)
            }
        }

        onCompleted: (result) => {
            var wasExplicit = lockScope.explicitSubmit
            lockScope.explicitSubmit = false

            if (result === PamResult.Success) {
                autoCheckTimer.stop()
                lockScope.pendingAutoCheck = false
                lockScope.unlocking = true
                unlockTimer.restart()
                return
            }

            if (lockScope.pendingAutoCheck && lockScope.password.length > 0 && !wasExplicit) {
                lockScope.pendingAutoCheck = false
                lockScope.runPamCheck(false)
                return
            }
            lockScope.pendingAutoCheck = false

            if (wasExplicit) {
                lockScope.password = ""
                lockScope.authFailed()
            }
        }
    }

    function runPamCheck(explicit) {
        if (!locked || password.length === 0) return
        if (pam.active) {
            if (explicit) explicitSubmit = true
            else pendingAutoCheck = true
            return
        }
        explicitSubmit = explicit
        pendingAutoCheck = false
        pam.start()
    }

    function submitUnlock() {
        autoCheckTimer.stop()
        runPamCheck(true)
    }

    WlSessionLock {
        id: sessionLock
        reloadableId: "sessionLock"
        locked: lockScope.locked

        WlSessionLockSurface {
            color: "transparent"

            AuthLockSurface {
                id: authSurface
                anchors.fill: parent
                password: lockScope.password
                authenticating: lockScope.explicitSubmit && pam.active
                unlocking: lockScope.unlocking
                onPasswordChanged: {
                    if (lockScope.password !== password) lockScope.password = password
                }
                onSubmit: lockScope.submitUnlock()

                Connections {
                    target: lockScope
                    function onAuthFailed() { authSurface.triggerFail() }
                    function onLockedChanged() {
                        if (lockScope.locked) authSurface.focusInput()
                    }
                }
            }
        }
    }
}
