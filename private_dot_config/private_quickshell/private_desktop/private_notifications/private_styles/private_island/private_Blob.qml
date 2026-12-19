import QtQuick
import QtQuick.Shapes

// The island's body. At rest it is the bar's pill: same fill, same hairline.
Shape {
    id: root

    property string outline: ""
    readonly property real lightDepth: 340

    preferredRendererType: Shape.CurveRenderer
    containsMode: Shape.FillContains

    ShapePath {
        strokeWidth: 1
        strokeColor: Ink.edge
        fillGradient: LinearGradient {
            y2: root.lightDepth
            GradientStop { position: 34 / root.lightDepth; color: Ink.body }
            GradientStop { position: 78 / root.lightDepth; color: Ink.lit }
            GradientStop { position: 1; color: Ink.body }
        }

        PathSvg {
            path: root.outline
        }
    }
}
