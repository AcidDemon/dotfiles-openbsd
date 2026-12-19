import QtQuick
import qs.bar
import qs.theme

// a slider on a thin track; nothing is filled at 0 %
Item {
    id: root

    property real value: 0
    property string glyph: ""
    property string label: ""
    property real size: 14
    property bool muted: false
    property real dragValue: 0
    readonly property bool dragging: mouse.pressed && !mouse.onGlyph
    readonly property real shown: dragging ? dragValue : Math.max(0, Math.min(1, value))
    readonly property bool off: shown < 0.005
    readonly property real knob: 16
    readonly property real trackX: label === "" ? 34 : 130
    readonly property real travel: width - trackX - 48 - knob
    property real position: shown

    signal moved(real value)
    signal glyphClicked

    function valueAt(x) {
        return Math.max(0, Math.min(1, (x - trackX - knob / 2) / travel));
    }

    implicitHeight: 34

    Behavior on position {
        enabled: !root.dragging
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    Glyph {
        x: 3
        anchors.verticalCenter: parent.verticalCenter
        text: root.glyph
        size: 19
        color: root.muted || root.off ? Theme.fgDim : Theme.fg
    }

    Txt {
        x: 34
        anchors.verticalCenter: parent.verticalCenter
        visible: root.label !== ""
        width: root.trackX - x - 10
        text: root.label
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: root.size
    }

    Rectangle {
        x: root.trackX
        anchors.verticalCenter: parent.verticalCenter
        width: root.travel + root.knob
        height: 8
        radius: 4
        color: Base16.base02

        Rectangle {
            visible: !root.off
            width: root.position * root.travel + root.knob / 2
            height: parent.height
            radius: 4
            opacity: root.muted ? 0.4 : 1
            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop { position: 0; color: Theme.sapphire }
                GradientStop { position: 1; color: Theme.accClock }
            }
        }

        Rectangle {
            x: root.position * root.travel
            anchors.verticalCenter: parent.verticalCenter
            width: root.knob
            height: root.knob
            radius: width / 2
            color: root.off || root.muted ? Base16.base01 : Base16.base07
            border.width: root.off || root.muted ? 2 : 0
            border.color: Theme.fgDim
            scale: mouse.containsMouse || root.dragging ? 1.2 : 1

            Behavior on scale {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }
    }

    Txt {
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        text: `${Math.round(root.shown * 100)}%`
        font.pixelSize: root.size
        color: root.muted || root.off ? Theme.fgDim : Theme.fg
    }

    MouseArea {
        id: mouse

        property bool onGlyph: false
        property int wheelRest: 0

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPressed: event => {
            onGlyph = event.x < root.trackX - 4;
            if (onGlyph) return;
            root.dragValue = root.valueAt(event.x);
            root.moved(root.dragValue);
        }
        onPositionChanged: event => {
            if (!pressed || onGlyph) return;
            root.dragValue = root.valueAt(event.x);
            root.moved(root.dragValue);
        }
        onClicked: if (onGlyph) root.glyphClicked()
        onWheel: event => {
            wheelRest += event.angleDelta.y;
            const steps = Math.trunc(wheelRest / 120);
            if (steps === 0) return;
            wheelRest -= steps * 120;
            root.moved(Math.max(0, Math.min(1, root.value + steps * 0.05)));
        }
    }
}
