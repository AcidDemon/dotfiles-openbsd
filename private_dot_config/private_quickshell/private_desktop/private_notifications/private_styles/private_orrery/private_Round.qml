import QtQuick
import qs.theme

// a round key
Rectangle {
    id: root

    property string glyph
    property bool active: false
    property real size: 28

    signal clicked

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    opacity: enabled ? 1 : 0.4
    color: active ? (area.containsMouse ? Qt.tint(Look.accent, Qt.alpha(Look.strong, 0.2)) : Look.accent)
        : area.containsMouse ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : Base16.base01
    border.color: active || area.containsMouse ? Look.accent : Look.line

    Text {
        anchors.centerIn: parent
        text: root.glyph
        color: root.active ? Theme.onAccent : Base16.base05
        font.family: Theme.iconFamily
        font.pixelSize: Math.round(root.size * 0.54)
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
