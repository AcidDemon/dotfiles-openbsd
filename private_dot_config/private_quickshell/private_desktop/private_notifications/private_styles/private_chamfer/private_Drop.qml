import QtQuick
import qs.bar
import qs.theme

// Where the column hangs, in the bar's units across the whole screen: under the bell plate of the Chamfer bar on
// this screen, and only as much wider than the plate as the tiles and the calendar need.
QtObject {
    id: drop

    required property var screen
    readonly property bool compact: (screen?.width ?? 1920) - 2 * Theme.railMarginSide < 3000
    readonly property real k: compact ? 0.9 : 1
    readonly property real stageWidth: (screen?.width ?? 1920) / k
    readonly property real mid: Math.round(stageWidth / 2)
    readonly property real clockTop: Theme.railMarginTop / k
    readonly property real barFoot: clockTop + Look.tall
    readonly property Item bell: Notifs.bells.find(plate => plate.screenName === (screen?.name ?? "")) ?? null
    // without a Chamfer bar on this screen: its bell plate with a notification in it, as measured
    readonly property real bellX: bell ? mid + bell.x - bell.parent.mid : mid + Look.clockWidth / 2 - Look.stepRun + Look.seam
    readonly property real bellWidth: bell?.width ?? (compact ? 230 : 660)
    // the plate's face, clear of the step it reaches into the clock with and of its deep cut
    readonly property real plateLeft: bellX + Look.stepRun + 4
    readonly property real plateRight: bellX + bellWidth - 14
    readonly property real colWidth: Math.max(compact ? 500 : 560, Math.min(620, plateRight - plateLeft))
    // flush with the plate when it is wide enough, else centred under it
    readonly property real colX: Math.min(stageWidth - colWidth - 16, plateLeft, (plateLeft + plateRight - colWidth) / 2)
    // the two hangers, from the column's left edge, both under the plate
    readonly property var hangers: [Math.max(colX, plateLeft) + 30 - colX, Math.min(colX + colWidth, plateRight) - 30 - colX]
}
