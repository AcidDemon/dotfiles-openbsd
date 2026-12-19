import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme

// what runs right now, on every page: the player and the timer, nothing when neither does
Flow {
    id: root

    required property var sc
    readonly property var controls: sc.host.controls
    readonly property var player: controls.player
    readonly property bool timer: ShellTimer.phase !== "idle" && sc.mode !== "timer"
    readonly property bool both: player !== null && timer
    readonly property bool empty: player === null && !timer
    readonly property real cardWidth: both && !sc.g.compact ? (sc.contentWidth - spacing) / 2 : sc.contentWidth

    width: sc.contentWidth
    spacing: sc.g.compact ? 8 : 16

    component Card: Rectangle {
        id: card

        property alias title: titleText.text
        property alias detail: detailText.text
        property real meter: 0
        property alias keys: keyRow.data
        property alias badge: badgeItem.data

        width: root.cardWidth
        height: root.sc.g.compact ? 66 : 80
        radius: 14
        color: root.sc.card

        Item {
            id: badgeItem

            x: root.sc.g.compact ? 12 : 16
            anchors.verticalCenter: parent.verticalCenter
            width: root.sc.g.compact ? 40 : 48
            height: width
        }

        Column {
            anchors {
                left: badgeItem.right
                leftMargin: 14
                right: keyRow.left
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 3

            Txt {
                id: titleText

                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.sc.g.compact ? 14 : 16
            }

            Txt {
                id: detailText

                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 13
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        Rectangle {
            x: 14
            y: parent.height - 3
            visible: card.meter > 0
            width: (parent.width - 28) * Math.min(1, card.meter)
            height: 3
            topLeftRadius: 2
            topRightRadius: 2
            color: root.sc.accent
        }

        Row {
            id: keyRow

            anchors {
                right: parent.right
                rightMargin: root.sc.g.compact ? 12 : 16
                verticalCenter: parent.verticalCenter
            }
            spacing: 6
        }
    }

    Card {
        visible: root.player !== null
        title: root.player?.trackTitle ?? ""
        detail: [root.player?.trackArtist, root.controls.mediaLength > 0 ? root.sc.clock(root.controls.mediaPosition * 1000) : ""].filter(Boolean).join(", ")
        meter: root.controls.mediaLength > 0 ? root.controls.mediaPosition / root.controls.mediaLength : 0
        badge: ClippingRectangle {
            anchors.fill: parent
            radius: 9
            color: Base16.base02

            Glyph {
                anchors.centerIn: parent
                text: "\u{F075A}"
                color: root.sc.dim
            }

            Image {
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                sourceSize.width: 96
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        keys: [
            IconKey {
                glyph: "\u{F04AE}"
                onClicked: root.player?.previous()
            },
            IconKey {
                glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                onClicked: root.player?.togglePlaying()
            },
            IconKey {
                glyph: "\u{F04AD}"
                onClicked: root.player?.next()
            }
        ]
    }

    Card {
        visible: root.timer
        title: `${root.sc.clock(ShellTimer.remainingMs)} left`
        detail: root.sc.ringText
        meter: ShellTimer.durationMs > 0 ? ShellTimer.remainingMs / ShellTimer.durationMs : 0
        badge: Glyph {
            anchors.centerIn: parent
            text: "\u{F051B}"
            size: root.sc.g.compact ? 26 : 30
            color: root.sc.dim
        }
        keys: [
            IconKey {
                glyph: ShellTimer.phase === "running" ? "\u{F03E4}" : "\u{F040A}"
                onClicked: root.sc.toggleTimer()
            },
            IconKey {
                glyph: "\u{F04DB}"
                onClicked: ShellTimer.stop()
            }
        ]
    }
}
