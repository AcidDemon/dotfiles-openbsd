import QtQuick
import qs.theme

// A slider that is a pill filling up; at zero there is no fill at all.
Rectangle {
    id: root

    property real value: 0
    property bool thin: false
    property bool silent: false
    property bool focused: false
    property color from: Base16.sapphire
    readonly property real cap: thin ? 10 : 32
    readonly property real shown: Math.max(0, Math.min(1, mouse.pressed ? mouse.dragged : value))
    property real filled: shown

    signal moved(real value)

    implicitHeight: cap
    radius: height / 2
    color: mouse.containsMouse ? Ink.hover(Ink.well) : Ink.well
    border.width: Theme.light ? 1 : 0
    border.color: Ink.wellEdge

    Behavior on filled {
        enabled: !mouse.pressed
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    Rectangle {
        visible: root.shown > 0.004
        width: root.cap + (parent.width - root.cap) * root.filled
        height: parent.height
        radius: height / 2
        opacity: root.silent ? 0.35 : 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: root.from }
            GradientStop { position: 1; color: Ink.accent }
        }

        Rectangle {
            anchors {
                right: parent.right
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            visible: !root.thin
            width: 3
            height: 13
            radius: 1.5
            color: Theme.onAccent
            opacity: 0.6
        }
    }

    Rectangle {
        anchors {
            fill: parent
            margins: -4
        }
        visible: root.focused
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Ink.accent
    }

    MouseArea {
        id: mouse

        property real dragged: 0
        property int wheelRest: 0

        function set(x) {
            dragged = Math.max(0, Math.min(1, (x - root.cap / 2) / (root.width - root.cap)));
            root.moved(dragged);
        }

        anchors {
            fill: parent
            // a thin one is still easy to hit
            topMargin: root.thin ? -10 : 0
            bottomMargin: root.thin ? -10 : 0
        }
        hoverEnabled: true
        preventStealing: true
        onPressed: event => set(event.x)
        onPositionChanged: event => {
            if (pressed) set(event.x);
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
