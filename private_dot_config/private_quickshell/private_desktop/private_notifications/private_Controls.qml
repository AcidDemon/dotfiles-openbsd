import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.bar
import "../bar/Parse.js" as Parse

// Everything a panel style can switch or slide. Toggles are addressed by id, so a style repeats over
// `ids` and binds to glyph(id), title(id), status(id), on(id) and available(id); all of them update live.
Scope {
    id: root

    readonly property var ids: ["wifi", "bluetooth", "vpn", "dnd", "night", "screenshot"]

    readonly property bool hasVolume: Sys.sink?.audio != null
    readonly property real volume: Sys.sink?.audio?.volume ?? 0
    readonly property bool muted: Sys.sink?.audio?.muted ?? false
    readonly property bool hasMic: Sys.source?.audio != null
    readonly property real micVolume: Sys.source?.audio?.volume ?? 0
    readonly property bool micMuted: Sys.source?.audio?.muted ?? false
    // the laptop's panel; false on a desktop
    readonly property bool hasBrightness: Sys.backlight !== null
    readonly property real brightness: (Sys.backlight?.percent ?? 0) / 100
    // one per playing app; read and write stream.audio.volume and stream.audio.muted
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio)

    readonly property var player: Sys.player
    readonly property bool playing: player?.isPlaying ?? false
    // seconds
    readonly property real mediaLength: player?.lengthSupported ? player.length : 0
    property real mediaPosition: 0

    // openbsd: no NetworkManager and no Bluetooth stack. Wi-Fi comes from Sys.net (qs-net) and the
    // WireGuard tunnels from Vpn; with no adapter the Bluetooth tile reports itself unavailable
    readonly property string tunnel: Vpn.wireguard.map(l => l.dev).join(", ")
    property bool nightLight: false
    readonly property bool wifiEnabled: Sys.net?.wifiOn ?? false
    readonly property string wifiName: Sys.net?.ssid ?? ""
    readonly property var adapter: null
    readonly property var btConnected: []

    function glyph(id) {
        switch (id) {
        case "wifi": return wifiEnabled ? "󰖩" : "󰖪";
        case "bluetooth": return adapter?.enabled ? "󰂯" : "󰂲";
        case "vpn": return "󰖂";
        case "dnd": return Notifs.dnd ? "󰂛" : "󰂚";
        case "night": return "󰌵";
        case "screenshot": return "󰹑";
        case "mic": return micMuted ? "󰍭" : "󰍬";
        }
        return "";
    }

    function title(id) {
        return ({ wifi: "Wi-Fi", bluetooth: "Bluetooth", vpn: "VPN", dnd: "Do Not Disturb", night: "Night Light", screenshot: "Screenshot", mic: "Microphone" })[id] ?? "";
    }

    function status(id) {
        switch (id) {
        // Wi-Fi only; a cable shows in the bar's network group
        case "wifi": return !wifiEnabled ? "Off" : wifiName || "Not connected";
        case "bluetooth":
            return !adapter ? "Unavailable"
                : !adapter.enabled ? "Off"
                : btConnected.length === 1 ? btConnected[0].name
                : btConnected.length > 1 ? `${btConnected.length} devices`
                : "On";
        case "vpn": return tunnel || (Vpn.tailscale ? "Off · Tailscale up" : "Off");
        case "dnd": return Notifs.dnd ? "On" : "Off";
        case "night": return nightLight ? "On" : "Off";
        case "screenshot": return "Select area";
        case "mic": return !hasMic ? "Unavailable" : micMuted ? "Muted" : "On";
        }
        return "";
    }

    function on(id) {
        switch (id) {
        case "wifi": return wifiEnabled;
        case "bluetooth": return adapter?.enabled ?? false;
        // WireGuard only, so Tailscale never makes it look on
        case "vpn": return tunnel !== "";
        case "dnd": return Notifs.dnd;
        case "night": return nightLight;
        case "mic": return hasMic && !micMuted;
        }
        return false;
    }

    function available(id) {
        return id === "bluetooth" ? adapter !== null : id === "mic" ? hasMic : true;
    }

    function toggle(id) {
        switch (id) {
        case "wifi":
            Quickshell.execDetached([Tools.wifiToggle]);
            wifiDelay.restart();
            break;
        case "bluetooth": if (adapter) adapter.enabled = !adapter.enabled; break;
        case "vpn": vpnToggle.running = true; break;
        case "dnd": Notifs.toggleDnd(); break;
        case "night":
            Quickshell.execDetached([Tools.nightlight]);
            refreshDelay.restart();
            break;
        case "screenshot": launch([Tools.screenshot]); break;
        case "mic": if (hasMic) Sys.source.audio.muted = !Sys.source.audio.muted; break;
        }
    }

    // the settings app behind a toggle, opened with a right click
    function configure(id) {
        if ((id === "wifi" || id === "vpn") && Tools.nmEditor) launch([Tools.nmEditor]);
        else if (id === "bluetooth" && Tools.bluemanManager) launch([Tools.bluemanManager]);
    }

    function setVolume(value) {
        if (hasVolume) Sys.sink.audio.volume = value;
    }

    function toggleMute() {
        if (hasVolume) Sys.sink.audio.muted = !Sys.sink.audio.muted;
    }

    function setMicVolume(value) {
        if (hasMic) Sys.source.audio.volume = value;
    }

    function setBrightness(value) {
        Sys.setBacklight(Math.round(value * 100));
    }

    function streamName(stream) {
        return stream.properties["application.name"] ?? stream.description ?? stream.name;
    }

    function openMixer() {
        launch([Tools.pwvucontrol]);
    }

    function launch(command) {
        Sys.launch(["--", ...command]);
        Notifs.panelOpen = false;
    }

    PwObjectTracker {
        objects: root.streams
    }

    // players announce jumps but not the passing of time
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: Notifs.panelOpen && root.player !== null
        onTriggered: root.mediaPosition = root.player?.position ?? 0
    }

    Timer {
        id: refreshDelay

        interval: 300
        onTriggered: statusProc.running = true
    }

    Process {
        id: statusProc

        running: true
        command: [Tools.systemctl, "--user", "is-active", "sunsetr.service"]
        stdout: StdioCollector {
            onStreamFinished: root.nightLight = text.trim() === "active"
        }
    }

    // openbsd: the interface comes up a moment after ifconfig returns
    Timer {
        id: wifiDelay

        interval: 1500
        onTriggered: Sys.refreshNet()
    }

    // openbsd: qs-vpn-toggle brings a wg(4) interface or Tailscale up or down through doas
    Process {
        id: vpnToggle

        command: [Tools.vpnToggle]
        onExited: Vpn.refresh()
    }

    // a tunnel can also come and go elsewhere while the panel is open
    Timer {
        interval: 5000
        repeat: true
        running: Notifs.panelOpen
        onTriggered: Vpn.refresh()
    }
}
