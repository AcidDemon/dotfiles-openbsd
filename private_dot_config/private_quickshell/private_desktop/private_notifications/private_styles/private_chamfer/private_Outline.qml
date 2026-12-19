import QtQuick
import QtQuick.Shapes

// the bar's plate outline: deep cuts on the falling diagonal, light ones on the other; `mirrored` swaps them
Shape {
    id: outline

    property bool mirrored: false
    property real deep: Look.cut
    property real light: Look.nick
    property color fill: Look.plateFill
    property color stroke: Look.hairline
    property real strokeWidth: 1
    property bool dashed: false
    readonly property real tl: mirrored ? deep : light
    readonly property real tr: mirrored ? light : deep
    readonly property real br: mirrored ? deep : light
    readonly property real bl: mirrored ? light : deep
    readonly property string path: {
        const w = width, h = height, e = strokeWidth / 2;
        return `M${tl} ${e} H${w - tr} L${w - e} ${tr} V${h - br} L${w - br} ${h - e} H${bl} L${e} ${h - bl} V${tl} Z`;
    }

    // the slanted edge at one end, from its top
    function slope(right) {
        const w = width, h = height;
        if (right) return mirrored ? [w, h - br, w - br, h] : [w - tr, 0, w, tr];
        return mirrored ? [tl, 0, 0, tl] : [0, h - bl, bl, h];
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: outline.fill
        strokeColor: outline.stroke
        strokeWidth: outline.strokeWidth
        strokeStyle: outline.dashed ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: [2.5, 2]
        joinStyle: ShapePath.MiterJoin

        PathSvg { path: outline.path }
    }
}
