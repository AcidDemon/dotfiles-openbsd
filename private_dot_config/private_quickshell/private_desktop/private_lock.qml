// openbsd: Mesa there has no Wayland EGL platform, so Qt Quick renders in software
//@ pragma Env QT_QUICK_BACKEND = software
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.lock

// Runs as its own process (qs-lock), so a restart of the bar can never touch an active lock.
ShellRoot {
    id: root

    property string password: ""
    property string status: ""
    property bool failed: false
    property int attempts: 0
    property bool unlocking: false
    property bool capsLock: false

    function submit() {
        if (auth.running || password === "") return;
        failed = false;
        status = "";
        auth.running = true;
    }

    // freebsd: no caps-lock led in sysfs, so it is read off the typed letter (shift inverts caps)
    function checkCapsLock(event) {
        if (event.key === Qt.Key_CapsLock) capsLock = !capsLock;
        else if (event.text.toUpperCase() !== event.text.toLowerCase()) capsLock = (event.text === event.text.toUpperCase()) !== !!(event.modifiers & Qt.ShiftModifier);
    }

    // openbsd: no PAM. The quickshell port ships a setgid auth helper that checks
    // the password with BSD Auth, as swaylock does; it reads one line and exits 0 or 1.
    Process {
        id: auth

        command: ["/usr/local/libexec/quickshell-bsdauth"]
        stdinEnabled: true

        onStarted: write(root.password + "\n")
        onExited: exitCode => {
            if (exitCode === 0) {
                root.unlocking = true;
                unlockTimer.start();
                return;
            }
            root.attempts += 1;
            root.failed = true;
            root.status = exitCode === 1 ? `Authentication failed (${root.attempts})` : "Authentication error";
            root.password = "";
        }
    }

    // the fade-out plays before the compositor reveals the desktop
    Timer {
        id: unlockTimer

        interval: 280
        onTriggered: {
            lock.locked = false;
            quitTimer.start();
        }
    }

    Timer {
        id: quitTimer

        interval: 100
        onTriggered: Qt.quit()
    }

    WlSessionLock {
        id: lock

        locked: true

        WlSessionLockSurface {
            id: surface

            color: "black"

            LockSurface {
                anchors.fill: parent
                ctx: root
            }
        }
    }
}
