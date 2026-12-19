import QtQuick
import QtQuick.Shapes

// the deep cuts of an outline, lit a little way in
Shape {
    id: edges

    required property Item shape
    property bool lit: false
    property color color: Look.accent

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: Qt.alpha(edges.color, edges.lit ? 1 : 0.75)
        strokeWidth: 2
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap

        PathSvg {
            path: {
                const o = 3.5, t = 2;
                let p = "";
                for (const right of [false, true]) {
                    const [x1, y1, x2, y2] = edges.shape.slope(right);
                    const dx = Math.sign(x2 - x1), nx = right ? -1 : 1, ny = -nx * dx;
                    p += `M${x1 + o * nx + t * dx} ${y1 + o * ny + t} L${x2 + o * nx - t * dx} ${y2 + o * ny - t} `;
                }
                return p;
            }
        }
    }
}
