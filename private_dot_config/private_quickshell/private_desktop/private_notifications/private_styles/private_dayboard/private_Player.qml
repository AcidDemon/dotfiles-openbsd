import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Duration.js" as Duration

// what plays: the cover full height, the track beside it
Column {
    id: root

    required property var look
    required property var controls
    property bool active: false
    readonly property real k: look.k
    readonly property var player: controls.player

    function time(seconds) {
        return Duration.formatClock(seconds * 1000).replace(/^0(\d:)/, "$1");
    }

    function key(event) {
        if ([Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) player?.togglePlaying();
        else if (event.key === Qt.Key_Left) player?.previous();
        else if (event.key === Qt.Key_Right) player?.next();
        else return false;
        return true;
    }

    spacing: 14 * k

    Tag {
        look: root.look
        title: root.controls.playing ? "Now playing" : "Paused"
        note: root.player?.identity ?? ""
    }

    Glass {
        id: card

        look: root.look
        width: parent.width
        height: 270 * root.k

        Ring {
            inner: card.radius
            shown: root.active
        }

        ClippingRectangle {
            id: art

            width: parent.height
            height: parent.height
            topLeftRadius: card.radius
            bottomLeftRadius: card.radius
            color: Theme.crust

            Glyph {
                anchors.centerIn: parent
                text: "\u{F075A}"
                size: 80 * root.k
                color: Theme.overlay0
            }

            Image {
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                sourceSize: Qt.size(540, 540)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            anchors {
                left: art.right
                right: parent.right
                top: parent.top
                leftMargin: 24 * root.k
                rightMargin: 24 * root.k
                topMargin: 20 * root.k
            }
            spacing: 6 * root.k

            Txt {
                width: parent.width
                text: root.player?.trackTitle || "Unknown title"
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: 28 * root.k
                font.weight: Font.Light
                color: root.look.ink
            }

            Txt {
                width: parent.width
                text: root.player?.trackArtist ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.look.px(17)
                color: Theme.accClock
            }
        }

        Column {
            anchors {
                left: art.right
                right: parent.right
                bottom: parent.bottom
                leftMargin: 24 * root.k
                rightMargin: 24 * root.k
                bottomMargin: 18 * root.k
            }
            spacing: 8 * root.k

            Track {
                width: parent.width
                height: 6 * root.k
                visible: root.controls.mediaLength > 0
                value: root.controls.mediaPosition / Math.max(1, root.controls.mediaLength)
            }

            Item {
                width: parent.width
                height: 74 * root.k

                Txt {
                    visible: root.controls.mediaLength > 0
                    text: root.time(root.controls.mediaPosition)
                    font.pixelSize: root.look.px(14)
                    font.weight: Font.Normal
                    color: root.look.soft
                }

                Txt {
                    anchors.right: parent.right
                    visible: root.controls.mediaLength > 0
                    text: root.time(root.controls.mediaLength)
                    font.pixelSize: root.look.px(14)
                    font.weight: Font.Normal
                    color: root.look.soft
                }

                Row {
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                    }
                    spacing: 10 * root.k

                    Press {
                        look: root.look
                        glyph: "\u{F04AE}"
                        onClicked: root.player?.previous()
                    }

                    Press {
                        look: root.look
                        glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                        accent: true
                        onClicked: root.player?.togglePlaying()
                    }

                    Press {
                        look: root.look
                        glyph: "\u{F04AD}"
                        onClicked: root.player?.next()
                    }
                }
            }
        }
    }

    component Press: Rectangle {
        id: press

        property var look
        property string glyph: ""
        property bool accent: false

        signal clicked

        anchors.verticalCenter: parent.verticalCenter
        width: (accent ? 58 : 46) * look.k
        height: width
        radius: width / 2
        color: accent ? Theme.accClock : mouse.containsMouse ? Qt.alpha(Theme.fg, 0.14) : "transparent"
        scale: mouse.pressed ? 0.94 : 1

        Glyph {
            anchors.centerIn: parent
            text: press.glyph
            size: 28 * press.look.k
            color: press.accent ? Theme.onAccent : Theme.fg
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            onClicked: press.clicked()
        }
    }
}
