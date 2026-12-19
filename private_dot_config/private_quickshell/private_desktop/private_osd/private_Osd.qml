import QtQuick
import Quickshell
import Quickshell.Io
import qs.bar

Scope {
    id: root

    property string kind: ""
    property bool shown: false
    property bool loaded: false
    readonly property bool capsLock: capsLed.on
    readonly property bool numLock: numLed.on

    function show(newKind) {
        if (newKind === "brightness") Sys.refreshPower();
        kind = newKind;
        shown = true;
        hide.restart();
    }

    // the compositor keeps every keyboard's LEDs in step, so one per kind is enough
    component Led: FileView {
        property string kind
        property bool on: false
        property bool known: false

        printErrors: false
        onPathChanged: known = false
        onLoaded: {
            const now = text().trim() !== "0";
            if (known && now !== on) {
                on = now;
                root.show(kind);
            }
            on = now;
            known = true;
        }
    }

    onShownChanged: {
        if (shown) {
            unload.stop();
            loaded = true;
        } else {
            unload.restart();
        }
    }

    Timer {
        id: hide

        interval: 1000
        onTriggered: root.shown = false
    }

    Timer {
        id: unload

        interval: 260
        onTriggered: root.loaded = false
    }

    IpcHandler {
        target: "osd"

        function popup(kind: string): void {
            root.show(kind);
        }
    }

    Led {
        id: capsLed

        kind: "caps"
    }

    Led {
        id: numLed

        kind: "num"
    }

    Process {
        id: ledScan

        command: [Tools.leds]
        // openbsd: the keyboard LEDs are not readable without root, so no lock key popups
        running: Tools.leds !== ""
        stdout: StdioCollector {
            onStreamFinished: {
                const paths = text.split("\n");
                const pick = suffix => {
                    const led = paths.find(p => p.endsWith(suffix));
                    return led ? `${led}/brightness` : "";
                };
                capsLed.path = pick("::capslock");
                numLed.path = pick("::numlock");
            }
        }
    }

    // keyboards come and go
    Process {
        command: [Tools.udevadm, "monitor", "--udev", "--subsystem-match=leds"]
        running: Tools.udevadm !== ""
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("UDEV")) rescan.restart();
            }
        }
    }

    Timer {
        id: rescan

        interval: 500
        onTriggered: ledScan.running = true
    }

    // ponytail: LED changes raise no inotify or uevent, so poll
    Timer {
        interval: 200
        repeat: true
        running: capsLed.path !== "" || numLed.path !== ""
        onTriggered: {
            if (capsLed.path) capsLed.reload();
            if (numLed.path) numLed.reload();
        }
    }

    LazyLoader {
        active: root.loaded

        Variants {
            model: Quickshell.screens

            OsdWindow {
                required property ShellScreen modelData

                screen: modelData
                ctx: root
            }
        }
    }
}
