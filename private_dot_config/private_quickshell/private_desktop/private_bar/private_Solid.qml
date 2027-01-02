import QtQuick
import qs.theme

// a solid of glossy plastic, lit from above: a capsule, or with a smaller radius a slab with a flat face and the same round edge
ShaderEffect {
    property color tone: dye(0)
    property color bounce: Theme.accClock
    // many slabs in a column shine less than a capsule
    property real gloss: radius < height / 2 - 1 ? 0.6 : 1
    property real radius: height
    // square at the top, for a piece that hangs out from under another one
    property bool hanging: false
    // a bool would reach the shader as an integer
    readonly property real cut: hanging ? 1 : 0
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
    // at a size between pixels it would double some of its rows
    layer.smooth: true

    Behavior on tone {
        ColorAnimation { duration: Theme.animFast }
    }

    Behavior on gloss {
        NumberAnimation { duration: Theme.animFast }
    }
}
