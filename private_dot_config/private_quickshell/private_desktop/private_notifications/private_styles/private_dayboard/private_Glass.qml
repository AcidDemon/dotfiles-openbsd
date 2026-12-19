import QtQuick
import QtQuick.Effects
import Quickshell
import qs.theme

// the board's one material; swallows clicks, so only the desktop between the cards closes
Rectangle {
    id: glass

    required property var look
    property bool scrolls: false
    property bool blurred: true
    property real shadow: 0
    readonly property Region region: Region {
        item: glass.blurred && glass.visible ? glass : null
        radius: glass.radius
    }

    signal clicked

    radius: 22 * look.k
    color: look.glass
    border.width: 1
    border.color: look.line

    Component.onCompleted: look.glasses = look.glasses.concat(glass)
    Component.onDestruction: if (look) look.glasses = look.glasses.filter(g => g !== glass)
    onClicked: look.bare()

    // cast by the bottom only, so it falls below the glass instead of darkening it
    RectangularShadow {
        z: -1
        y: parent.height - height
        width: parent.width
        height: Math.min(parent.height, 2 * parent.radius)
        radius: parent.radius
        offset.y: 18 * glass.look.k
        blur: 50 * glass.look.k
        spread: -10 * glass.look.k
        color: Theme.light ? Qt.alpha(Theme.fg, 0.4) : Qt.alpha(Theme.crust, 0.7)
        opacity: glass.shadow
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: glass.clicked()
    }
}
