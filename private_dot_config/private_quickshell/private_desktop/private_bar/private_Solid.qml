import QtQuick
import qs.theme

// a solid of glossy plastic with round ends, lit from above
ShaderEffect {
    property color tone: dye(0)
    property color bounce: Theme.accClock
    property real gloss: 1
    // how far light and shade part
    readonly property real depth: Theme.light ? 0.42 : 1
    readonly property vector2d size: Qt.vector2d(width, height)

    // the theme's accent as a dark dye; in a neutral colour the plastic looks dull
    function dye(lift) {
        const accent = Theme.accClock;
        if (Theme.light) return Qt.tint(Qt.darker(Base16.base00, 1.03), Qt.alpha(accent, 0.05 + 2 * lift));
        return Qt.hsla(accent.hslHue, Math.min(Base16.muted ? 0.16 : 0.42, accent.hslSaturation * 0.9), 0.165 + lift, 1);
    }

    anchors {
        fill: parent
        margins: -1
    }
    fragmentShader: Qt.resolvedUrl("shaders/solid.frag.qsb")
    // drawn again only when it changes, not with every frame of the bar
    layer.enabled: true

    Behavior on tone {
        ColorAnimation { duration: Theme.animFast }
    }

    Behavior on gloss {
        NumberAnimation { duration: Theme.animFast }
    }
}
