import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme

// The dark pill in the middle of the bar: the current track while a player has one,
// a new notification for a few seconds, and nothing at all otherwise.
Item {
    id: root

    // never wider than this, so it stays centred without touching the groups beside it
    property real maxWidth: 600
    property string screenName: ""
    // the island notification style draws the pill's shape itself: this one is only its content
    property bool bare: false
    // that style's hub stands in for the pill
    property bool covered: false
    // the style's cards, see charts/Cards; none in the island notification style
    property var cards: null
    readonly property var note: Notifs.note
    readonly property var player: Sys.player
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string track: [player?.trackArtist, player?.trackTitle].filter(Boolean).join(" — ")
    readonly property string kind: note && Notifs.style !== "island" ? "note" : track !== "" ? "media" : ""
    readonly property bool shown: kind !== "" && maxWidth > 120
    readonly property bool holdsCard: true
    // off while a notification shows
    readonly property Component panel: kind === "media" ? cards?.media ?? null : null

    implicitHeight: Theme.pillHeight
    implicitWidth: shown ? Math.min(maxWidth, content.implicitWidth + 28) : 0
    opacity: shown ? 1 : 0

    Component.onCompleted: if (!bare) Notifs.islands = Notifs.islands.concat(root)
    Component.onDestruction: if (!bare) Notifs.islands = Notifs.islands.filter(island => island !== root)

    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    Behavior on opacity {
        NumberAnimation { duration: Theme.animNormal }
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.covered
        radius: height / 2
        color: root.bare ? "transparent" : Theme.islandFill
        border.width: root.bare ? 0 : 1
        border.color: Qt.alpha("white", 0.08)
        clip: true

        RowLayout {
            id: content

            anchors {
                left: parent.left
                leftMargin: 14
                verticalCenter: parent.verticalCenter
            }
            width: Math.min(implicitWidth, root.maxWidth - 28)
            spacing: 8

            Glyph {
                text: root.kind === "note" ? "󰂞"
                    : root.player?.desktopEntry === "spotify" ? "󰓇" : "󰝚"
                size: 17
                color: root.kind === "note" ? Theme.accWindow
                    : root.playing ? Theme.accMedia : Theme.fgDim
            }

            Marquee {
                Layout.fillWidth: true
                Layout.maximumWidth: implicitWidth
                text: root.kind === "note"
                    ? [root.note?.appName, root.note?.summary].filter(Boolean).join(": ")
                    : root.track
                color: root.kind === "media" && !root.playing ? Theme.fgDim : Theme.fg
            }

            LevelMeter {
                visible: root.kind === "media"
                playing: root.playing
            }
        }

        HoverHandler {
            enabled: root.cards !== null
            onHoveredChanged: {
                const card = root.QsWindow.window?.card;
                if (!card) return;
                if (hovered) card.enter(root);
                else card.leave(root);
            }
        }

        MouseArea {
            property int wheelRest: 0

            anchors.fill: parent
            onClicked: {
                if (root.kind === "note") Notifs.panelOpen = true;
                else root.player?.togglePlaying();
            }
            onWheel: event => {
                if (root.kind !== "media") return;
                wheelRest += event.angleDelta.y;
                const steps = Math.trunc(wheelRest / 120);
                if (steps === 0) return;
                wheelRest -= steps * 120;
                if (steps > 0) root.player.next();
                else root.player.previous();
            }
        }
    }
}
