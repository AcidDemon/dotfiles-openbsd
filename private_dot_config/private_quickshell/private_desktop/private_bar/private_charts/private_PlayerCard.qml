import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../notifications/Duration.js" as Duration
import "../../notifications/styles/sidecar" as Sidecar
import "../Parse.js" as Parse

// What plays: the cover and the track, where it is, the keys and the player's own volume, and with several players
// which one the bar follows.
Column {
    id: card

    // the family's tones, see Cards
    required property var look
    readonly property var player: Sys.player
    readonly property color accent: Base16.muted ? look.accent : Theme.accMedia
    readonly property real inner: 520
    // seconds, read while the card is open: players announce jumps but not the passing of time
    property real position: 0
    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property bool seekable: (player?.canSeek ?? false) && length > 0
    readonly property int volume: Math.round((player?.volume ?? 0) * 100)
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld"))

    function clock(seconds) {
        return Duration.formatClock(Math.floor(seconds) * 1000).replace(/^0(?=\d:)/, "");
    }

    // playerctld stands in for the player it follows
    function follows(p) {
        return p === player || (player?.dbusName.endsWith(".playerctld") ?? false) && p.identity === player.identity;
    }

    component Mono: Text {
        color: card.look.dim
        font.family: card.look.mono
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Name: Text {
        color: card.look.strong
        font.family: card.look.display
        font.variableAxes: ({ wdth: card.look.stretch })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Key: Sidecar.IconKey {
        property bool on: false

        anchors.verticalCenter: parent.verticalCenter
        size: 40
        radius: Math.min(size / 2, card.look.radius)
        fill: on ? Qt.tint(card.look.card, Qt.alpha(card.accent, 0.22)) : card.look.raised
        ink: on ? card.accent : card.look.strong
        border.color: on ? card.accent : "transparent"
        opacity: enabled ? 1 : 0.4
    }

    leftPadding: 24
    rightPadding: 24
    topPadding: 20
    bottomPadding: 22
    spacing: 14

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: card.player !== null
        onTriggered: card.position = card.player?.position ?? 0
    }

    Row {
        spacing: 20

        ClippingRectangle {
            width: 168
            height: 168
            radius: Math.min(16, card.look.radius)
            color: card.look.raised

            Glyph {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                text: Readout.playerIcon
                size: 56
                color: card.look.dim
                renderType: Text.QtRendering
            }

            Image {
                id: art

                anchors.fill: parent
                source: card.player?.trackArtUrl ?? ""
                sourceSize: Qt.size(336, 336)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Item {
            width: card.inner - 188
            height: 168

            Column {
                width: parent.width
                spacing: 4

                Row {
                    width: parent.width
                    spacing: 8

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Readout.playerIcon
                        size: 15
                        color: card.player?.isPlaying ? card.accent : card.look.dim
                        renderType: Text.QtRendering
                    }

                    Mono {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 23
                        text: `${card.player?.identity ?? ""} · ${card.player?.isPlaying ? "playing" : card.player?.playbackState === MprisPlaybackState.Paused ? "paused" : "stopped"}`
                    }
                }

                Name {
                    width: parent.width
                    topPadding: 2
                    text: card.player?.trackTitle || "Unknown title"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    font.pixelSize: 24
                    font.weight: 640
                    lineHeight: 0.95
                }

                Name {
                    width: parent.width
                    visible: text !== ""
                    text: card.player?.trackArtist ?? ""
                    color: card.look.soft
                    font.pixelSize: 17
                    font.weight: 560
                }

                Mono {
                    width: parent.width
                    visible: text !== ""
                    text: card.player?.trackAlbum ?? ""
                }
            }

            Row {
                anchors.bottom: parent.bottom
                spacing: 10

                Key {
                    visible: card.player?.shuffleSupported ?? false
                    glyph: card.player?.shuffle ? "\u{F049D}" : "\u{F049E}"
                    on: card.player?.shuffle ?? false
                    onClicked: card.player.shuffle = !card.player.shuffle
                }

                Key {
                    enabled: card.player?.canGoPrevious ?? false
                    glyph: "\u{F04AE}"
                    onClicked: card.player.previous()
                }

                Key {
                    size: 52
                    enabled: card.player?.canTogglePlaying ?? false
                    glyph: card.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
                    fill: card.accent
                    ink: Theme.onAccent
                    onClicked: card.player.togglePlaying()
                }

                Key {
                    enabled: card.player?.canGoNext ?? false
                    glyph: "\u{F04AD}"
                    onClicked: card.player.next()
                }

                Key {
                    readonly property int loop: card.player?.loopState ?? MprisLoopState.None

                    visible: card.player?.loopSupported ?? false
                    glyph: loop === MprisLoopState.Track ? "\u{F0458}" : loop === MprisLoopState.Playlist ? "\u{F0456}" : "\u{F0457}"
                    on: loop !== MprisLoopState.None
                    onClicked: card.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
                        : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                }
            }
        }
    }

    Row {
        visible: card.player?.positionSupported ?? false
        spacing: 12

        Mono {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            text: card.clock(card.position)
            color: card.look.strong
            font.features: ({ tnum: 1 })
        }

        Sidecar.Track {
            width: card.inner - 152
            enabled: card.seekable
            thickness: 6
            accent: card.accent
            groove: card.look.raised
            value: card.position / Math.max(1, card.length)
            onMoved: v => {
                card.player.position = v * card.length;
                card.position = v * card.length;
            }
        }

        Mono {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: card.length > 0 ? card.clock(card.length) : "–"
            font.features: ({ tnum: 1 })
        }
    }

    Row {
        visible: card.player?.volumeSupported ?? false
        spacing: 12

        Glyph {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            text: card.volume === 0 ? "󰝟" : Parse.iconFor(card.volume, ["󰕿", "󰖀", "󰕾"])
            size: 18
            color: card.look.soft
            renderType: Text.QtRendering
        }

        Sidecar.Track {
            width: card.inner - 152
            enabled: card.player?.canControl ?? false
            thickness: 6
            accent: Qt.alpha(card.look.strong, 0.55)
            groove: card.look.raised
            value: card.player?.volume ?? 0
            onMoved: v => card.player.volume = v
        }

        Mono {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: `${card.volume} %`
            font.features: ({ tnum: 1 })
        }
    }

    Rectangle {
        visible: card.players.length > 1
        width: card.inner
        height: 1
        color: Qt.alpha(card.look.line, 0.55)
    }

    // in memory: a restart follows the playing one again
    Flow {
        visible: card.players.length > 1
        width: card.inner
        spacing: 8

        Mono {
            height: 32
            rightPadding: 4
            verticalAlignment: Text.AlignVCenter
            text: "bar follows"
        }

        Repeater {
            model: card.players

            delegate: Rectangle {
                id: chip

                required property var modelData
                readonly property bool on: card.follows(modelData)

                width: chipName.implicitWidth + 26
                height: 32
                radius: Math.min(height / 2, card.look.radius)
                color: on ? Qt.tint(card.look.card, Qt.alpha(card.accent, 0.22)) : card.look.raised
                border.color: on ? card.accent : card.look.line

                Name {
                    id: chipName

                    anchors.centerIn: parent
                    text: chip.modelData.identity
                    color: chip.on ? card.look.strong : area.containsMouse ? Base16.base05 : card.look.soft
                    font.pixelSize: 15
                    font.weight: 580
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Sys.chosen = chip.modelData
                }
            }
        }
    }
}
