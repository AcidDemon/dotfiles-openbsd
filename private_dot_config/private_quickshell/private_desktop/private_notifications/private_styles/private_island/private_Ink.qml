pragma Singleton

import QtQuick
import qs.theme

// The island's one material: the bar pill's fill, with lighter wells only under what can be used.
QtObject {
    readonly property color body: Theme.islandFill
    // light on the shoulders, just below the pill
    readonly property color lit: Theme.light ? Qt.tint(body, Qt.alpha(Base16.base00, 0.5)) : Qt.tint(body, Qt.alpha(Base16.base03, 0.24))
    readonly property color well: Theme.light ? Qt.tint(body, Qt.alpha(Base16.base00, 0.75)) : Qt.tint(body, Qt.alpha(Base16.base02, 0.55))
    readonly property color wellHigh: Theme.light ? Base16.base00 : Qt.tint(body, Qt.alpha(Base16.base03, 0.85))
    // light themes: wells are nearly white on grey and need an outline to stand off
    readonly property color wellEdge: Theme.light ? Qt.tint(well, Qt.alpha(Base16.base04, 0.45)) : "transparent"
    readonly property color alarmWell: Theme.light ? Qt.tint(Base16.base00, Qt.alpha(alarm, 0.12)) : Qt.tint(body, Qt.alpha(alarm, 0.16))
    readonly property color edge: Theme.light ? Qt.alpha(Base16.base04, 0.8) : Qt.alpha(Theme.fg, 0.09)
    readonly property color dim: Theme.light ? Qt.tint(Base16.subtext0, Qt.alpha(Theme.fg, 0.5)) : Qt.tint(Theme.fgDim, Qt.alpha(Theme.fg, 0.18))
    readonly property color text: Qt.tint(body, Qt.alpha(Theme.fg, 0.88))
    readonly property color shadow: Theme.light ? Qt.alpha(Base16.base05, 0.38) : Qt.alpha("black", 0.55)
    readonly property color accent: Base16.base0D
    readonly property color alarm: Theme.stCritical

    // under the pointer; opaque, so the colour can animate
    function hover(color) {
        return Qt.tint(color, Qt.alpha(Theme.fg, 0.09));
    }
}
