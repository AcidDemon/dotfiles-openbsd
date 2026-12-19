import QtQuick
import qs.theme

// the launcher's shelf badge, on the top right of a round thing
Rectangle {
    id: root

    property string text: ""
    property bool critical: false

    anchors {
        top: parent.top
        right: parent.right
        topMargin: -5
        rightMargin: -7
    }
    visible: text !== ""
    width: Math.max(24, label.implicitWidth + 12)
    height: 24
    radius: 12
    color: critical ? Theme.stCritical : Base16.base05
    border.width: 2
    border.color: Qt.alpha(Base16.base00, 0.8)

    Mono {
        id: label

        anchors.centerIn: parent
        text: root.text
        font.pixelSize: 12
        font.weight: Font.Bold
        color: root.critical ? Theme.onAccent : Base16.base00
    }
}
