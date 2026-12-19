import QtQuick
import qs.bar
import qs.theme

// always there: the six toggles and the microphone in one row, the sliders under it
Item {
    id: root

    required property var sc
    readonly property var g: sc.g
    readonly property var controls: sc.host.controls
    readonly property var keys: controls.ids.concat("mic")
    readonly property real gap: g.compact ? 6 : 8
    readonly property real keyWidth: (g.list - 2 * g.lpad - (keys.length - 1) * gap) / keys.length
    // the hovered key; its full name and state show under it
    property Item told: null

    function label(id) {
        return ({ bluetooth: "BT", dnd: "DND", night: "Night", screenshot: "Shot", mic: "Mic" })[id] ?? controls.title(id);
    }

    implicitHeight: column.implicitHeight

    component Level: Row {
        id: level

        property string glyph
        property bool off: false
        property bool clickable: false
        property alias value: track.value

        signal moved(real value)
        signal glyphClicked

        spacing: 10

        IconKey {
            size: 32
            glyph: level.glyph
            fill: root.sc.listBg
            ink: level.off ? root.sc.dim : Theme.fg
            enabled: level.clickable
            onClicked: level.glyphClicked()
        }

        Track {
            id: track

            width: root.g.list - 2 * root.g.lpad - 32 - 46 - 2 * level.spacing
            groove: Base16.base02
            accent: level.off ? Qt.tint(Base16.base02, Qt.alpha(Base16.base0D, 0.35)) : Base16.base0D
            onMoved: value => level.moved(value)
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: 46
            horizontalAlignment: Text.AlignRight
            text: `${Math.round(track.shown * 100)} %`
            font.pixelSize: 13
            font.weight: Font.Normal
            color: level.off ? root.sc.dim : Theme.fg
        }
    }

    Column {
        id: column

        x: root.g.lpad
        topPadding: root.g.compact ? 12 : 18
        bottomPadding: root.g.compact ? 12 : 14

        Row {
            spacing: root.gap
            bottomPadding: 12

            Repeater {
                model: root.keys

                delegate: Rectangle {
                    id: key

                    required property string modelData
                    readonly property bool on: root.controls.on(modelData)
                    readonly property color fill: on ? root.sc.accent : root.sc.raised
                    readonly property color ink: on ? Theme.onAccent : Theme.fg

                    width: root.keyWidth
                    height: root.g.compact ? 52 : 60
                    radius: 12
                    color: keyMouse.containsMouse ? Qt.tint(fill, Qt.alpha(ink, 0.1)) : fill
                    opacity: root.controls.available(modelData) ? 1 : 0.45

                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.g.compact ? 9 : 10
                        text: root.controls.glyph(key.modelData)
                        size: root.g.compact ? 19 : 22
                        color: key.ink
                    }

                    Txt {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            bottom: parent.bottom
                            bottomMargin: 7
                        }
                        text: root.label(key.modelData)
                        textFormat: Text.PlainText
                        font.pixelSize: 11
                        font.weight: key.on ? Font.DemiBold : Font.Normal
                        color: key.on ? Theme.onAccent : Theme.muteTone
                    }

                    MouseArea {
                        id: keyMouse

                        anchors.fill: parent
                        enabled: root.controls.available(key.modelData)
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onContainsMouseChanged: {
                            if (containsMouse) root.told = key;
                            else if (root.told === key) root.told = null;
                        }
                        onClicked: event => event.button === Qt.RightButton ? root.controls.configure(key.modelData) : root.controls.toggle(key.modelData)
                    }
                }
            }
        }

        Level {
            visible: root.controls.hasVolume
            glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
            off: root.controls.muted
            clickable: true
            value: root.controls.volume
            onMoved: value => root.controls.setVolume(value)
            onGlyphClicked: root.controls.toggleMute()
        }

        Level {
            visible: root.controls.hasBrightness
            glyph: "\u{F00DF}"
            value: root.controls.brightness
            onMoved: value => root.controls.setBrightness(value)
        }
    }

    Rectangle {
        y: parent.height - 1
        width: root.g.list
        height: 1
        color: Base16.base02
    }

    Rectangle {
        id: tip

        property string text

        x: Math.max(root.g.lpad, Math.min(root.g.list - root.g.lpad - width, root.g.lpad + (root.told?.x ?? 0) + (root.keyWidth - width) / 2))
        y: column.topPadding + (root.g.compact ? 52 : 60) + 6
        width: tipText.implicitWidth + 24
        height: 30
        radius: 9
        color: Theme.fg
        opacity: root.told ? 1 : 0

        Binding {
            target: tip
            property: "text"
            value: `${root.controls.title(root.told?.modelData)}, ${root.controls.status(root.told?.modelData)}`
            when: root.told !== null
            restoreMode: Binding.RestoreNone
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Txt {
            id: tipText

            anchors.centerIn: parent
            text: tip.text
            textFormat: Text.PlainText
            font.pixelSize: 13
            color: root.sc.stageBg
        }
    }
}
