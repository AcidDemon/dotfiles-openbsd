import QtQuick
import qs.bar
import qs.theme

// a pill in a groove with its percentage behind it; there is no pill at all at 0 %
Item {
    id: root

    property real value: 0
    property color tone: Base16.base0D
    property bool muted: false
    property string glyph: ""
    property string label: ""
    property real numberSize: 16
    readonly property real level: Math.max(0, Math.min(1, value))

    signal moved(real value)
    signal glyphClicked

    function set(value) {
        moved(Math.round(Math.max(0, Math.min(1, value)) * 100) / 100);
    }

    component Tag: Item {
        id: tag

        property color ink

        width: track.width
        height: track.height

        Sym {
            width: parent.height
            height: parent.height
            text: root.glyph
            font.pixelSize: 22
            color: tag.ink
        }

        Label {
            x: 14
            width: track.width - 28
            height: parent.height
            text: root.label
            elide: Text.ElideRight
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: tag.ink
        }
    }

    Rectangle {
        id: track

        width: root.width - number.width
        height: root.height
        radius: height / 2
        color: Theme.light ? Qt.alpha(Base16.base05, mouse.containsMouse ? 0.18 : 0.14) : Qt.alpha(Theme.crust, mouse.containsMouse ? 0.4 : 0.55)

        Tag {
            ink: Base16.subtext0
        }

        Item {
            visible: root.value > 0
            width: track.height + (track.width - track.height) * root.level
            height: track.height
            clip: true

            Solid {
                tone: root.muted ? Theme.overlay0 : root.tone
            }

            Behavior on width {
                enabled: !mouse.pressed
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Tag {
                ink: Theme.onAccent
            }
        }

        MouseArea {
            id: mouse

            property real startX: 0
            property bool sliding: false

            function slideTo(x) {
                root.set((x - height / 2) / (width - height));
            }

            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            // the glyph is a key of its own until the pointer moves away
            onPressed: event => {
                startX = event.x;
                sliding = root.glyph === "" || event.x > height;
                if (sliding) slideTo(event.x);
            }
            onPositionChanged: event => {
                if (!pressed || (!sliding && Math.abs(event.x - startX) < 6)) return;
                sliding = true;
                slideTo(event.x);
            }
            onReleased: if (!sliding) root.glyphClicked()
            onWheel: event => root.set(root.value + event.angleDelta.y / 120 * 0.05)
        }
    }

    Row {
        id: number

        anchors.right: parent.right
        width: Math.round(root.numberSize * 3.4)
        height: parent.height
        layoutDirection: Qt.RightToLeft
        spacing: 1

        Mono {
            anchors.baseline: digits.baseline
            text: "%"
            font.pixelSize: root.numberSize - 3
            color: Base16.subtext0
        }

        Mono {
            id: digits

            height: parent.height
            text: Math.round(root.value * 100)
            font.pixelSize: root.numberSize
            font.weight: Font.DemiBold
        }
    }
}
