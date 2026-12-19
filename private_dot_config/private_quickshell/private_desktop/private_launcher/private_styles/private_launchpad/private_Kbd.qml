import QtQuick
import qs.bar
import qs.theme

// a key hint: the keycap, then what it does
Row {
    id: root

    property string key: ""
    property string label: ""
    property real size: 15

    spacing: size * 0.4

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: cap.implicitWidth + root.size
        height: cap.implicitHeight + root.size * 0.25
        radius: root.size * 0.45
        color: Qt.alpha(Theme.fg, 0.07)
        border.width: 1
        border.color: Qt.alpha(Theme.fg, 0.28)

        Txt {
            id: cap

            anchors.centerIn: parent
            text: root.key
            textFormat: Text.PlainText
            font.pixelSize: root.size
            font.weight: Font.DemiBold
        }
    }

    Txt {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.label !== ""
        text: root.label
        textFormat: Text.PlainText
        font.pixelSize: root.size
        font.weight: Font.Normal
        color: Theme.fgDim
    }
}
