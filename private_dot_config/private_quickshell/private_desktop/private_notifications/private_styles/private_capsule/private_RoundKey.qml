import QtQuick
import qs.theme

// a round key like the launcher's shelf chips; `on` fills it with the accent
Item {
    id: root

    property real size: 48
    property string glyph: ""
    property real glyphSize: Math.round(size * 0.4)
    property bool on: false
    property bool onAccent: false
    property string badge: ""
    readonly property bool hovered: mouse.containsMouse
    readonly property color ink: on || onAccent ? Theme.onAccent : Base16.base05
    default property alias content: face.data

    signal clicked
    signal rightClicked

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.45

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast }
    }

    Rectangle {
        id: face

        anchors.fill: parent
        radius: height / 2
        color: root.on ? Theme.accClock
            : root.onAccent ? Qt.alpha(Theme.onAccent, root.hovered ? 0.26 : 0.14)
            : Qt.alpha(Base16.base02, root.hovered ? 1 : 0.7)
        border.width: root.on || root.onAccent ? 0 : 1
        border.color: Qt.alpha(Base16.base05, root.hovered ? 0.35 : 0.1)
        scale: mouse.pressed ? 0.94 : root.hovered ? 1.06 : 1

        Behavior on scale {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
        }

        Text {
            anchors.centerIn: parent
            text: root.glyph
            color: root.ink
            font.family: Theme.iconFamily
            font.pixelSize: root.glyphSize
        }
    }

    CountBadge {
        text: root.badge
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => event.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }
}
