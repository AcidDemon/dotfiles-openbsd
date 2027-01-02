import QtQuick
import QtQuick.Effects
import qs.bar
import qs.theme

// one floating piece of the bar's plastic; its children sit on its face
Item {
    id: root

    property real radius: height / 2
    // square at the top, for a piece that hangs out from under another one
    property bool hanging: false
    // off for a piece with another one hanging below it, which would lie in the shadow
    property bool casts: true
    // an alarm's line and halo around the edge, also thrown back from below
    property color ring: "transparent"
    property bool clipped: false
    property bool hoverable: false
    readonly property bool hovered: hover.hovered
    // solid accent under the content
    property bool selected: false
    default property alias content: content.data

    signal clicked

    HoverHandler {
        id: hover

        enabled: root.hoverable
    }

    // cast by the bottom edge only, so it spills below the piece instead of darkening its neighbours
    RectangularShadow {
        x: 24
        y: Math.max(0, parent.height - 32)
        visible: root.casts
        width: parent.width - 48
        height: parent.height - y + 16
        radius: height / 2
        blur: 56
        color: Theme.light ? Qt.alpha(Base16.base05, 0.4) : Qt.alpha(Theme.crust, 0.85)
    }

    Rectangle {
        anchors {
            fill: parent
            margins: -7
        }
        visible: root.ring.a > 0
        radius: root.radius + 7
        color: "transparent"
        border.width: 7
        border.color: Qt.alpha(root.ring, 0.1)
    }

    Item {
        anchors.fill: parent
        clip: root.clipped

        Solid {
            radius: root.radius
            hanging: root.hanging
            tone: root.selected ? Theme.accClock : dye(root.hanging ? -0.03 : root.hovered ? 0.04 : 0)
            bounce: root.ring.a > 0 ? Qt.tint(Theme.accClock, root.ring) : Theme.accClock
        }

        Rectangle {
            anchors.fill: parent
            visible: root.ring.a > 0
            radius: root.radius
            color: "transparent"
            border.width: 1.5
            border.color: root.ring
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: root.hoverable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.clicked()
            // the transparent corners are not the piece
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const r = Math.min(root.radius, root.width / 2, root.height / 2);
                    const dx = Math.max(r - point.x, point.x - root.width + r, 0);
                    const dy = Math.max(root.hanging ? 0 : r - point.y, point.y - root.height + r, 0);
                    return point.x >= 0 && point.y >= 0 && point.x < root.width && point.y < root.height && dx * dx + dy * dy <= r * r;
                }
            }
        }

        Item {
            id: content

            anchors.fill: parent
        }
    }
}
