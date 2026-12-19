import QtQuick
import Quickshell
import Quickshell.Io
import qs.bar

Scope {
    id: root

    required property var launcher
    required property var switcher
    property bool open: false
    readonly property alias saved: saved
    // anything else that takes the keyboard; opening it closes the machine
    readonly property bool blocked: (launcher.loaded && !launcher.closing) || Notifs.panelOpen || Power.open || switcher.open

    function show() {
        if (launcher.loaded) launcher.closing = true;
        Notifs.panelOpen = false;
        Power.open = false;
        switcher.open = false;
        open = true;
    }

    function spin() {
        show();
        spinDelay.restart();
    }

    function save() {
        file.writeAdapter();
    }

    function checkDay() {
        const today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        if (saved.day === today) return;
        if (saved.daily) lockState.running = true;
        else markDay();
    }

    function markDay() {
        saved.day = Qt.formatDate(new Date(), "yyyy-MM-dd");
        save();
    }

    onBlockedChanged: if (blocked) open = false
    onOpenChanged: if (!open) spinDelay.stop()

    IpcHandler {
        target: "styles"

        function toggle(): void {
            if (root.open) root.open = false;
            else root.show();
        }

        function spin(): void {
            root.spin();
        }
    }

    // long enough to see the wheels before they turn
    Timer {
        id: spinDelay

        interval: 450
        // reading item finishes the window if it is still being built
        onTriggered: loader.item.spin(false)
    }

    // a locked session keeps its spin for the next start
    Process {
        id: lockState

        command: [Tools.systemctl, "--user", "is-active", "--quiet", "qs-lock.service"]
        onExited: code => {
            if (code === 0) return;
            root.markDay();
            root.spin();
        }
    }

    FileView {
        id: file

        path: Quickshell.statePath("style-machine.json")
        blockWrites: true
        printErrors: false
        onLoaded: root.checkDay()
        onLoadFailed: root.checkDay()

        JsonAdapter {
            id: saved

            property bool daily: false
            property bool spinTheme: false
            // the last day the shell was started
            property string day: ""
        }
    }

    // built hidden in the background at startup, so it opens at once
    LazyLoader {
        id: loader

        loading: true

        MachineWindow {
            machine: root
        }
    }
}
