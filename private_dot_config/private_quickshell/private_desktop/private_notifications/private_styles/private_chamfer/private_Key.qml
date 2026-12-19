import QtQuick
import qs.bar
import qs.theme

// a cut seat with a glyph or a word: filled with the accent when on, bracketed on hover
Item {
    id: key

    property string glyph: ""
    property string label: ""
    property color ink: Look.soft
    property bool on: false
    property real size: 38
    property real glyphSize: 20
    readonly property bool hovered: mouse.containsMouse

    signal clicked
    signal rightClicked

    implicitWidth: label === "" ? size : row.implicitWidth + 22
    implicitHeight: size
    opacity: enabled ? 1 : 0.4

    Outline {
        anchors.fill: parent
        deep: 8
        light: 3
        fill: key.on ? Look.accent : key.label !== "" ? Look.seatFill : "transparent"
        stroke: key.on ? Look.accent : key.label !== "" ? Look.slotStroke : "transparent"
    }

    Brackets {
        anchors.fill: parent
        deep: 8
        arm: 6
        shown: key.hovered && !key.on
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 7

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: key.glyph !== ""
            text: key.glyph
            size: key.glyphSize
            renderType: Text.QtRendering
            color: key.on ? Theme.onAccent : key.ink
        }

        Word {
            anchors.verticalCenter: parent.verticalCenter
            visible: key.label !== ""
            text: key.label
            font.pixelSize: 14
            font.weight: 600
            color: key.on ? Theme.onAccent : Look.strong
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => event.button === Qt.RightButton ? key.rightClicked() : key.clicked()
    }
}
