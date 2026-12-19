import QtQuick
import QtQuick.Shapes
import qs.theme

// 0 to 1, clockwise from the top
Shape {
    id: root

    property real progress: 0
    property real thickness: 3

    preferredRendererType: Shape.CurveRenderer

    component Arc: ShapePath {
        id: arc

        property real part: 1

        strokeWidth: root.thickness
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: root.width / 2
            centerY: root.height / 2
            radiusX: root.width / 2 - root.thickness / 2 - 0.5
            radiusY: radiusX
            startAngle: -90
            sweepAngle: 360 * arc.part
        }
    }

    Arc {
        strokeColor: Qt.alpha(Base16.base05, 0.16)
    }

    Arc {
        part: Math.max(0, Math.min(1, root.progress))
        strokeColor: part > 0 ? Theme.accClock : "transparent"
    }
}
