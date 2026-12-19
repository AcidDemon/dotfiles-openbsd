import QtQuick
import qs.bar
import qs.theme
import "../../notifications/styles/orrery" as Orrery

// Volume, microphone and brightness as dials to scroll and click, the sink's name, what the pointer does and the
// way to the mixer.
Column {
    id: card

    // the family's tones, see Cards
    required property var look

    signal mixer

    component Mono: Text {
        color: card.look.dim
        font.family: card.look.mono
        font.pixelSize: 15
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Name: Text {
        color: card.look.strong
        font.family: card.look.display
        font.variableAxes: ({ wdth: card.look.stretch })
        font.weight: 640
        font.features: ({ tnum: 1 })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Hint: Row {
        id: hint

        property string key
        property string label

        spacing: 7

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: keyText.implicitWidth + 14
            implicitHeight: 22
            radius: Math.min(6, card.look.radius)
            color: card.look.raised
            border.color: card.look.line

            Mono {
                id: keyText

                anchors.centerIn: parent
                text: hint.key
                color: Base16.base05
                font.pixelSize: 13
            }
        }

        Mono {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
            font.pixelSize: 13
        }
    }

    // a level to scroll and to click
    component Level: Cell {
        id: level

        property string name: ""
        property string glyph: ""
        property real value: 0
        property bool muted: false
        property string word: "muted"

        implicitHeight: 168
        padLeft: 0
        padRight: 0
        hoverable: false

        Item {
            implicitWidth: 148
            implicitHeight: 168

            Orrery.RimSlider {
                id: rim

                cx: 74
                cy: 74
                r: 50
                from: 135
                to: 405
                value: level.muted ? 0 : level.value / 100
                tone: card.look.accent
                glyph: level.glyph
            }

            Rectangle {
                x: rim.px(rim.r, rim.from) - 14
                y: rim.py(rim.r, rim.from) - 14
                visible: level.muted
                width: 28
                height: 28
                radius: 14
                color: Theme.stCritical

                Glyph {
                    anchors.centerIn: parent
                    text: level.glyph
                    size: 16
                    color: Theme.onAccent
                    renderType: Text.QtRendering
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            Name {
                x: 74 - width / 2
                y: 74 - height / 2
                text: level.muted ? level.word : Math.round(level.value)
                color: level.muted ? card.look.soft : card.look.strong
                font.pixelSize: level.muted ? 19 : 29
                font.weight: card.look.weight
            }

            Name {
                x: 74 - width / 2
                y: 134
                text: level.name
                color: Base16.base05
                font.pixelSize: 17
                font.weight: 600
            }
        }
    }

    padding: 24
    topPadding: 16
    bottomPadding: 20
    spacing: 10

    Row {
        id: dials

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Level {
            name: "Volume"
            glyph: Readout.volumeIcon
            value: Readout.volume
            muted: Readout.muted
            onClicked: button => Readout.volumeClicked(button)
            onScrolled: steps => Readout.volumeScrolled(steps)
        }

        Level {
            name: "Microphone"
            glyph: Readout.micIcon
            value: Readout.micVolume
            muted: Readout.micOff
            word: Readout.source ? "muted" : "none"
            onClicked: button => {
                if (button === Qt.MiddleButton) Readout.volumeClicked(button);
                else Readout.micClicked();
            }
            onScrolled: steps => {
                if (Readout.source) Readout.source.volume = Math.max(0, Math.min(1, Readout.source.volume + steps * 0.05));
            }
        }

        Level {
            visible: Sys.backlight !== null
            name: "Brightness"
            glyph: Readout.brightnessIcon
            value: Readout.brightness
            onScrolled: steps => Sys.stepBacklight(steps)
        }
    }

    Item {
        x: 4
        width: Math.max(hints.width, dials.width - 8)
        height: 34

        Mono {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - mixerKey.width - 12
            text: (Sys.sink?.description ?? "").replace(/\s+/g, " ")
            color: card.look.soft
        }

        Rectangle {
            id: mixerKey

            anchors.right: parent.right
            width: mixerRow.implicitWidth + 26
            height: 34
            radius: Math.min(height / 2, card.look.radius)
            color: mixerArea.containsMouse ? Qt.tint(card.look.raised, Qt.alpha(card.look.accent, 0.18)) : card.look.raised
            border.color: mixerArea.containsMouse ? card.look.accent : card.look.line

            Row {
                id: mixerRow

                anchors.centerIn: parent
                spacing: 8

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F066A}"
                    size: 16
                    color: card.look.accent
                    renderType: Text.QtRendering
                }

                Name {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Mixer"
                    font.pixelSize: 15
                    font.weight: 600
                }
            }

            MouseArea {
                id: mixerArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.mixer()
            }
        }
    }

    Row {
        id: hints

        x: 4
        spacing: 18

        Hint {
            key: "Click"
            label: "mute"
        }

        Hint {
            key: "Scroll"
            label: "set"
        }

        Hint {
            key: "Middle click"
            label: "pavucontrol"
        }
    }
}
