import QtQuick
import QtQuick.Shapes
import qs.theme
import "Dial.js" as Dial

// A slider bent around the hub. Fills its parent; the hub sits at cx, cy.
Item {
    id: root

    required property real cx
    required property real cy
    required property real r
    // degrees, 0 % and 100 %
    required property real from
    required property real to
    property real value: 0
    property real thickness: 12
    property color tone: Look.accent
    property string glyph
    property string icon
    property bool ticks: true
    readonly property bool hot: area.containsMouse || area.pressed
    readonly property real level: Dial.clamp01(value)
    readonly property real angle: from + (to - from) * level
    property real grown: hot ? 1 : 0

    signal moved(real value)

    function px(radius, degrees) {
        return cx + radius * Math.cos(degrees * Math.PI / 180);
    }

    function py(radius, degrees) {
        return cy + radius * Math.sin(degrees * Math.PI / 180);
    }

    anchors.fill: parent

    Behavior on grown {
        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    component Groove: ShapePath {
        id: groove

        property real sweep: root.to - root.from

        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.r
            radiusY: root.r
            startAngle: root.from
            sweepAngle: groove.sweep
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Groove {
            strokeColor: Look.line
            strokeWidth: root.thickness + 2
        }

        Groove {
            strokeColor: Base16.base02
            strokeWidth: root.thickness
        }

        // nothing at all at 0 %, not even the round cap
        Groove {
            strokeColor: root.level > 0 ? root.tone : "transparent"
            strokeWidth: root.thickness
            sweep: root.angle - root.from
        }
    }

    Repeater {
        model: root.ticks ? 11 : 0

        delegate: Rectangle {
            required property int index
            readonly property bool major: index % 5 === 0
            readonly property real at: root.from + (root.to - root.from) * index / 10
            readonly property real mid: root.r + root.thickness / 2 + 5 + width / 2

            x: root.px(mid, at) - width / 2
            y: root.py(mid, at) - height / 2
            width: major ? 11 : 6
            height: major ? 1.6 : 1
            rotation: at
            antialiasing: true
            color: Look.line
        }
    }

    Rectangle {
        id: knob

        readonly property real size: Math.round((root.icon !== "" ? 32 : root.thickness + 16) + 6 * root.grown)

        x: root.px(root.r, root.angle) - size / 2
        y: root.py(root.r, root.angle) - size / 2
        width: size
        height: size
        radius: size / 2
        color: Base16.base00
        border.width: 2.5
        border.color: root.level > 0 || root.hot ? root.tone : Look.dim

        Text {
            anchors.centerIn: parent
            visible: root.icon === ""
            text: root.glyph
            color: Base16.base05
            font.family: Theme.iconFamily
            font.pixelSize: Math.round(knob.size * 0.5)
        }

        Image {
            anchors.centerIn: parent
            visible: root.icon !== ""
            width: knob.size * 0.66
            height: width
            source: root.icon
            sourceSize: Qt.size(64, 64)
            mipmap: true
        }
    }

    MouseArea {
        id: area

        function seek(event) {
            root.moved(Dial.valueAt(event.x - root.cx, event.y - root.cy, root.from, root.to));
        }

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        containmentMask: QtObject {
            function contains(point: point): bool {
                const dx = point.x - root.cx;
                const dy = point.y - root.cy;
                if (Math.abs(Math.hypot(dx, dy) - root.r) > root.thickness / 2 + 10) return false;
                const angle = (Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
                // the knob reaches past both ends
                return angle > Math.min(root.from, root.to) - 3 && angle < Math.max(root.from, root.to) + 3;
            }
        }
        onPressed: event => seek(event)
        onPositionChanged: event => {
            if (pressed) seek(event);
        }
        onWheel: wheel => root.moved(Dial.clamp01(Math.round((root.level + wheel.angleDelta.y / 120 * 0.05) * 100) / 100))
    }
}
