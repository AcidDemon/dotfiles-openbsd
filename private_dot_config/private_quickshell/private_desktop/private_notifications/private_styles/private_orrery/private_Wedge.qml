import QtQuick
import QtQuick.Shapes
import qs.theme

// one quick toggle, a segment of the ring around the hub
Item {
    id: root

    required property real cx
    required property real cy
    required property real inner
    required property real outer
    // degrees
    required property real mid
    // 0 folded to 1 fanned out
    property real fan: 1
    readonly property real half: 11 * fan
    property string glyph
    property string title
    property string status
    property bool on: false
    property bool compact: false
    readonly property bool hovered: area.containsMouse
    readonly property real textWidth: 22 * Math.PI / 180 * (inner + outer) / 2 - 8

    signal clicked
    signal rightClicked

    function px(radius, degrees) {
        return cx + radius * Math.cos(degrees * Math.PI / 180);
    }

    function py(radius, degrees) {
        return cy + radius * Math.sin(degrees * Math.PI / 180);
    }

    anchors.fill: parent

    Shape {
        id: sector

        // full size at the origin, so the mask needs no coordinate mapping
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        containsMode: Shape.FillContains

        ShapePath {
            fillColor: root.on ? (root.hovered ? Qt.tint(Look.accent, Qt.alpha(Look.strong, 0.2)) : Look.accent)
                : root.hovered ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : Base16.base02
            strokeColor: root.on || root.hovered ? Look.accent : Look.line
            strokeWidth: 1
            startX: root.px(root.outer, root.mid - root.half)
            startY: root.py(root.outer, root.mid - root.half)

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.outer
                radiusY: root.outer
                startAngle: root.mid - root.half
                sweepAngle: 2 * root.half
                moveToStart: false
            }

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.inner
                radiusY: root.inner
                startAngle: root.mid + root.half
                sweepAngle: -2 * root.half
                moveToStart: false
            }

            PathLine {
                x: root.px(root.outer, root.mid - root.half)
                y: root.py(root.outer, root.mid - root.half)
            }
        }

        MouseArea {
            id: area

            anchors.fill: parent
            containmentMask: sector
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: event => event.button === Qt.RightButton ? root.rightClicked() : root.clicked()
        }
    }

    Column {
        x: root.px((root.inner + root.outer) / 2 + 2, root.mid) - width / 2
        y: root.py((root.inner + root.outer) / 2 + 2, root.mid) - height / 2
        width: root.textWidth
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.glyph
            color: root.on ? Theme.onAccent : Base16.base05
            font.family: Theme.iconFamily
            font.pixelSize: 22
        }

        Name {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.title
            color: root.on ? Theme.onAccent : Base16.base05
            font.pixelSize: 15
            font.variableAxes: ({ wdth: root.compact ? 88 : 96 })
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            lineHeight: 0.92
        }

        Name {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.status
            color: root.on ? Theme.onAccent : Look.soft
            font.pixelSize: 14
            font.weight: 450
            font.variableAxes: ({ wdth: root.compact ? 88 : 96 })
        }
    }
}
