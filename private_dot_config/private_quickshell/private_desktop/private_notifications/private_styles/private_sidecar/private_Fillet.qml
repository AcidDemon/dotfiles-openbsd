import QtQuick
import QtQuick.Shapes

// the concave corner that joins a tab to the edge on its right, above it or below;
// it reaches one pixel into the tab, so no seam shows between them
Shape {
    id: root

    required property color color
    required property real size
    property bool below: false

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer
    transform: Scale {
        origin.y: root.size / 2
        yScale: root.below ? -1 : 1
    }

    ShapePath {
        strokeColor: "transparent"
        fillColor: root.color
        startX: root.size
        startY: 0

        PathLine { x: root.size; y: root.size + 1 }
        PathLine { x: 0; y: root.size + 1 }
        PathLine { x: 0; y: root.size }
        PathArc {
            x: root.size
            y: 0
            radiusX: root.size
            radiusY: root.size
            direction: PathArc.Counterclockwise
        }
    }
}
