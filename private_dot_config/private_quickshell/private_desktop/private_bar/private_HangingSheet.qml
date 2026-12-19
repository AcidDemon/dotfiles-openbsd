import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.theme

// a sheet that flows out of the bar's sheet above it, with fillets where they meet; what is wider than that
// gets round corners, and at the screen's edge it lies against it
Item {
    id: root

    property color color
    // the bar's, as { left, right } in the bar's window
    property var sheets: []
    // what it hangs from, in the bar's window too
    property real foot: 0
    // where its width is going
    property real target: width
    property real room: 0
    readonly property real fillet: 20
    readonly property real curve: Math.min(fillet, height / 2)
    readonly property real corner: Math.min(26, height / 2)

    readonly property var above: sheets.find(s => foot >= s.left && foot <= s.right) ?? { left: 0, right: 0 }
    readonly property real from: above.left > 0 ? above.left + 2 * fillet : 0
    readonly property real to: above.right < room ? above.right - 2 * fillet : room
    readonly property real place: {
        const fits = target <= to - from;
        const x = Math.max(fits ? from : 0, Math.min(Math.round(foot - target / 2), (fits ? to : room) - target));
        return x < 2 * fillet ? 0 : room - target - x < 2 * fillet ? room - target : x;
    }
    // where it is going
    property real goal: place
    readonly property bool atLeft: goal <= 0
    readonly property bool atRight: goal + target >= room

    RectangularShadow {
        anchors.fill: parent
        radius: root.corner
        blur: 40
        offset.y: 8
        color: Theme.light ? Qt.alpha(Theme.fg, 0.25) : Qt.alpha(Theme.crust, 0.6)
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: root.color

            PathSvg {
                path: {
                    const w = root.width, h = root.height, f = root.curve, r = root.corner;
                    const left = root.atLeft ? `M0 0 V${h + f} A${f} ${f} 0 0 1 ${f} ${h}`
                        : (root.goal >= root.from ? `M${-f} 0 A${f} ${f} 0 0 1 0 ${f}` : `M${r} 0 A${r} ${r} 0 0 0 0 ${r}`) + ` V${h - r} A${r} ${r} 0 0 0 ${r} ${h}`;
                    const right = root.atRight ? ` H${w - f} A${f} ${f} 0 0 1 ${w} ${h + f} V0 Z`
                        : ` H${w - r} A${r} ${r} 0 0 0 ${w} ${h - r}` + (root.goal + root.target <= root.to ? ` V${f} A${f} ${f} 0 0 1 ${w + f} 0 Z` : ` V${r} A${r} ${r} 0 0 0 ${w - r} 0 Z`);
                    return left + right;
                }
            }
        }
    }
}
