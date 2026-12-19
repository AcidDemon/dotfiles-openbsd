import QtQuick
import "Dial.js" as Dial

// Something that rides the orbit: its origin is the point on the orbit it sits at. Near the reticle the
// row hands over to the focus card, one after the other, so the two never overlap.
Item {
    required property var panel
    required property int index
    // place of the first delegate in the whole list
    property int first: 0
    property int current: 0
    property var heights: []
    property int fitAbove: 0
    property int fitBelow: 0
    // slots the whole ring is turned away while the other ring is up
    property real away: 0
    property real ringFade: 1
    readonly property int at: first + index
    readonly property bool focused: at === current
    // each orb follows on its own, so the rest closes up when one goes
    property real d: at - current
    readonly property real turn: d + away
    readonly property real ad: Math.abs(turn)
    readonly property real deal: panel.dealT(ad)
    readonly property real oy: Dial.turnY(at, at - turn, heights, panel.cardH) * deal
    readonly property real near: Dial.clamp01((0.35 - ad) / 0.15)
    readonly property real rowFade: Dial.clamp01((ad - 0.35) / 0.15)
    readonly property real disc: Dial.tab([92, 50, 46, 42, 40], ad)
    readonly property real rowHeight: heights[at] ?? 58
    // rows that no longer fit fade while the ring turns
    property real fits: current - at <= fitAbove && at - current <= fitBelow ? 1 : 0
    property real born: 0

    x: panel.sw - Math.sqrt(Math.max(0, panel.g.R * panel.g.R - oy * oy))
    y: panel.cy + oy
    opacity: Dial.tab([1, 1, 0.97, 0.94, 0.92], ad) * fits * deal * deal * born * ringFade
    visible: opacity > 0.01

    NumberAnimation on born {
        to: 1
        duration: 180
    }

    Behavior on fits {
        NumberAnimation { duration: 160 }
    }

    Behavior on d {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }
}
