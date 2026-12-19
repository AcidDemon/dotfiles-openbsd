import QtQuick
import qs.bar
import qs.theme

// a key and what it does, clickable when that is something the mouse can do too
Item {
    id: root

    required property var look
    property string cap: ""
    property string label: ""
    property bool clickable: false

    signal clicked

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row

        spacing: 8 * root.look.k

        Rectangle {
            width: key.implicitWidth + 16 * root.look.k
            height: 28 * Math.max(0.86, root.look.k)
            radius: 8 * root.look.k
            color: Qt.alpha(Theme.fg, mouse.containsMouse ? 0.2 : 0.08)
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.28)

            Txt {
                id: key

                anchors.centerIn: parent
                text: root.cap
                font.pixelSize: root.look.px(17)
                font.weight: Font.DemiBold
            }
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: root.label
            textFormat: Text.PlainText
            font.pixelSize: root.look.px(17)
            font.weight: Font.Normal
            color: mouse.containsMouse ? Theme.fg : root.look.soft
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: root.clickable
        onClicked: root.clicked()
    }
}
