import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme

// Volume, brightness, microphone and the playing apps. `flat` is the half-height row without a player or apps.
Plate {
    id: root

    required property var controls
    property bool compact: false
    property bool flat: false
    readonly property bool bright: controls.hasBrightness
    // beside each other, so every app has its own fader; the rest is in the mixer
    readonly property var streams: controls.streams.slice(0, width > 500 ? 4 : 3)
    readonly property real keySize: compact ? 32 : 36

    function iconOf(stream) {
        const name = controls.streamName(stream);
        const names = [stream.properties["application.icon-name"], DesktopEntries.heuristicLookup(name)?.icon, name.toLowerCase()];
        for (const icon of names.filter(Boolean)) {
            const source = Quickshell.iconPath(icon, true);
            if (source) return source;
        }
        return "";
    }

    component Figure: Row {
        id: figure

        property int size: 66

        spacing: 3

        Disp {
            id: number

            size: figure.size
            text: Math.round(root.controls.volume * 100)
            color: root.controls.muted ? Kit.text3 : Kit.text
        }

        Disp {
            anchors.baseline: number.baseline
            size: figure.size > 60 ? 26 : 22
            weight: 500
            text: "%"
            color: Kit.text2
        }
    }

    // a glyph that mutes, the fader and, when there is no big figure, its number
    component Line: RowLayout {
        id: line

        property string glyph
        property bool mutes: false
        property bool numbered: true
        property alias value: fader.value
        property alias tone: fader.tone
        property alias muted: fader.muted

        signal moved(real value)

        Layout.fillWidth: true
        spacing: 10

        Glyph {
            Layout.preferredWidth: 22
            horizontalAlignment: Text.AlignHCenter
            text: line.glyph
            size: 20
            color: glyphMouse.containsMouse ? Kit.text : Kit.text2

            MouseArea {
                id: glyphMouse

                anchors {
                    fill: parent
                    margins: -5
                }
                enabled: line.mutes
                hoverEnabled: true
                onClicked: root.controls.toggleMute()
            }
        }

        Fader {
            id: fader

            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 30 : 32
            onMoved: value => line.moved(value)
        }

        Disp {
            Layout.minimumWidth: 33
            visible: line.numbered
            horizontalAlignment: Text.AlignRight
            size: 25
            text: Math.round(fader.value * 100)
            color: fader.muted ? Kit.text3 : Kit.text
        }
    }

    component Volume: Line {
        enabled: root.controls.hasVolume
        glyph: root.controls.muted || root.controls.volume < 0.005 ? "\u{F0581}" : "\u{F057E}"
        mutes: true
        value: root.controls.volume
        muted: root.controls.muted
        onMoved: value => root.controls.setVolume(value)
    }

    component Brightness: Line {
        glyph: "\u{F00DF}"
        tone: Base16.base07
        value: root.controls.brightness
        onMoved: value => root.controls.setBrightness(value)
    }

    component Mic: Key {
        property bool worded: false

        implicitHeight: root.keySize
        radius: 10
        enabled: root.controls.available("mic")
        lit: root.controls.on("mic")
        glyph: root.controls.glyph("mic")
        glyphSize: 19
        label: !worded ? "" : lit ? "Mic on" : enabled ? "Mic muted" : "No mic"
        onClicked: root.controls.toggle("mic")
    }

    component Mixer: Key {
        implicitHeight: root.keySize
        radius: 10
        glyph: "\u{F066A}"
        glyphSize: 19
        onClicked: root.controls.openMixer()
    }

    kind: "well"
    radius: 16

    Loader {
        anchors {
            fill: parent
            leftMargin: root.flat ? 15 : 12
            rightMargin: root.flat ? 15 : 12
            topMargin: root.flat ? 0 : 12
            bottomMargin: root.flat ? 0 : 12
        }
        sourceComponent: root.flat ? flatRow : tall
    }

    Component {
        id: flatRow

        RowLayout {
            spacing: 14

            Figure {
                visible: !root.bright
                size: 50
            }

            Brightness {
                visible: root.bright
            }

            Volume {
                numbered: root.bright
            }

            Mic {
                worded: !root.bright
            }

            Mixer {}
        }
    }

    Component {
        id: tall

        ColumnLayout {
            spacing: 0

            Item {
                Layout.fillHeight: true
                visible: root.streams.length === 0
            }

            RowLayout {
                visible: !root.bright
                spacing: 7

                Figure {}

                Item {
                    Layout.fillWidth: true
                }

                Mic {
                    worded: true
                }

                Mixer {}
            }

            RowLayout {
                visible: root.bright
                spacing: 10

                Volume {}

                Mic {}
            }

            Item {
                Layout.fillHeight: true
            }

            Volume {
                visible: !root.bright
                numbered: false
            }

            RowLayout {
                visible: root.bright
                spacing: 10

                Brightness {}

                Mixer {}
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                id: apps

                readonly property real share: (root.width - 24 - (root.streams.length - 1) * spacing) / Math.max(1, root.streams.length)

                visible: root.streams.length > 0
                spacing: 14

                Repeater {
                    model: root.streams

                    delegate: RowLayout {
                        id: app

                        required property var modelData
                        readonly property string icon: root.iconOf(modelData)

                        Layout.preferredWidth: apps.share
                        spacing: 10

                        Item {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22

                            IconImage {
                                anchors.fill: parent
                                source: app.icon
                                opacity: app.modelData.audio.muted ? 0.45 : 1
                            }

                            Glyph {
                                anchors.centerIn: parent
                                visible: app.icon === ""
                                text: "\u{F075A}"
                                size: 20
                                color: Kit.text2
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: app.modelData.audio.muted = !app.modelData.audio.muted
                            }
                        }

                        Fader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: 8
                            tone: Theme.sapphire
                            value: app.modelData.audio.volume
                            muted: app.modelData.audio.muted
                            onMoved: value => app.modelData.audio.volume = value
                        }

                        Disp {
                            Layout.minimumWidth: 26
                            visible: apps.share > 200
                            horizontalAlignment: Text.AlignRight
                            size: 20
                            text: Math.round(app.modelData.audio.volume * 100)
                            color: Kit.text2
                        }
                    }
                }
            }
        }
    }
}
