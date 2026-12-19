import QtQuick
import QtQuick.Shapes
import qs.bar
import qs.theme

// What a row shows on the ruler: its time, its node and its piece of the spine, dashed in the future.
// The node's shape carries the meaning, so it also reads in the muted themes.
Item {
    id: root

    required property var g
    // dot, low, critical, stack, todo, today, overdue, add, timer, find, break; "" is a bare line
    property string node: ""
    property real nodeY: 24
    // the last message of a stack
    property real nodeEnd: nodeY
    property bool dashed: false
    // the oldest row: the spine stops at its node
    property bool ends: false
    property string label: ""
    property color tone: Base16.subtext0
    property bool strong: false
    readonly property real centre: width - g.edge - g.spine / 2
    readonly property color ink: Base16.subtext0
    readonly property var looks: ({
        dot: { size: 12, radius: 6, line: 0, fill: Theme.fg },
        low: { size: 11, radius: 5.5, line: 2, edge: ink },
        critical: { size: 14, radius: 1, line: 0, fill: Theme.stCritical, turn: 45 },
        todo: { size: 12, radius: 3, line: 2, edge: ink },
        today: { size: 12, radius: 3, line: 2, edge: Theme.accClock, fill: Qt.alpha(Theme.accClock, 0.35) },
        overdue: { size: 12, radius: 3, line: 0, fill: Theme.stCritical },
        add: { size: 12, radius: 3, line: 2, edge: Theme.accClock },
        stack: { size: 16, radius: 8, line: 2, edge: Theme.fg }
    })
    readonly property var look: looks[node] ?? null
    readonly property real reach: node === "" ? 0 : node === "critical" ? 13 : 11

    component Spine: Item {
        x: root.centre - 1
        width: 2

        Rectangle {
            anchors.fill: parent
            visible: !root.dashed
            color: Theme.overlay0
        }

        Shape {
            anchors.fill: parent
            visible: root.dashed

            ShapePath {
                strokeColor: Theme.overlay0
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                strokeStyle: ShapePath.DashLine
                dashPattern: [2.5, 2.5]
                startX: 1

                PathLine { x: 1; y: root.height }
            }
        }
    }

    Item {
        width: parent.width
        height: Math.max(0, root.nodeY - root.reach)
        clip: true

        Spine { height: root.height }
    }

    Item {
        y: root.nodeEnd + root.reach
        width: parent.width
        height: Math.max(0, root.height - y)
        visible: !root.ends
        clip: true

        Spine { y: -parent.y; height: root.height }
    }

    Rectangle {
        x: root.centre - width / 2
        y: root.nodeY - size / 2
        readonly property real size: root.look?.size ?? 0

        visible: root.look !== null
        width: size
        height: size + root.nodeEnd - root.nodeY
        radius: root.look?.radius ?? 0
        rotation: root.look?.turn ?? 0
        antialiasing: true
        color: root.look?.fill ?? "transparent"
        border.width: root.look?.line ?? 0
        border.color: root.look?.edge ?? "transparent"

        Repeater {
            model: root.node === "stack" ? 2 : 0

            Rectangle {
                required property int index

                x: 5
                y: index === 0 ? 5 : parent.height - 11
                width: 6
                height: 6
                radius: 3
                color: Theme.fg
            }
        }
    }

    Shape {
        x: root.centre - 7
        y: root.nodeY - 8
        visible: root.node === "timer"
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: Theme.sapphire
            startX: 0
            startY: 0

            PathLine { x: 14; y: 0 }
            PathLine { x: 8.5; y: 8 }
            PathLine { x: 14; y: 16 }
            PathLine { x: 0; y: 16 }
            PathLine { x: 5.5; y: 8 }
            PathLine { x: 0; y: 0 }
        }
    }

    Glyph {
        x: root.centre - width / 2
        y: root.nodeY - height / 2
        visible: root.node === "find"
        text: "\u{F0349}"
        size: 17
        color: Theme.accClock
    }

    // the axis is cut here: two strokes, and a hairline across the sheet
    Repeater {
        model: root.node === "break" ? [-3, 4] : []

        Rectangle {
            required property real modelData

            x: root.centre - 8
            y: root.nodeY + modelData - 1
            width: 16
            height: 2
            rotation: -24
            antialiasing: true
            color: Theme.overlay0
        }
    }

    Rectangle {
        x: root.g.pad
        y: Math.round(root.nodeY)
        visible: root.node === "break"
        width: root.g.content
        height: 1
        color: Qt.alpha(Theme.overlay0, 0.35)
    }

    Txt {
        x: root.width - root.g.edge - root.g.spine - 2 - width
        y: root.nodeY - height / 2
        visible: text !== ""
        width: root.g.time - 8
        horizontalAlignment: Text.AlignRight
        text: root.label
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 11
        font.pixelSize: root.g.label
        font.weight: root.strong ? Font.Bold : Font.Normal
        font.italic: root.node === "break"
        color: root.tone
    }
}
