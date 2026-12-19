pragma Singleton

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // style name to the file in styles/
    readonly property var styles: ({
        capsule: "Capsule",
        chamfer: "Chamfer",
        classic: "Classic",
        launchpad: "Launchpad",
        orrery: "Orrery",
        sidecar: "Sidecar",
        slash: "Slash"
    })
    readonly property string style: saved.style
    // shown instead of the saved one while the style machine is open
    property string preview: ""
    readonly property string file: styles[preview || style] ?? "Classic"

    function setStyle(name) {
        if (!(name in styles)) return;
        saved.style = name;
        savedFile.writeAdapter();
    }

    IpcHandler {
        target: "bar"

        function setStyle(name: string): void {
            root.setStyle(name);
        }

        function getStyle(): string {
            return saved.style;
        }
    }

    FileView {
        id: savedFile

        path: Quickshell.statePath("bar-style.json")
        blockLoading: true
        blockWrites: true
        printErrors: false

        JsonAdapter {
            id: saved

            property string style: "classic"
        }
    }
}
