import QtQuick
import Quickshell
import Quickshell.Io
import qs.bar
import qs.theme

Scope {
    id: root

    required property var launcher
    required property var switcher
    property bool open: false
    readonly property alias saved: saved
    readonly property alias pictures: pictures
    readonly property var savedLook: [BarStyle.style, launcher.style, Notifs.style, SessionStyle.lock, SessionStyle.power]
    readonly property string activeTheme: Themes.list.find(t => t.name === Base16.scheme)?.id ?? ""
    readonly property var wanted: [...new Set(Array.from(Quickshell.screens).map(screen => setOf(activeTheme, screen)))]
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

    // the name of the pictures for a theme and a screen
    function setOf(theme, screen) {
        return `${theme || "none"} ${screen?.width ?? 0}x${screen?.height ?? 0}`;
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

    onWantedChanged: prepare.restart()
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

    Pictures {
        id: pictures

        wanted: root.wanted
    }

    // the pictures are ready before they are asked for, also after a new theme or screen
    Timer {
        id: prepare

        interval: 15000
        running: true
        onTriggered: root.wanted.forEach(set => pictures.request(set, root.savedLook, false))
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
