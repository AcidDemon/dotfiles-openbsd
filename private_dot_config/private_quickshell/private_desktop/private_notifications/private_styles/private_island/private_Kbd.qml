import QtQuick
import qs.bar
import qs.theme

// a key name on a small cap
Rectangle {
    id: root

    property string key: ""
    property color ink: Theme.fg

    implicitWidth: Math.max(22, cap.implicitWidth + 12)
    implicitHeight: 22
    radius: 7
    color: Ink.wellHigh

    Txt {
        id: cap

        anchors.centerIn: parent
        text: root.key
        font.pixelSize: 13
        color: root.ink
    }
}
