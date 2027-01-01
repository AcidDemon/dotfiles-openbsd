pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// openbsd: sndiod owns the sound card and apps play to it directly, PipeWire is just one more of its
// clients. Its controls as sndioctl names them: output.level, output.mute, input.level, input.mute and
// app/<name>.level per app. Shaped like the PipeWire nodes the readers knew: node.audio.volume and
// node.audio.muted, both writable.
Singleton {
    id: root

    // "output.level": 0.494, "app/firefox0.level": 1, ...
    property var values: ({})
    property var pending: ({})
    property var touched: ({})
    // apps have no mute control: muting sets the level to 0 and remembers it here
    property var saved: ({})
    // only replaced when an app comes or goes, so a slider being dragged keeps its delegate
    property var appKeys: []

    readonly property var output: node("output", "Speakers")
    readonly property var input: node("input", "Microphone")
    // ponytail: sndiod keeps an app's slot, and its level, after it stops playing, so this lists recent apps too
    readonly property var apps: appKeys.map(k => node(k, k.slice(4).replace(/\d+$/, "")))

    function node(prefix, name) {
        return {
            name: name,
            description: name,
            properties: { "application.name": name },
            audio: {
                get volume() {
                    return root.values[`${prefix}.level`] ?? 0;
                },
                set volume(v) {
                    root.set(`${prefix}.level`, Math.max(0, Math.min(1, v)));
                },
                get muted() {
                    const mute = root.values[`${prefix}.mute`];
                    return mute !== undefined ? mute === 1 : (root.values[`${prefix}.level`] ?? 0) === 0;
                },
                set muted(m) {
                    if (`${prefix}.mute` in root.values) {
                        root.set(`${prefix}.mute`, m ? 1 : 0);
                        return;
                    }
                    if (m) root.saved[prefix] = this.volume;
                    root.set(`${prefix}.level`, m ? 0 : (root.saved[prefix] || 1));
                }
            }
        };
    }

    function set(key, value) {
        values = Object.assign({}, values, { [key]: value });
        pending[key] = value;
        touched[key] = Date.now();
        flush.restart();
    }

    // "app/firefox0.level=1.000\t# changed", "output[0].level=0.494\t# added", "... # deleted"
    function parse(line) {
        const m = /^((?:[^/=]+\/)?[^.[=]+)(?:\[\d+\])?\.(level|mute)=([\d.]+)(?:\s+#\s*(\w+))?/.exec(line);
        if (!m) return;
        const key = `${m[1]}.${m[2]}`;
        const next = Object.assign({}, values);
        if (m[4] === "deleted") delete next[key];
        // our own writes come back in order; the older ones would pull a dragged slider back
        else if (Date.now() - (touched[key] ?? 0) < 500) return;
        else next[key] = parseFloat(m[3]);
        values = next;
        const apps = Object.keys(next).filter(k => k.startsWith("app/") && k.endsWith(".level")).map(k => k.slice(0, -6)).sort();
        if (apps.join() !== appKeys.join()) appKeys = apps;
    }

    // a drag sets many levels a second; one sndioctl per 40 ms
    Timer {
        id: flush

        interval: 40
        onTriggered: {
            const args = Object.keys(root.pending).map(k => `${k}=${k.endsWith(".mute") ? root.pending[k] : root.pending[k].toFixed(3)}`);
            root.pending = {};
            if (args.length) Quickshell.execDetached(["sndioctl", "-q", ...args]);
        }
    }

    Process {
        id: monitor

        // pictures.qml reads once, a monitor would outlive it
        command: Quickshell.env("QS_PICTURES_DIR") ? ["sndioctl"] : ["sndioctl", "-m"]
        running: true
        onStarted: {
            root.values = {};
            root.appKeys = [];
        }
        onExited: if (command.includes("-m")) restart.start()
        stdout: SplitParser {
            onRead: line => root.parse(line)
        }
    }

    // sndiod restarted, or not up yet
    Timer {
        id: restart

        interval: 2000
        onTriggered: monitor.running = true
    }
}
