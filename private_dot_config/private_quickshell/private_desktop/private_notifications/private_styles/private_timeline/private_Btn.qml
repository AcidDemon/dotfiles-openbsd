import QtQuick
import qs.bar
import qs.theme

Rectangle {
    id: root

    property string text: ""
    property string glyph: ""
    // the number key that runs it
    property string hint: ""
    property real size: 14
    property bool primary: false
    property bool accent: false
    property real maxWidth: 240
    readonly property color base: accent ? Theme.accClock : primary ? Base16.base02 : Base16.base01
    readonly property color ink: accent ? Theme.onAccent : Theme.fg

    signal clicked

    implicitWidth: Math.min(maxWidth, Math.max(implicitHeight, row.implicitWidth + (text === "" ? 14 : 22)))
    implicitHeight: 30
    radius: 8
    opacity: enabled ? 1 : 0.4
    color: mouse.pressed ? Qt.tint(base, Qt.alpha(ink, 0.2)) : mouse.containsMouse ? Qt.tint(base, Qt.alpha(ink, 0.1)) : base
    border.width: accent || primary ? 0 : 1
    border.color: Base16.base03

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 7

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hint !== ""
            text: root.hint
            font.pixelSize: root.size - 1
            font.weight: Font.Bold
            color: Theme.accClock
        }

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            size: root.size + 3
            color: root.ink
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            width: Math.min(implicitWidth, root.maxWidth - 22 - (root.hint === "" ? 0 : 18))
            text: root.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: root.size
            color: root.ink
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
