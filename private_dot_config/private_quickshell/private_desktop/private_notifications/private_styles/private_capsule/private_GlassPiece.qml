import QtQuick
import QtQuick.Effects
import Quickshell
import qs.theme

// one floating frosted piece; its children sit on the glass
Item {
    id: root

    property real radius: height / 2
    // square at the top, for a piece that hangs out from under another one
    property bool hanging: false
    // off for a piece with another one hanging below it, which would lie in the shadow
    property bool casts: true
    property real glass: Theme.light ? 0.68 : 0.72
    // the rim and the halo around it; transparent draws the plain hairline edge
    property color ring: "transparent"
    property bool clipped: false
    property bool hoverable: false
    readonly property bool hovered: hover.hovered
    // solid accent under the content
    property bool selected: false
    // the parent's place in the window: a Region follows its item but not the item's parents
    property point origin
    // a pixel inside the glass: blur ends in whole pixels, and those steps would show around the smooth corners
    readonly property Region region: Region {
        readonly property real corner: Math.min(root.radius, root.width / 2, root.height / 2) - 1

        x: Math.round(root.origin.x + root.x) + 1
        y: Math.round(root.origin.y + root.y) + 1
        width: root.visible ? Math.max(0, Math.round(root.width) - 2) : 0
        height: Math.max(0, Math.round(root.height) - 2)
        radius: corner
        topLeftRadius: root.hanging ? 0 : corner
        topRightRadius: root.hanging ? 0 : corner
    }
    default property alias content: content.data

    signal clicked

    HoverHandler {
        id: hover

        enabled: root.hoverable
    }

    // cast by the bottom edge only, so it spills below the glass instead of darkening it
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

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        topLeftRadius: root.hanging ? 0 : radius
        topRightRadius: root.hanging ? 0 : radius
        color: Qt.alpha(Base16.base00, root.glass)
        clip: root.clipped

        Rectangle {
            anchors.fill: parent
            visible: opacity > 0
            radius: parent.radius
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            color: root.selected ? Theme.accClock : Base16.base05
            opacity: root.selected ? 1 : root.hovered ? 0.06 : 0

            Behavior on opacity {
                NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
            }
        }

        // the edge, with the glass painted under it, which a Rectangle leaves out under its own border
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            color: "transparent"
            border.width: root.ring.a > 0 ? 1.5 : 1
            border.color: root.ring.a > 0 ? root.ring : Qt.alpha(Base16.base05, 0.3)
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
