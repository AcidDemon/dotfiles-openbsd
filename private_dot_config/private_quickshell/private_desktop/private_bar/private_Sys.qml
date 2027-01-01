pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "Parse.js" as Parse

Singleton {
    id: root

    property bool idleInhibited: false

    property real cpu: 0
    property var cpuUsage: []
    property real load: 0
    property var cpuPrevious: null
    property var mem: Parse.memInfo("")
    property var temp: null
    property var battery: null
    property var backlight: null

    property int backlightTarget: 0
    // picked in the bar's media card; while it runs, the bar, the lock screen and the notifications follow it
    property var chosen: null
    // shown instead of the real one in the style pictures
    property var samplePlayer: null
    readonly property var player: {
        if (samplePlayer) return samplePlayer;
        const players = Mpris.players.values;
        if (chosen && players.includes(chosen)) return chosen;
        const isProxy = p => p.dbusName.endsWith(".playerctld");
        const real = players.filter(p => !isProxy(p));
        // playerctld follows whatever was active last, often a muted browser video, while music plays elsewhere
        return real.find(p => p.isPlaying) ?? players.find(p => isProxy(p) && p.identity) ?? real[0] ?? null;
    }
    // openbsd: sndiod, see Sndio
    readonly property var sink: Sndio.output
    readonly property var source: Sndio.input

    // openbsd: no NetworkManager; qs-net (route and ifconfig) gives the uplink, shaped like the Networking objects the readers use
    property var net: null
    readonly property var netDevice: net?.kind ? { name: net.name, type: net.kind } : null
    readonly property var wifi: net?.kind === "wifi" ? { name: net.ssid, signalStrength: net.strength / 100 } : null
    readonly property int wifiStrength: Math.round((wifi?.signalStrength ?? 0) * 100)
    // systemd-run keeps apps out of this service's cgroup and away from Quickshell's Qt wrapper env
    function launch(args) {
        Quickshell.execDetached([Tools.systemdRun, "--user", "--collect", "--quiet", "--no-block", ...args]);
    }

    function setBacklight(percent) {
        backlightTarget = percent;
        backlightThrottle.start();
    }

    function refreshNet() {
        netProc.running = true;
    }

    function refreshPower() {
        batteryProc.running = true;
        backlightProc.running = true;
    }

    function stepBacklight(steps) {
        Quickshell.execDetached([Tools.brightnessctl, "set", steps > 0 ? `+${steps * 5}%` : `${-steps * 5}%-`]);
        // openbsd: no udev event for the backlight, so read it back
        udevDebounce.restart();
    }

    Timer {
        id: backlightThrottle

        interval: 40
        onTriggered: {
            Quickshell.execDetached([Tools.brightnessctl, "set", `${root.backlightTarget}%`]);
            udevDebounce.restart();
        }
    }

    // openbsd: no /proc; qs-procfs keeps linux-format copies of the files read here in Tools.proc, every 3 s
    Process {
        command: [Tools.procfs]
        running: true
    }

    FileView {
        id: statFile

        path: `${Tools.proc}/stat`
        onLoaded: {
            const samples = Parse.cpuSamples(text());
            if (root.cpuPrevious) {
                root.cpuUsage = Parse.cpuUsage(root.cpuPrevious, samples);
                root.cpu = root.cpuUsage[0].percent;
            }
            root.cpuPrevious = samples;
        }
    }

    FileView {
        id: loadFile

        path: `${Tools.proc}/loadavg`
        onLoaded: root.load = parseFloat(text())
    }

    FileView {
        id: memFile

        path: `${Tools.proc}/meminfo`
        // openbsd: no ZFS, so no ARC
        onLoaded: root.mem = Parse.memInfo(text(), "")
    }

    Timer {
        interval: 3000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            statFile.reload();
            loadFile.reload();
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            memFile.reload();
            netProc.running = true;
            tempProc.running = true;
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refreshPower()
    }

    Process {
        id: tempProc

        command: [Tools.temperature]
        stdout: StdioCollector {
            onStreamFinished: root.temp = Parse.temperature(text)
        }
    }

    Process {
        id: netProc

        command: [Tools.net]
        stdout: StdioCollector {
            onStreamFinished: root.net = Parse.net(text)
        }
    }

    Process {
        id: batteryProc

        command: [Tools.battery]
        stdout: StdioCollector {
            onStreamFinished: root.battery = Parse.battery(text)
        }
    }

    Process {
        id: backlightProc

        command: [Tools.brightnessctl, "-m"]
        stdout: StdioCollector {
            onStreamFinished: root.backlight = Parse.backlight(text)
        }
    }

    // openbsd: acpivout changes the backlight on the brightness keys itself, nothing tells the shell
    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: backlightProc.running = true
    }

    Timer {
        id: udevDebounce

        interval: 80
        onTriggered: root.refreshPower()
    }

    Process {
        command: [Tools.udevadm, "monitor", "--udev", "--subsystem-match=backlight", "--subsystem-match=power_supply"]
        // openbsd: no udev, the 30 s poll covers the charger
        running: Tools.udevadm !== ""
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("UDEV")) udevDebounce.restart();
            }
        }
    }
}
