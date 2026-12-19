import QtQuick
import qs.theme

// A recessed groove with a raised plate in it; at zero the groove is empty.
Plate {
    id: root

    property real value: 0
    property color tone: Kit.accent
    property bool muted: false
    property real dragValue: 0
    readonly property real shown: mouse.pressed ? dragValue : Math.max(0, Math.min(1, value))
    // still one of the blues, but sunk into the groove
    readonly property color ink: muted ? Kit.mix(tone, 0.35, Kit.slot) : tone
    readonly property real travel: width - 6
    property real position: shown

    signal moved(real value)

    function drag(x) {
        dragValue = Math.max(0, Math.min(1, (x - 3) / travel));
        moved(dragValue);
    }

    implicitHeight: 32
    radius: 10
    kind: "slot"
    opacity: enabled ? 1 : 0.45

    Behavior on position {
        enabled: !mouse.pressed
        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Rectangle {
        id: fill

        x: 3
        y: 3
        width: Math.max(14, root.travel * root.position)
        height: parent.height - 6
        visible: root.position >= 0.005
        radius: root.radius - 3
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.light ? Qt.darker(root.ink, 1.32) : Kit.mix(root.ink, 0.7, Kit.white) }
            GradientStop { position: 1; color: Qt.darker(root.ink, Theme.light ? 1.32 : 1.39) }
        }

        Rectangle {
            anchors {
                fill: parent
                margins: 1
            }
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0; color: Kit.mix(root.ink, mouse.containsMouse ? 0.8 : 0.91, Kit.white) }
                GradientStop { position: 1; color: root.ink }
            }
        }

        Rectangle {
            x: parent.width - 10
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: Math.round(parent.height * 0.52)
            radius: 1.5
            color: Kit.litInk
            opacity: 0.65
        }
    }

    MouseArea {
        id: mouse

        property int wheelRest: 0

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPressed: event => root.drag(event.x)
        onPositionChanged: event => {
            if (pressed) root.drag(event.x);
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
