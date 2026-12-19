import QtQuick
import QtQuick.Shapes

// the bar's step meter as a slider: slanted segments, each a little taller, as many as the width holds;
// none lit at 0
Item {
    id: meter

    property real value: 0
    property color tint: Look.accent
    readonly property real pitch: 9
    readonly property real bar: 5
    readonly property real low: 8
    readonly property real high: 22
    readonly property int count: Math.max(2, Math.floor((width - bar - high * 0.6) / pitch) + 1)
    readonly property int lit: Math.round(count * Math.max(0, Math.min(1, value)))

    signal moved(real value)

    function segments(from, to) {
        let p = "";
        for (let i = from; i < to; i++) {
            const h = low + (high - low) * i / (count - 1);
            const x = i * pitch;
            const slant = h * 0.6;
            p += `M${x + slant} ${y0 + high} L${x} ${y0 + high - h} H${x + bar} L${x + slant + bar} ${y0 + high} Z `;
        }
        return p || "M0 0";
    }

    readonly property real y0: (height - high) / 2

    implicitHeight: 30

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: meter.tint

            PathSvg { path: meter.segments(0, meter.lit) }
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: Look.unlit

            PathSvg { path: meter.segments(meter.lit, meter.count) }
        }
    }

    MouseArea {
        function set(x) {
            meter.moved(Math.max(0, Math.min(1, x / (meter.count * meter.pitch))));
        }

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onPressed: event => set(event.x)
        onPositionChanged: event => { if (pressed) set(event.x); }
        onWheel: event => meter.moved(Math.max(0, Math.min(1, meter.value + (event.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
