import QtQuick
import qs.theme

// a flat slider: the fill is the value, and at 0 there is none
Item {
    id: root

    property real value: 0
    property real thickness: 12
    property color accent: Base16.base0D
    property color groove
    readonly property real shown: mouse.pressed ? mouse.dragValue : Math.max(0, Math.min(1, value))

    signal moved(real value)

    implicitHeight: Math.max(32, thickness)

    Rectangle {
        id: bar

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thickness
        radius: Math.min(14, height / 2)
        color: mouse.containsMouse || mouse.pressed ? Qt.tint(root.groove, Qt.alpha(Theme.fg, 0.07)) : root.groove

        Rectangle {
            visible: root.shown >= 0.005
            width: Math.max(Math.min(12, parent.height), parent.width * root.shown)
            height: parent.height
            radius: parent.radius
            color: root.accent

            Behavior on width {
                enabled: !mouse.pressed
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }
    }

    MouseArea {
        id: mouse

        property real dragValue: 0
        property int wheelRest: 0

        function drag(x) {
            dragValue = Math.max(0, Math.min(1, x / width));
            root.moved(dragValue);
        }

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPressed: event => drag(event.x)
        onPositionChanged: event => {
            if (pressed) drag(event.x);
        }
        onWheel: event => {
            wheelRest += event.angleDelta.y;
            const steps = Math.trunc(wheelRest / 120);
            if (steps === 0) return;
            wheelRest -= steps * 120;
            root.moved(Math.max(0, Math.min(1, root.value + steps * 0.05)));
        }
    }
}
