import QtQuick
import QtQuick.Shapes

// a wire through `points` ([x, y] pairs) with a square pin at each end; `lit` runs it in the accent
Shape {
    id: wire

    property var points: []
    property bool lit: false
    property color color: lit ? Look.accent : Look.line
    property bool dashed: false

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: wire.points.length > 1 ? wire.color : "transparent"
        strokeWidth: wire.lit ? 2.5 : 2
        fillColor: "transparent"
        strokeStyle: wire.dashed ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: [2, 2]
        joinStyle: ShapePath.MiterJoin
        capStyle: ShapePath.FlatCap

        PathSvg { path: wire.points.length > 1 ? "M" + wire.points.map(p => `${p[0]} ${p[1]}`).join(" L") : "M0 0" }
    }

    ShapePath {
        strokeColor: "transparent"
        fillColor: wire.points.length > 1 ? wire.color : "transparent"

        PathSvg {
            path: wire.points.length > 1 ? [wire.points[0], wire.points[wire.points.length - 1]].map(p => `M${p[0] - 4} ${p[1] - 4} h8 v8 h-8 Z`).join(" ") : "M0 0"
        }
    }
}
