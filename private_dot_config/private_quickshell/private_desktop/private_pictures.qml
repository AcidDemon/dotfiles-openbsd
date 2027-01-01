//@ pragma ShellId style-pictures

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.bar
import qs.launcher
import qs.lock
import qs.notifications
import qs.power
import qs.theme
import "styles/Reels.js" as Reels

// Draws every style once, as it looks on a screen of the given size, and saves the pictures for the style machine.
// Runs as its own process (qs-style-pictures), so the shell never stutters and nothing in here can act on it.
ShellRoot {
    id: root

    readonly property var size: Quickshell.env("QS_PICTURES_SIZE").split("x").map(Number)
    readonly property string folder: Quickshell.env("QS_PICTURES_DIR")
    readonly property var made: Quickshell.env("QS_PICTURES_MADE").split(" ")
    // the styles in use, drawn first and then outwards from them
    readonly property var look: Quickshell.env("QS_PICTURES_LOOK").split(" ")
    // no name, or the panels would hang from the bars drawn beside them
    readonly property var screen: ({ name: "", width: size[0], height: size[1] })
    readonly property real shrink: Math.min(1, Reels.pictureWidth / size[0])
    property int working: 5

    function queue(part) {
        const ring = Reels.ring(part), from = Math.max(0, ring.indexOf(look[part]));
        const away = i => Math.min(Reels.mod(i - from, ring.length), Reels.mod(from - i, ring.length));
        return ring.map((style, i) => ({ style, away: away(i) })).sort((a, b) => a.away - b.away)
            .map(entry => entry.style).filter(style => !made.includes(Reels.picture(part, style)));
    }

    function sampleNotifications() {
        const now = Date.now();
        const list = [
            ["Timer", "alarm-clock", 2, 0, "Tea", "Your 4 min timer is done."],
            ["Signal", "signal-desktop", 1, 3, "Mara", "I can bring the spare harness", ["Reply", "Mark as read"]],
            ["Signal", "signal-desktop", 1, 4, "Mara", "Are we still on for the climbing gym at 7?"],
            ["Firefox", "firefox", 1, 14, "Download complete", "quickshell.tar.gz (2.1 MB)", ["Open"]],
            ["Thunderbird", "thunderbird", 1, 61, "Your invoice", "The invoice for last month is ready."],
            ["System", "system-software-update", 0, 97, "Updates available", "12 packages can be upgraded."]
        ];
        list.forEach((row, i) => Notifs.arrivals[i + 1] = now - row[3] * 60000);
        Notifs.sample = list.map(([appName, appIcon, urgency, age, summary, body, actions], i) => ({
            id: i + 1, appName, appIcon, urgency, summary, body, image: "", desktopEntry: "", expireTimeout: -1, hints: {},
            transient: false, resident: false, actions: (actions ?? []).map(text => ({ identifier: text, text }))
        }));
    }

    // a bar without a track has a gap where it would be
    function samplePlayer() {
        const cover = `<svg xmlns="http://www.w3.org/2000/svg" width="300" height="300"><rect width="300" height="300" fill="${Base16.base0E}"/>`
            + `<circle cx="150" cy="190" r="90" fill="${Base16.base09}"/><rect y="190" width="300" height="110" fill="${Base16.base0D}"/></svg>`;
        Sys.samplePlayer = {
            identity: "Spotify", desktopEntry: "spotify", dbusName: "", isPlaying: true, playbackState: MprisPlaybackState.Playing,
            trackTitle: "Weightless", trackArtist: "Marconi Union", trackAlbum: "Weightless",
            trackArtUrl: "data:image/svg+xml;utf8," + encodeURIComponent(cover),
            length: 485, lengthSupported: true, position: 190, positionSupported: true, positionChanged: () => {},
            canControl: true, canGoNext: true, canGoPrevious: true, canSeek: true, canTogglePlaying: true,
            volume: 0.6, volumeSupported: true, shuffle: false, shuffleSupported: true, loopState: MprisLoopState.None, loopSupported: true
        };
    }

    Component.onCompleted: {
        sampleNotifications();
        samplePlayer();
        // its power menu is the only style that hangs from its own bar
        BarStyle.preview = "sidecar";
        for (const booth of [bars, launchers, panels, locks, menus]) booth.next();
    }

    QtObject {
        id: barHost

        readonly property var screen: Array.from(Quickshell.screens).find(s => s.width === root.size[0] && s.height === root.size[1]) ?? Quickshell.screens[0]
        readonly property bool compact: root.size[0] < 3000
        readonly property QtObject card: QtObject {
            readonly property bool wanted: false
            readonly property var target: null
            readonly property var panel: null

            function enter(cell) {}
            function leave(cell) {}
        }
    }

    Launcher {
        id: launcher
    }

    QtObject {
        id: lockContext

        property string password: ""
        readonly property string status: ""
        readonly property bool failed: false
        readonly property int attempts: 0
        readonly property bool unlocking: false
        readonly property bool capsLock: false
        readonly property int unread: 3
        readonly property string layout: "English (US)"
        readonly property string layoutCode: "us"

        function submit() {}
        function checkCapsLock() {}
    }

    // one part, one style after the other
    component Booth: Item {
        id: booth

        required property int part
        // file and properties of a style
        required property var source
        property var waiting: root.queue(part)
        property string style: ""

        function next() {
            loader.setSource("");
            if (waiting.length === 0) {
                root.working -= 1;
                if (root.working === 0) Qt.quit();
                return;
            }
            style = waiting[0];
            waiting = waiting.slice(1);
            const [file, properties] = source(style);
            loader.setSource(Qt.resolvedUrl(file), properties);
        }

        width: root.size[0]
        height: root.size[1]

        // what is behind a lock screen
        Rectangle {
            anchors.fill: parent
            visible: booth.part === 3
            color: "black"
        }

        Loader {
            id: loader

            x: booth.part === 0 && !(item?.flush ?? false) ? Theme.railMarginSide : 0
            y: booth.part === 0 && !(item?.flush ?? false) ? Theme.railMarginTop : item?.topMargin ?? 0
            width: booth.width - 2 * x
            height: booth.height - y
            onStatusChanged: {
                if (status === Loader.Ready) {
                    settled.seen = 0;
                    settled.restart();
                } else if (status === Loader.Error) {
                    Qt.callLater(booth.next);
                }
            }
        }

        // Its opening has played by then. Only time with frames in it counts: a style with many parts holds everything up
        // while it is built.
        FrameAnimation {
            id: settled

            property real seen: 0

            onTriggered: {
                seen += Math.min(frameTime, 0.05);
                if (seen < 1.5) return;
                stop();
                booth.grabToImage(result => {
                    shrunk.result = result;
                    shrunk.source = result.url;
                });
            }
        }

        // small text only survives being drawn in full size and made smaller afterwards
        Image {
            id: shrunk

            property var result

            width: booth.width * root.shrink
            height: booth.height * root.shrink
            onStatusChanged: if (status === Image.Ready) grabToImage(small => {
                const name = Reels.picture(booth.part, booth.style);
                // qs-style-pictures reads this line
                if (small.saveToFile(`${root.folder}/${name}.png`)) console.info(`picture ${name}`);
                source = "";
                result = null;
                booth.next();
            })
        }
    }

    // one clear pixel on top of everything: a window out of sight gets no frames, and nothing would move in it
    PanelWindow {
        anchors {
            top: true
            left: true
        }
        implicitWidth: 1
        implicitHeight: 1
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-style-pictures"

        Item {
            opacity: 0
            enabled: false

            Booth {
                id: bars

                part: 0
                height: Theme.railMarginTop + Theme.railHeight + 14
                source: style => [`bar/styles/${BarStyle.styles[style]}.qml`, { host: barHost }]
            }

            Booth {
                id: launchers

                part: 1
                source: style => ["launcher/LauncherHost.qml", { launcher: launcher, screen: root.screen, styleName: style, dimmed: false }]
            }

            Booth {
                id: panels

                part: 2
                source: style => ["notifications/CenterHost.qml", { screen: root.screen, styleName: style, closing: false }]
            }

            Booth {
                id: locks

                part: 3
                source: style => [`lock/${SessionStyle.lockFiles[style]}.qml`, { ctx: lockContext }]
            }

            Booth {
                id: menus

                part: 4
                source: style => [`power/${SessionStyle.powerFiles[style]}.qml`, { screen: root.screen }]
            }
        }
    }
}
