pragma Singleton

import QtQuick
import qs.theme

// the Chamfer bar's colour roles and measures, shared by the panel and its toasts
QtObject {
    readonly property real tall: 46
    readonly property real cut: 13
    readonly property real nick: 4
    readonly property real stepRun: 26
    readonly property real seam: 8
    // the bar's clock plate on the ultrawide, for a bar that does not report its bell plate
    readonly property real clockWidth: 252

    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Base16.subtext0
    readonly property color dim: Theme.fgDim
    readonly property color line: Theme.light ? Base16.overlay0 : Base16.base04
    readonly property color hairline: Qt.alpha(line, Theme.light ? 1 : 0.8)
    readonly property color accent: Theme.accClock
    readonly property color plateFill: Qt.alpha(Base16.base01, 0.96)
    readonly property color headFill: Qt.alpha(Base16.base02, 0.97)
    readonly property color seatFill: Theme.light ? Base16.base00 : Qt.alpha(Base16.base00, 0.7)
    readonly property color slotFill: Theme.light ? Qt.alpha(Base16.base00, 0.92) : Qt.alpha(Base16.base00, 0.85)
    readonly property color slotStroke: Qt.alpha(line, Theme.light ? 0.55 : 0.4)
    readonly property color selFill: Qt.tint(slotFill, Qt.alpha(accent, Theme.light ? 0.16 : 0.14))
    readonly property color unlit: Qt.alpha(line, Theme.light ? 0.4 : 0.5)
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.42) : Qt.alpha(Theme.crust, 0.6)
    readonly property color critical: Theme.stCritical
}
