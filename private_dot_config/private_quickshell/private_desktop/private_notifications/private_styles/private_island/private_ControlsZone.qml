import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme

Column {
    id: root

    required property var controls
    // Tab reached this area
    property bool active: false
    property int cursor: 0
    property bool mixerOpen: true
    readonly property int tiles: controls.ids.length
    readonly property var stops: controls.ids.concat(controls.hasBrightness ? ["brightness"] : [], controls.hasVolume ? ["volume"] : [])
    readonly property string at: active ? stops[cursor] ?? "" : ""

    function slide(step) {
        const to = value => Math.max(0, Math.min(1, value + step));
        if (at === "volume") controls.setVolume(to(controls.volume));
        else controls.setBrightness(to(controls.brightness));
    }

    function handleKey(event) {
        const onTile = cursor < tiles;
        switch (event.key) {
        case Qt.Key_Up:
            if (cursor > tiles) cursor -= 1;
            else if (cursor > 1) cursor -= 2;
            return true;
        case Qt.Key_Down:
            cursor = Math.min(stops.length - 1, onTile ? Math.min(cursor + 2, tiles) : cursor + 1);
            return true;
        case Qt.Key_Left:
            if (!onTile) slide(-0.05);
            else if (cursor > 0) cursor -= 1;
            return true;
        case Qt.Key_Right:
            if (!onTile) slide(0.05);
            else if (cursor < tiles - 1) cursor += 1;
            return true;
        case Qt.Key_Space:
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (at === "volume") controls.toggleMute();
            else if (onTile && controls.available(at)) controls.toggle(at);
            return true;
        }
        return false;
    }

    spacing: 22

    component Head: RowLayout {
        id: head

        property string glyph: ""
        property string title: ""
        property real value: 0

        signal glyphClicked

        width: root.width
        height: 34
        spacing: 8

        Glyph {
            Layout.preferredWidth: 24
            horizontalAlignment: Text.AlignHCenter
            text: head.glyph
            size: 20
            color: Ink.dim

            TapHandler {
                onTapped: head.glyphClicked()
            }
        }

        Txt {
            Layout.fillWidth: true
            text: head.title
            font.pixelSize: 15
        }

        Txt {
            Layout.rightMargin: 4
            text: `${Math.round(head.value * 100)} %`
            font.pixelSize: 15
            color: Ink.dim
        }
    }

    Grid {
        columns: 2
        spacing: 10

        Repeater {
            model: root.controls.ids

            delegate: Switch {
                required property string modelData

                width: (root.width - 10) / 2
                enabled: root.controls.available(modelData)
                glyph: root.controls.glyph(modelData)
                title: root.controls.title(modelData)
                status: root.controls.status(modelData)
                on: root.controls.on(modelData)
                focused: root.at === modelData
                onClicked: root.controls.toggle(modelData)
                onRightClicked: root.controls.configure(modelData)
            }
        }
    }

    Column {
        visible: root.controls.hasBrightness
        spacing: 6

        Head {
            glyph: "\u{F00DF}"
            title: "Brightness"
            value: root.controls.brightness
        }

        Level {
            width: root.width
            from: Base16.base07
            value: root.controls.brightness
            focused: root.at === "brightness"
            onMoved: value => root.controls.setBrightness(value)
        }
    }

    Column {
        visible: root.controls.hasVolume
        spacing: 6

        Head {
            glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
            title: root.controls.muted ? "Volume, muted" : "Volume"
            value: root.controls.volume
            onGlyphClicked: root.controls.toggleMute()

            Blip {
                enabled: root.controls.available("mic")
                glyph: root.controls.glyph("mic")
                primary: root.controls.on("mic")
                onClicked: root.controls.toggle("mic")
            }

            Blip {
                visible: root.controls.streams.length > 0
                glyph: root.mixerOpen ? "\u{F0143}" : "\u{F0140}"
                fill: root.mixerOpen ? Ink.wellHigh : Ink.well
                onClicked: root.mixerOpen = !root.mixerOpen
            }
        }

        Level {
            width: root.width
            value: root.controls.volume
            silent: root.controls.muted
            focused: root.at === "volume"
            onMoved: value => root.controls.setVolume(value)
        }

        Column {
            visible: root.mixerOpen && root.controls.streams.length > 0
            topPadding: 10
            spacing: 2

            Repeater {
                model: root.controls.streams

                delegate: RowLayout {
                    id: stream

                    required property var modelData
                    readonly property string name: root.controls.streamName(modelData)

                    width: root.width
                    height: 34
                    spacing: 10

                    IconImage {
                        Layout.leftMargin: 4
                        implicitSize: 24
                        source: [DesktopEntries.heuristicLookup(stream.name)?.icon ?? "", stream.name.toLowerCase(), "audio-x-generic"]
                            .map(name => name && Quickshell.iconPath(name, true)).find(Boolean) ?? ""
                    }

                    Txt {
                        Layout.preferredWidth: 96
                        text: stream.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 15
                    }

                    Level {
                        Layout.fillWidth: true
                        thin: true
                        value: stream.modelData.audio.volume
                        silent: stream.modelData.audio.muted
                        onMoved: value => stream.modelData.audio.volume = value
                    }

                    Txt {
                        Layout.preferredWidth: 50
                        horizontalAlignment: Text.AlignRight
                        text: `${Math.round(stream.modelData.audio.volume * 100)} %`
                        font.pixelSize: 14
                        color: Ink.dim
                    }
                }
            }

            Blip {
                fill: Ink.body
                glyph: "\u{F03CC}"
                glyphSize: 16
                label: "Open mixer"
                ink: Ink.accent
                onClicked: root.controls.openMixer()
            }
        }
    }
}
