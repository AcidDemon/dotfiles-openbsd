//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.lock
import qs.theme

// Runs as its own process (qs-lock), so a restart of the bar can never touch an active lock.
ShellRoot {
    id: root

    property string password: ""
    property string status: ""
    property bool failed: false
    property int attempts: 0
    property bool unlocking: false
    property bool capsLock: false
    // written by the shell, which owns the notification server
    property int unread: 0
    // full name as niri reports it, like "English (US)"
    property string layout: ""
    // niri only reports names; the code in brackets wins, else the language's own
    readonly property string layoutCode: /\(([A-Za-z]{2,3})\)/.exec(layout)?.[1].toLowerCase() ?? ({ Danish: "dk", Dutch: "nl", English: "en", Finnish: "fi", French: "fr", German: "de", Italian: "it", Norwegian: "no", Polish: "pl", Portuguese: "pt", Russian: "ru", Spanish: "es", Swedish: "se" })[layout.split(" ")[0]] ?? layout.slice(0, 2).toLowerCase()

    function submit() {
        if (auth.running || password === "") return;
        failed = false;
        status = "";
        auth.running = true;
    }

    // openbsd: the keyboard LEDs are not readable, so caps lock is read off the typed letter (shift inverts it)
    function checkCapsLock(event) {
        if (event.key === Qt.Key_CapsLock) capsLock = !capsLock;
        else if (event.text.toUpperCase() !== event.text.toLowerCase()) capsLock = (event.text === event.text.toUpperCase()) !== !!(event.modifiers & Qt.ShiftModifier);
    }

    // openbsd: no PAM. The quickshell port ships a setgid helper that checks the password with
    // BSD Auth, as swaylock does; it reads one line and exits 0 (ok), 1 (wrong) or 2 (error)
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

    FileView {
        id: unreadFile

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/quickshell-lock-unread`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.unread = parseInt(text()) || 0
    }

    Process {
        command: ["niri", "msg", "-j", "keyboard-layouts"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const layouts = JSON.parse(text);
                    root.layout = layouts.names[layouts.current_idx] ?? "";
                } catch (e) {}
            }
        }
    }

    WlSessionLock {
        id: lock

        locked: true

        WlSessionLockSurface {
            id: surface

            color: "black"

            Loader {
                anchors.fill: parent
                focus: true
                // without a surface there would be no way to unlock, so classic steps in for a style that fails
                Component.onCompleted: {
                    for (const file of [SessionStyle.lockFile, "LockSurface"])
                        if (!item?.ctx) setSource(Qt.resolvedUrl(`lock/${file}.qml`), { ctx: root });
                }
            }
        }
    }
}
