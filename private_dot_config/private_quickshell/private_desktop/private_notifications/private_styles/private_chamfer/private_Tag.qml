import QtQuick
import qs.theme

// a small cut-corner label
Item {
    id: tag

    property alias text: label.text
    property color ink: Look.soft
    property color fill: Look.seatFill
    property color stroke: Look.hairline

    implicitWidth: label.implicitWidth + 16
    implicitHeight: 22

    Outline {
        anchors.fill: parent
        deep: 6
        light: 2
        fill: tag.fill
        stroke: tag.stroke
    }

    Text {
        id: label

        anchors.centerIn: parent
        color: tag.ink
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: 600
        font.letterSpacing: 1
    }
}
