import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"

// the selected control in full, and the apps that play sound under it
Column {
    id: root

    required property var sc
    readonly property var g: sc.g
    readonly property var controls: sc.host.controls
    readonly property string control: sc.row?.key ?? ""
    readonly property bool level: sc.row?.meter !== undefined

    width: sc.contentWidth
    spacing: g.compact ? 26 : 36

    component Channel: Item {
        id: channel

        property string name
        property string icon
        property string glyph
        property color tone: Base16.base0D
        property bool muted: false
        property real value: 0

        signal moved(real value)
        signal muteClicked

        width: root.width
        height: root.g.compact ? 54 : 66

        // a click on the name mutes
        Item {
            id: label

            width: root.g.compact ? 132 : 220
            height: parent.height

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: root.g.compact ? 28 : 36
                source: channel.icon
                opacity: channel.muted ? 0.4 : 1
            }

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                width: root.g.compact ? 28 : 36
                horizontalAlignment: Text.AlignHCenter
                visible: channel.icon === ""
                text: channel.glyph
                size: root.g.compact ? 22 : 26
                color: root.sc.dim
            }

            Column {
                x: root.g.compact ? 40 : 54
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x
                spacing: 2

                Txt {
                    width: parent.width
                    text: channel.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.g.compact ? 14 : 16
                }

                Txt {
                    visible: channel.muted || labelMouse.containsMouse
                    text: !labelMouse.containsMouse ? "Muted" : channel.muted ? "Unmute" : "Mute"
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    color: root.sc.dim
                }
            }

            MouseArea {
                id: labelMouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: channel.muteClicked()
            }
        }

        Track {
            id: track

            anchors {
                left: label.right
                leftMargin: 12
                right: percent.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            groove: root.sc.card
            accent: channel.muted ? Qt.tint(root.sc.card, Qt.alpha(channel.tone, 0.35)) : channel.tone
            value: channel.value
            onMoved: value => channel.moved(value)
        }

        Txt {
            id: percent

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            width: root.g.compact ? 50 : 64
            horizontalAlignment: Text.AlignRight
            text: `${Math.round(track.shown * 100)} %`
            font.pixelSize: root.g.compact ? 14 : 17
            font.weight: Font.Normal
            color: track.shown < 0.005 || channel.muted ? root.sc.dim : Theme.fg
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Base16.base02
        }
    }

    Hero {
        width: parent.width
        visible: !root.level
        sc: root.sc
        title: root.sc.row?.title ?? "Nothing matches"
        glyph: root.sc.row?.glyph ?? "\u{F0349}"
        note: root.sc.row ? root.controls.status(root.control) : ""
    }

    Column {
        width: parent.width
        visible: root.level

        Row {
            spacing: 10

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: root.sc.row?.glyph ?? ""
                size: 18
                color: root.sc.dim
            }

            Txt {
                text: `${root.sc.row?.title ?? ""}${root.sc.row?.off ? ", muted" : ""}`
                textFormat: Text.PlainText
                font.pixelSize: root.g.compact ? 15 : 19
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        Title {
            x: root.g.compact ? -3 : -6
            topPadding: root.g.compact ? 22 : 34
            bottomPadding: root.g.compact ? 4 : 8
            text: `${Math.round((root.sc.row?.meter ?? 0) * 100)} %`
            stretch: 62
            weight: 800
            lineHeight: 0.78
            color: root.sc.row?.off ? root.sc.dim : Theme.fg
            font.pixelSize: root.g.compact ? 140 : 250
            font.features: ({ "tnum": 1 })
        }

        Track {
            width: parent.width
            thickness: root.g.compact ? 36 : 52
            groove: root.sc.card
            accent: root.sc.row?.off ? Qt.tint(root.sc.card, Qt.alpha(Base16.base0D, 0.35)) : Base16.base0D
            value: root.sc.row?.meter ?? 0
            onMoved: value => root.sc.setLevel(root.control, value)
        }

        Item {
            width: parent.width
            height: 26

            Repeater {
                model: 5

                delegate: Txt {
                    required property int index

                    x: (parent.width - implicitWidth) * index / 4
                    y: 10
                    text: index * 25
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    color: root.sc.dim
                }
            }
        }
    }

    Column {
        width: parent.width
        visible: !root.level || root.controls.streams.length > 0

        Row {
            spacing: 10
            bottomPadding: 6

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: root.level ? "\u{F040A}" : "\u{F057E}"
                size: 15
                color: root.sc.dim
            }

            Txt {
                text: root.level ? "Apps playing sound" : "Sound"
                font.pixelSize: 14
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        // a level of its own already fills the stage above
        Channel {
            visible: !root.level && root.controls.hasVolume
            name: "Volume"
            glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
            muted: root.controls.muted
            value: root.controls.volume
            onMoved: value => root.controls.setVolume(value)
            onMuteClicked: root.controls.toggleMute()
        }

        Channel {
            visible: !root.level && root.controls.hasMic
            name: "Microphone"
            glyph: root.controls.glyph("mic")
            muted: !root.controls.on("mic")
            value: root.controls.micVolume
            onMoved: value => root.controls.setMicVolume(value)
            onMuteClicked: root.controls.toggle("mic")
        }

        Repeater {
            model: root.controls.streams

            delegate: Channel {
                required property var modelData

                name: root.controls.streamName(modelData) ?? ""
                icon: Quickshell.iconPath(modelData.properties["application.icon-name"] || DesktopEntries.heuristicLookup(name)?.icon || "", true)
                glyph: "\u{F075A}"
                tone: Base16.sapphire
                muted: modelData.audio?.muted ?? false
                value: modelData.audio?.volume ?? 0
                onMoved: value => modelData.audio.volume = value
                onMuteClicked: modelData.audio.muted = !modelData.audio.muted
            }
        }
    }
}
