import QtQuick
import Quickshell.Widgets

// a window cut out of the screen captured at open; the style's one ScreencopyView moves in here
ClippingRectangle {
    id: shot

    required property var sc
    property var toplevel: null
    property real boxWidth
    property real boxHeight
    readonly property var rect: toplevel ? sc.windowInfo(toplevel).rect : null
    readonly property real fit: rect ? Math.min(boxWidth / rect.width, boxHeight / rect.height) : 1

    width: rect ? Math.round(rect.width * fit) : 0
    height: rect ? Math.round(rect.height * fit) : 0
    color: sc.card

    Component.onCompleted: sc.shotSlot = shot
    Component.onDestruction: if (sc.shotSlot === shot) sc.shotSlot = null
}
