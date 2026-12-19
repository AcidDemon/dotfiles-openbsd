pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "Parse.js" as Parse

// The links NetworkManager has up, every interface's byte counters and rates, and the public addresses, which
// are asked for only while a card shows them.
Singleton {
    id: root

    // Parse.nmDevices: read at start, when the bar's link changes and while the card is open
    property var devices: ({})
    // Parse.wifiLinks
    property var wifi: ({})
    readonly property var uplinks: Parse.uplinks(devices)
    // the uplink with the default route
    readonly property string uplink: uplinks[0] ?? ""
    // Parse.netDev and Parse.netRates of every interface, every 3 s
    property var counters: ({})
    property var rates: ({})
    property real countedAt: 0
    property string public4: ""
    property string public6: ""
    property real publicAt: 0
    readonly property bool asking: public4Proc.running || public6Proc.running

    signal sampled

    function refresh() {
        devicesProc.running = true;
        wifiProc.running = true;
    }

    // ifconfig.me is the only place this sends anything to: once in 5 min at most
    function askPublic() {
        if (asking || publicAt > 0 && Date.now() - publicAt < 300000) return;
        publicAt = Date.now();
        public4Proc.running = true;
        public6Proc.running = true;
    }

    onUplinkChanged: {
        publicAt = 0;
        public4 = "";
        public6 = "";
    }
    Component.onCompleted: refresh()

    Connections {
        target: Sys

        function onNetDeviceChanged() {
            root.refresh();
        }
    }

    FileView {
        id: devFile

        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)

        path: `${Tools.proc}/net/dev`
        onLoaded: {
            const now = Date.now();
            const was = root.countedAt;
            const counters = Parse.netDev(text());
            if (was > 0) root.rates = Parse.netRates(root.counters, counters, (now - was) / 1000);
            root.counters = counters;
            root.countedAt = now;
            if (was > 0) root.sampled();
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: devFile.reload()
    }

    Process {
        id: devicesProc

        command: [Tools.nmcli, "-t", "-f", "GENERAL.DEVICE,GENERAL.TYPE,GENERAL.CONNECTION,CAPABILITIES.SPEED,IP4.ADDRESS,IP4.GATEWAY,IP4.ROUTE,IP4.DNS,IP6.ADDRESS,IP6.GATEWAY,IP6.DNS", "device", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.devices = Parse.nmDevices(text)
        }
    }

    Process {
        id: wifiProc

        command: [Tools.nmcli, "-t", "-e", "no", "-f", "IN-USE,DEVICE,FREQ,SIGNAL,SSID", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: root.wifi = Parse.wifiLinks(text)
        }
    }

    Process {
        id: public4Proc

        command: [Tools.curl, "-4", "-s", "--max-time", "3", "https://ifconfig.me/ip"]
        stdout: StdioCollector {
            onStreamFinished: root.public4 = Parse.publicIp(text)
        }
    }

    Process {
        id: public6Proc

        command: [Tools.curl, "-6", "-s", "--max-time", "3", "https://ifconfig.me/ip"]
        stdout: StdioCollector {
            onStreamFinished: root.public6 = Parse.publicIp(text)
        }
    }
}
