import QtQuick
import QtQuick.Shapes
import qs.theme

// what a hanging surface hangs from: a plate bolted to the top edge of the screen with a short link down to the
// rail, and the rail `\___/`, whose ends climb back up to the top edge into bolted feet. `grow` runs it out: the
// plate slides down, the rail runs out from the link, its ends climb and the feet bolt home. Children go on the plate.
Item {
    id: rig

    property real u: 1
    property real mid: Math.round(width / 2)
    property real railY: 72
    // from the middle to where the rail turns up
    property real half: 400
    property real grow: 1
    property bool lit: false
    property color tone: lit ? Look.accent : Look.line
    property real contentWidth: 0
    default property alias content: plate.data

    readonly property real mountH: Math.round(Look.tall * u)
    readonly property real mountW: Math.round(contentWidth + 2 * mountH + 56 * u)
    readonly property real footH: Math.round(22 * u)
    readonly property real footW: Math.round(84 * u)
    readonly property real boltSize: Math.round(7 * u)
    readonly property real rise: railY - footH

    readonly property real slide: 1 - Math.pow(1 - phase(0, 0.3), 3)
    readonly property real run: 1 - Math.pow(1 - phase(0.24, 0.62), 3)
    readonly property real climb: 1 - Math.pow(1 - phase(0.62, 0.86), 2)
    readonly property real snap: phase(0.84, 1)
    readonly property real reach: half * run
    readonly property real flash: Math.sin(Math.PI * snap)
    readonly property color boltTone: Qt.tint(Look.line, Qt.alpha(Look.accent, flash))

    function phase(a, b) {
        return Math.max(0, Math.min(1, (grow - a) / (b - a)));
    }

    component Bolt: Rectangle {
        width: rig.boltSize
        height: rig.boltSize
        color: rig.boltTone
        border.width: 1
        border.color: Qt.alpha(Base16.base00, 0.6)
    }

    // a plate with its wide side on the top edge and 45 degree cuts down to the narrow one
    component Trapezoid: Shape {
        id: trap

        property color fill: Look.headFill

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: trap.fill
            strokeColor: Look.hairline
            strokeWidth: 1
            joinStyle: ShapePath.MiterJoin

            PathSvg { path: `M0 0.5 H${trap.width} L${trap.width - trap.height + 0.5} ${trap.height - 0.5} H${trap.height - 0.5} Z` }
        }
    }

    Shape {
        anchors.fill: parent
        visible: rig.run > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Look.line
            strokeWidth: 2
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            capStyle: ShapePath.FlatCap
            startX: rig.mid - rig.reach - rig.climb * rig.rise
            startY: rig.railY - rig.climb * rig.rise

            PathLine { x: rig.mid - rig.reach; y: rig.railY }
            PathLine { x: rig.mid + rig.reach; y: rig.railY }
            PathLine { x: rig.mid + rig.reach + rig.climb * rig.rise; y: rig.railY - rig.climb * rig.rise }
        }
    }

    Repeater {
        model: [-1, 1]

        delegate: Item {
            required property int modelData
            readonly property real tipX: rig.mid + modelData * (rig.reach + rig.climb * rig.rise)

            Rectangle {
                visible: rig.run > 0
                x: parent.tipX - 4
                y: rig.railY - rig.climb * rig.rise - 4
                width: 8
                height: 8
                color: Look.line
            }

            Trapezoid {
                x: rig.mid + modelData * (rig.half + rig.rise) - width / 2
                y: -(1 - rig.snap) * (height + 2)
                width: rig.footW
                height: rig.footH
                visible: rig.snap > 0

                Repeater {
                    model: [-1, 1]

                    delegate: Bolt {
                        required property int modelData

                        x: rig.footW / 2 + modelData * rig.footW * 0.27 - width / 2
                        y: Math.round(rig.footH * 0.42 - height / 2)
                    }
                }
            }
        }
    }

    Item {
        x: rig.mid - rig.mountW / 2
        y: -(1 - rig.slide) * (rig.railY + 4)
        width: rig.mountW
        height: rig.mountH

        // the link the rail is clamped into
        Rectangle {
            x: Math.round(rig.mountW / 2 - width / 2)
            y: rig.mountH
            width: rig.lit ? 2.5 : 2
            height: rig.railY - rig.mountH
            color: rig.tone
        }

        Rectangle {
            x: Math.round(rig.mountW / 2 - width / 2)
            y: Math.round(rig.railY - height / 2)
            width: Math.round(16 * rig.u)
            height: Math.round(10 * rig.u)
            color: Look.headFill
            border.width: 1
            border.color: rig.tone
        }

        Trapezoid {
            anchors.fill: parent
        }

        Rectangle {
            x: rig.mountH * 0.5 + 6
            width: rig.mountW - rig.mountH - 12
            height: 2.5
            color: Look.accent
        }

        Repeater {
            model: [-1, 1]

            delegate: Bolt {
                required property int modelData

                x: Math.round(rig.mountW / 2 + modelData * (rig.mountW / 2 - rig.mountH / 2 - 14 * rig.u) - width / 2)
                y: Math.round(rig.mountH * 0.42 - height / 2)
            }
        }

        Item {
            id: plate

            anchors.fill: parent
        }
    }
}
