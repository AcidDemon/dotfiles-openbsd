import QtQuick
import qs.bar
import qs.theme

// the dock's text key, small
Rectangle {
    id: key

    required property var look
    property string glyph: ""
    property string label: ""
    property int number: 0
    property bool numbered: true
    property bool accent: false
    property real size: 44
    property real maxWidth: 1000

    signal clicked

    width: Math.min(maxWidth, row.implicitWidth + size * 0.8 * look.k)
    height: size * look.k
    radius: 14 * look.k
    color: accent ? Theme.accClock : Qt.alpha(Theme.fg, mouse.containsMouse ? 0.18 : 0.09)
    // an accent key has no lighter tint to go to
    scale: mouse.pressed ? 0.96 : 1

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 10 * key.look.k

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: key.glyph !== ""
            text: key.glyph
            size: key.size * 0.43 * key.look.k
            color: key.accent ? Theme.onAccent : key.look.soft
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: key.number > 0
            width: 22 * Math.max(0.86, key.look.k)
            height: width
            radius: 6 * key.look.k
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.3)
            opacity: key.numbered ? 1 : 0.55

            Txt {
                anchors.centerIn: parent
                text: key.number
                font.pixelSize: 13
                font.weight: Font.Bold
            }
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, key.maxWidth - 60 * key.look.k)
            visible: text !== ""
            elide: Text.ElideRight
            text: key.label
            textFormat: Text.PlainText
            font.pixelSize: key.look.px(key.size * 0.37)
            font.weight: key.accent ? Font.Bold : Font.Medium
            color: key.accent ? Theme.onAccent : Theme.fg
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: key.clicked()
    }
}
