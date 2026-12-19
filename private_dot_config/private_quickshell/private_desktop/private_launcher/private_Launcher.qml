import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool loaded: false
    property bool closing: false
    property string mode: "apps"
    // style name to the file in styles/; the choice applies the next time the launcher opens
    readonly property var styles: ({
        capsule: "Capsule",
        chamfer: "Chamfer",
        drawer: "Drawer",
        launchpad: "Launchpad",
        orrery: "Orrery",
        sidecar: "Sidecar"
    })
    readonly property string style: styleState.style

    function setStyle(name) {
        if (!(name in styles)) return;
        styleState.style = name;
        if (styleFile.ready) styleFile.writeAdapter();
    }

    function request(next) {
        if (loaded && !closing && mode === next) {
            closing = true;
            return;
        }
        mode = next;
        closing = false;
        loaded = true;
    }

    IpcHandler {
        target: "launcher"

        function open(mode: string): void {
            root.request(mode);
        }

        function setStyle(name: string): void {
            root.setStyle(name);
        }

        function getStyle(): string {
            return root.style;
        }
    }

    FileView {
        id: styleFile

        property bool ready: false

        path: Quickshell.statePath("launcher-style.json")
        blockWrites: true
        printErrors: false
        onLoaded: ready = true
        onLoadFailed: ready = true

        JsonAdapter {
            id: styleState

            property string style: "drawer"
        }
    }

    LazyLoader {
        active: root.loaded

        LauncherWindow {
            launcher: root
        }
    }
}
