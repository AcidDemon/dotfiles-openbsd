pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "Parse.js" as Parse

// what the bar styles say and do alike, however they look
Singleton {
    readonly property bool playing: Sys.player?.isPlaying ?? false
    readonly property string playerName: Sys.player?.desktopEntry || (Sys.player?.identity ?? "").toLowerCase()
    readonly property string playerIcon: playerName === "spotify" ? "󰓇" : "󰝚"
    readonly property string title: Sys.player?.trackTitle || (Sys.player?.identity ?? "")
    // the island notification style shows the new one itself
    readonly property var note: Notifs.style === "island" ? null : Notifs.note
    readonly property string bellTip: Notifs.count > 0 ? `${Notifs.count} Notification${Notifs.count === 1 ? "" : "s"}` : ""

    readonly property var sink: Sys.sink?.audio ?? null
    readonly property var source: Sys.source?.audio ?? null
    readonly property bool muted: sink?.muted ?? false
    readonly property bool micOff: source?.muted ?? true
    readonly property int volume: Math.round((sink?.volume ?? 0) * 100)
    readonly property int micVolume: Math.round((source?.volume ?? 0) * 100)
    readonly property string volumeIcon: {
        const props = Sys.sink?.properties ?? {};
        const formFactor = props["device.form-factor"] ?? props["device.icon-name"] ?? "";
        return muted ? "󰝟"
            : /headset/.test(formFactor) ? "󰋎"
            : /headphone/.test(formFactor) ? "󰋋"
            : Parse.iconFor(volume, ["󰕿", "󰖀", "󰕾"]);
    }
    readonly property string micIcon: !source ? "󰍮" : micOff ? "󰍭" : "󰍬"
    readonly property int brightness: Sys.backlight?.percent ?? 0
    readonly property string brightnessIcon: Parse.iconFor(brightness, ["󰃞", "󰃟", "󰃠"])

    readonly property string netIcon: !Sys.netDevice ? "󰤭" : Sys.wifi ? Parse.iconFor(Sys.wifiStrength, ["󰤟", "󰤢", "󰤥", "󰤨"]) : "󰈀"
    readonly property string vpnKind: Vpn.kind

    readonly property int charge: Sys.battery?.capacity ?? 0
    readonly property bool charging: Sys.battery?.status === "Charging"
    readonly property bool batteryLow: !charging && charge <= 30
    readonly property bool batteryCritical: !charging && charge <= 15
    // Discharging, not !charging: before qs-battery first answers, charge reads 0
    readonly property bool batteryAlarm: Sys.battery?.status === "Discharging" && charge <= 15
    onBatteryAlarmChanged: if (batteryAlarm) Quickshell.execDetached([Tools.notifySend, "-a", "Battery", "-u", "critical", "Battery low", `${charge} % left, plug in`])
    readonly property string batteryIcon: Parse.iconFor(charge, ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"])

    readonly property var trayItems: SystemTray.items.values.filter(item => item.status !== Status.Passive)

    function trackScrolled(steps) {
        if (steps > 0) Sys.player.next();
        else Sys.player.previous();
    }

    function volumeClicked(button) {
        if (button === Qt.MiddleButton) Quickshell.execDetached([Tools.pavucontrol]);
        else if (button === Qt.LeftButton && sink) sink.muted = !muted;
    }

    function volumeScrolled(steps) {
        if (sink) sink.volume = Math.max(0, Math.min(1, sink.volume + steps * 0.05));
    }

    function micClicked() {
        if (source) source.muted = !source.muted;
    }

    function bellClicked(button) {
        if (button === Qt.LeftButton) Notifs.panelOpen = !Notifs.panelOpen;
        else if (button === Qt.RightButton) Notifs.toggleDnd();
    }
}
