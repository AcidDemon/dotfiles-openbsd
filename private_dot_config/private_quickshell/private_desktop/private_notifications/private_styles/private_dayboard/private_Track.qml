import QtQuick
import qs.theme

// a level or a progress; blue only, and nothing at all at zero
Item {
    id: track

    property real value: 0
    property bool dim: false
    property bool interactive: false

    signal moved(real value)

    function clamp(v) {
        return Math.max(0, Math.min(1, v));
    }

    implicitHeight: 8

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(Theme.fg, 0.16)
    }

    Rectangle {
        visible: track.value > 0
        width: Math.max(height, parent.width * track.clamp(track.value))
        height: parent.height
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop { position: 0; color: track.dim ? Theme.overlay0 : Theme.sapphire }
            GradientStop { position: 1; color: track.dim ? Theme.overlay0 : Base16.base0D }
        }
    }

    MouseArea {
        property int wheelRest: 0

        function follow(x) {
            track.moved(track.clamp((x - 10) / track.width));
        }

        anchors {
            fill: parent
            margins: -10
        }
        enabled: track.interactive
        preventStealing: true
        onPressed: event => follow(event.x)
        onPositionChanged: event => follow(event.x)
        // a touchpad sends many small steps
        onWheel: event => {
            wheelRest += event.angleDelta.y;
            const steps = Math.trunc(wheelRest / 120);
            if (steps === 0) return;
            wheelRest -= steps * 120;
            track.moved(track.clamp(track.value + steps * 0.05));
        }
    }
}
