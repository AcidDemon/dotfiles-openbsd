import QtQuick
import Quickshell.Widgets
import qs.bar

Plate {
    id: root

    required property var controls
    property bool compact: false
    readonly property var player: controls.player
    readonly property real artSize: height - 24
    readonly property real keyHeight: compact ? 34 : 38

    kind: "well"
    radius: 16

    ClippingRectangle {
        id: art

        x: 12
        y: 12
        width: root.artSize
        height: root.artSize
        radius: 9
        color: Kit.slot

        Glyph {
            anchors.centerIn: parent
            text: "\u{F075A}"
            size: 44
            color: Kit.text3
        }

        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            sourceSize: Qt.size(2 * root.artSize, 2 * root.artSize)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Item {
        id: side

        anchors {
            left: art.right
            leftMargin: root.compact ? 12 : 14
            right: parent.right
            rightMargin: 12
        }
        y: 12
        height: root.artSize

        Disp {
            id: full

            visible: false
            size: root.compact ? 25 : 29
            text: root.player?.trackTitle ?? ""
        }

        // a long title takes two smaller lines
        Disp {
            id: title

            readonly property bool long: full.implicitWidth > side.width

            y: -2
            width: parent.width
            height: long ? Math.ceil(1.95 * size) : full.size
            size: long ? Math.round(full.size * 0.72) : full.size
            lineHeight: long ? 0.88 : 1
            wrapMode: long ? Text.Wrap : Text.NoWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: full.text
        }

        Mono {
            anchors {
                top: title.bottom
                topMargin: 2
            }
            width: parent.width
            height: 20
            text: root.player?.trackArtist ?? ""
        }

        Item {
            anchors {
                left: parent.left
                right: parent.right
                bottom: keys.top
                bottomMargin: root.compact ? 8 : 10
            }
            height: 24
            visible: root.controls.mediaLength > 0

            Mono {
                height: 16
                text: Kit.clock(Math.floor(root.controls.mediaPosition) * 1000)
                font.pixelSize: 12
            }

            Mono {
                anchors.right: parent.right
                height: 16
                text: Kit.clock(Math.floor(root.controls.mediaLength) * 1000)
                font.pixelSize: 12
            }

            Rectangle {
                y: 19
                width: parent.width
                height: 5
                radius: 2.5
                color: Kit.off

                Rectangle {
                    width: parent.width * Math.min(1, root.controls.mediaPosition / Math.max(1, root.controls.mediaLength))
                    height: 5
                    radius: 2.5
                    color: Kit.accent
                }
            }
        }

        Row {
            id: keys

            readonly property real unit: (side.width - 2 * spacing) / 3.5

            anchors.bottom: parent.bottom
            spacing: 7

            Key {
                width: keys.unit
                height: root.keyHeight
                radius: 10
                glyph: "\u{F04AE}"
                glyphSize: 20
                onClicked: root.player?.previous()
            }

            Key {
                width: 1.5 * keys.unit
                height: root.keyHeight
                radius: 10
                lit: true
                glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                glyphSize: 24
                onClicked: root.player?.togglePlaying()
            }

            Key {
                width: keys.unit
                height: root.keyHeight
                radius: 10
                glyph: "\u{F04AD}"
                glyphSize: 20
                onClicked: root.player?.next()
            }
        }
    }
}
