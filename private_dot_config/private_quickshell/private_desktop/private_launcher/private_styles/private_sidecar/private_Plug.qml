import QtQuick
import QtQuick.Shapes

// the selection: a bar running into the column edge, joined to it by concave fillets, with an
// accent spine on the edge that fades out above and below
Item {
    id: root

    property color color
    property color spineColor: "transparent"
    property bool spine: false
    property real inset: 14
    property real radius: 16
    property real fillet: 18
    // the fillets sit left of the spine
    readonly property real filletRight: root.spine ? 4 : 0
    readonly property real reach: 170

    component Fillet: Shape {
        id: fillet

        property bool down: false

        x: root.width - root.filletRight - root.fillet
        y: down ? root.height : -root.fillet
        width: root.fillet
        height: root.fillet
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.y: root.fillet / 2
            yScale: fillet.down ? -1 : 1
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: root.color
            startX: root.fillet
            startY: 0

            PathLine { x: root.fillet; y: root.fillet }
            PathLine { x: 0; y: root.fillet }
            PathArc {
                x: root.fillet
                y: 0
                radiusX: root.fillet
                radiusY: root.fillet
                direction: PathArc.Counterclockwise
            }
        }
    }

    Rectangle {
        x: root.inset
        width: root.width - root.inset
        height: root.height
        color: root.color
        topLeftRadius: root.radius
        bottomLeftRadius: root.radius
    }

    Fillet {}

    Fillet {
        down: true
    }

    Rectangle {
        id: spineBar

        readonly property real solid: (root.reach - root.fillet - 6) / height

        visible: root.spine
        x: root.width - 4
        y: -root.reach
        width: 4
        height: root.height + 2 * root.reach
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.spineColor, 0) }
            GradientStop { position: spineBar.solid; color: root.spineColor }
            GradientStop { position: 1 - spineBar.solid; color: root.spineColor }
            GradientStop { position: 1; color: Qt.alpha(root.spineColor, 0) }
        }
    }
}
