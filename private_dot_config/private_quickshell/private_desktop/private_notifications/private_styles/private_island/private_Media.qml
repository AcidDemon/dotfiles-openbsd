import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.bar
import qs.theme

RowLayout {
    id: root

    required property var controls
    readonly property var player: controls.player

    function clock(seconds) {
        return `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, "0")}`;
    }

    spacing: 18

    ClippingRectangle {
        Layout.preferredWidth: 92
        Layout.preferredHeight: 92
        radius: 22
        color: Ink.well

        Glyph {
            anchors.centerIn: parent
            text: "\u{F075A}"
            size: 34
            color: Ink.dim
        }

        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            sourceSize: Qt.size(184, 184)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
            Layout.fillWidth: true
            text: root.player?.trackTitle ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font.family: "Archivo"
            font.variableAxes: ({ wdth: 82, wght: 640 })
            font.pixelSize: 27
            renderType: Text.CurveRendering
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Txt {
                Layout.fillWidth: true
                Layout.maximumWidth: Math.ceil(implicitWidth)
                visible: text !== ""
                text: root.player?.trackArtist ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 15
                color: Ink.dim
            }

            // still on purpose: a dancing one would redraw the whole hub all the time
            Row {
                spacing: 2

                Repeater {
                    model: [7, 13, 9, 14, 6, 11]

                    delegate: Rectangle {
                        required property int modelData

                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: root.controls.playing ? modelData : 4
                        radius: 1.5
                        color: root.controls.playing ? Theme.accMedia : Ink.dim
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.controls.mediaLength > 0
            spacing: 10

            Txt {
                text: root.clock(root.controls.mediaPosition)
                font.pixelSize: 14
                color: Ink.dim
            }

            Rectangle {
                id: track

                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Ink.well

                Rectangle {
                    width: track.width * Math.min(1, root.controls.mediaPosition / Math.max(1, root.controls.mediaLength))
                    height: parent.height
                    radius: 3
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Base16.sapphire }
                        GradientStop { position: 1; color: Ink.accent }
                    }
                }
            }

            Txt {
                text: root.clock(root.controls.mediaLength)
                font.pixelSize: 14
                color: Ink.dim
            }
        }
    }

    Row {
        spacing: 8

        Blip {
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 42
            glyph: "\u{F04AE}"
            glyphSize: 22
            onClicked: root.player?.previous()
        }

        Blip {
            implicitHeight: 54
            fill: Theme.fg
            ink: Ink.body
            glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
            glyphSize: 26
            onClicked: root.player?.togglePlaying()
        }

        Blip {
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 42
            glyph: "\u{F04AD}"
            glyphSize: 22
            onClicked: root.player?.next()
        }
    }
}
