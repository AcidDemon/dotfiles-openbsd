import QtQuick
import qs.bar
import qs.theme

// a flat square key with a glyph
Rectangle {
    id: root

    property string glyph
    property real size: 34
    property color fill: Base16.base02
    property color ink: Theme.fg

    signal clicked

    implicitWidth: size
    implicitHeight: size
    radius: 10
    color: mouse.containsMouse ? Qt.tint(fill, Qt.alpha(ink, 0.14)) : fill

    Glyph {
        anchors.centerIn: parent
        text: root.glyph
        size: Math.round(root.size / 2)
        color: root.ink
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
