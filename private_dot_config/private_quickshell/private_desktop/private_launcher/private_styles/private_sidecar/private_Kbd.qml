import QtQuick
import qs.bar
import qs.theme

// a flat key cap with a darker lip
Rectangle {
    id: root

    property string text
    property color fill: Base16.base02
    property color ink: Theme.fg
    property bool lip: true

    implicitWidth: Math.max(26, label.implicitWidth + 14)
    implicitHeight: 26
    radius: 7
    color: lip ? Base16.base03 : fill

    Rectangle {
        width: parent.width
        height: parent.height - (root.lip ? 2 : 0)
        radius: parent.radius
        color: root.fill
    }

    Txt {
        id: label

        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.lip ? -1 : 0
        text: root.text
        textFormat: Text.PlainText
        font.pixelSize: 12
        color: root.ink
    }
}
