pragma Singleton

import QtQuick
import qs.theme

// the Orrery launcher's colour roles
QtObject {
    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color dim: Theme.fgDim
    // body lines, a step above dim
    readonly property color soft: Base16.subtext0
    readonly property color line: Theme.light ? Base16.overlay0 : Base16.base04
    readonly property color hairline: Qt.alpha(line, 0.55)
    readonly property color accent: Theme.accClock
}
