import QtQuick
import QtQuick.Shapes
import qs.theme

// corner brackets bent round the deep cuts, top right and bottom left
Shape {
    id: brackets

    property real deep: 9
    property real arm: 8
    property color color: Look.accent
    property bool shown: false

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 1.12
    preferredRendererType: Shape.CurveRenderer

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast }
    }

    Behavior on scale {
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    ShapePath {
        strokeColor: brackets.color
        strokeWidth: 2
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap
        joinStyle: ShapePath.MiterJoin

        PathSvg {
            path: {
                const w = brackets.width, h = brackets.height, d = brackets.deep, a = brackets.arm;
                return `M${w - d - a} 1 H${w - d} L${w - 1} ${d} V${d + a} M${d + a} ${h - 1} H${d} L1 ${h - d} V${h - d - a}`;
            }
        }
    }
}
