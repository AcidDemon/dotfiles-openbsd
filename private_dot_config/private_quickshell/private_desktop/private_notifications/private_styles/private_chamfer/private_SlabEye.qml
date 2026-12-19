import QtQuick

// the one eye every slab of a surface is seen from, with the light and the wall behind them; x and y are in the
// coordinates of the stage the slabs hang in
QtObject {
    property real u: 1
    property real x: 0
    property real y: 0
    readonly property real persp: 1000 * u
    readonly property real thick: Math.round(15 * u)
    // the wall the shadows fall on, how far behind; the light comes from above, a little left, in front
    readonly property real wallGap: 46 * u
    readonly property real fall: 0.4
    readonly property real lightX: 0.2
    readonly property real lightY: -0.75
    readonly property real lightZ: 0.63
}
