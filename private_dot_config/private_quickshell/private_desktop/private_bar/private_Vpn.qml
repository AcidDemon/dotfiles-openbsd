pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "Parse.js" as Parse

// The tunnels that are up, from the kernel's links every 10 s, and Tailscale's own status, read only while a card
// shows it. Waybar's vpn.sh names one tunnel; this keeps all of them.
Singleton {
    id: root

    // Parse.tunnels
    property var links: []
    readonly property var wireguard: links.filter(l => l.kind === "wireguard")
    readonly property var tailscale: links.find(l => l.kind === "tailscale") ?? null
    // the bar's tint: WireGuard first, as when the bar showed one tunnel
    readonly property string kind: wireguard.length ? "wireguard" : tailscale ? "tailscale" : "down"
    readonly property string label: links.map(l => l.kind === "tailscale" ? "TS" : l.dev).join(" · ")
    // Parse.tailscale, null until a card asked
    property var status: null

    function refresh() {
        linksProc.running = true;
    }

    function askTailscale() {
        if (Tools.tailscale) statusProc.running = true;
    }

    Timer {
        interval: 10000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: linksProc.running = true
    }

    Process {
        id: linksProc

        command: [Tools.ip, "-j", "-d", "addr", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.links = Parse.tunnels(text)
        }
    }

    Process {
        id: statusProc

        command: [Tools.tailscale, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root.status = Parse.tailscale(text, Date.now())
        }
    }
}
