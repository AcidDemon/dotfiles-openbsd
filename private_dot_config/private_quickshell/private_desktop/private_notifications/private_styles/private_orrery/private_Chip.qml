import QtQuick
import qs.theme

Rectangle {
    id: root

    property string key
    property string text
    property string glyph
    property bool primary: false
    property real textSize: 15

    signal clicked

    implicitWidth: row.implicitWidth + (key ? 8 : glyph ? 11 : 16) + 16
    implicitHeight: 38
    radius: height / 2
    color: primary ? Qt.tint(Base16.base01, Qt.alpha(Look.accent, area.containsMouse ? 0.36 : 0.2))
        : area.containsMouse ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : Base16.base02
    border.color: primary || area.containsMouse ? Look.accent : Look.line

    Row {
        id: row

        x: root.key ? 8 : root.glyph ? 11 : 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Hint {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.key !== ""
            key: root.key
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            color: Look.dim
            font.family: Theme.iconFamily
            font.pixelSize: root.textSize + 1
        }

        Name {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            text: root.text
            color: root.primary ? Look.strong : Base16.base05
            font.pixelSize: root.textSize
            font.weight: 560
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
