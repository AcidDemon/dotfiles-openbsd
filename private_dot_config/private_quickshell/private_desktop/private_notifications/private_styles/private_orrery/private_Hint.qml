import QtQuick
import qs.theme

Row {
    id: root

    property string key
    property string label

    spacing: 7

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: keyText.implicitWidth + 14
        implicitHeight: 22
        radius: 6
        color: Base16.base02
        border.color: Look.line

        Mono {
            id: keyText

            anchors.centerIn: parent
            text: root.key
            color: Base16.base05
            font.pixelSize: 13
        }
    }

    Mono {
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        text: root.label
        font.pixelSize: 13
    }
}
