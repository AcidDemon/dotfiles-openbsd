import QtQuick
import qs.theme

// A molded surface without inset shadows: an edge gradient and, 1 px inside it, the fill.
Rectangle {
    id: root

    property string kind: "key"
    property bool hovered: false
    property bool pressed: false
    property real lift: hovered ? 1 : 0
    readonly property var look: Kit.plates[kind]
    readonly property color warm: kind === "lit" ? Kit.white : Theme.light ? Kit.accent : Base16.base04

    function lifted(color) {
        return Kit.mix(warm, lift * (Theme.light ? 0.1 : kind === "lit" ? 0.14 : 0.45), color);
    }

    radius: 8
    gradient: Gradient {
        GradientStop { position: 0; color: root.look.edge[root.pressed ? 2 : 0] }
        GradientStop { position: 0.5; color: root.look.edge[1] }
        GradientStop { position: 1; color: root.look.edge[root.pressed ? 0 : 2] }
    }

    Behavior on lift {
        NumberAnimation { duration: Theme.animFast }
    }

    Rectangle {
        anchors {
            fill: parent
            margins: 1
        }
        radius: Math.max(0, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0; color: root.lifted(root.look.fill[root.pressed ? 1 : 0]) }
            GradientStop { position: root.look.shade > 0 ? Math.min(1, root.look.shade / Math.max(1, root.height)) : 1; color: root.lifted(root.look.fill[root.pressed ? 0 : 1]) }
        }
    }
}
