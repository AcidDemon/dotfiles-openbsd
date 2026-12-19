pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Styles of the lock screen and the power menu, name to file in lock/ and power/.
// A style that has no file yet can be chosen and is remembered; classic stands in for it.
Singleton {
    id: root

    readonly property var lockFiles: ({ capsule: "Capsule", chamfer: "Chamfer", classic: "LockSurface", launchpad: "Launchpad", orrery: "Orrery", sidecar: "Sidecar", tag: "ChamferTag" })
    readonly property var powerFiles: ({ capsule: "Capsule", chamfer: "Chamfer", classic: "PowerWindow", launchpad: "Launchpad", orrery: "Orrery", sidecar: "Sidecar" })
    readonly property string lock: saved.lock
    readonly property string power: saved.power
    readonly property string lockFile: fileOf(lockFiles, lock)
    readonly property string powerFile: fileOf(powerFiles, power)

    // own keys only, or a name like "constructor" would find something too
    function fileOf(files, name) {
        return files.hasOwnProperty(name) ? files[name] : files.classic;
    }

    function save(lock, power) {
        saved.lock = lock;
        saved.power = power;
        file.writeAdapter();
    }

    FileView {
        id: file

        // not statePath(): the lock screen is a shell of its own and would look elsewhere
        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/quickshell/session-style.json`
        blockWrites: true
        printErrors: false
        // the lock screen picks its style once, right at the start
        Component.onCompleted: waitForJob()

        JsonAdapter {
            id: saved

            property string lock: "classic"
            property string power: "classic"
        }
    }
}
