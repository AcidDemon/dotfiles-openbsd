import QtQuick
import qs.bar
import qs.theme

// the quiet cross that dismisses or removes
Item {
    id: root

    property alias ink: glyph.color

    signal clicked

    implicitWidth: 22
    implicitHeight: 22

    Plate {
        anchors.fill: parent
        opacity: mouse.containsMouse ? 1 : 0
        radius: 6
        pressed: mouse.pressed

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    Glyph {
        id: glyph

        anchors.centerIn: parent
        text: "\u{F0156}"
        size: 15
        color: Kit.text3
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
