import QtQuick
import qs.bar
import qs.theme

// The island's button: a round glyph, or a pill with a label and the key that runs it.
Rectangle {
    id: root

    property string glyph: ""
    property real glyphSize: 18
    property string label: ""
    property real labelSize: 14
    property string key: ""
    property bool primary: false
    property color fill: Ink.well
    property color ink: primary ? Theme.onAccent : Theme.fg
    readonly property color resting: primary ? Ink.accent : fill

    signal clicked

    implicitHeight: 34
    implicitWidth: label === "" ? implicitHeight : content.implicitWidth + 28
    radius: height / 2
    color: mouse.containsMouse ? Ink.hover(resting) : resting
    border.width: Theme.light && !primary ? 1 : 0
    border.color: Ink.wellEdge
    opacity: enabled ? 1 : 0.45

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: 8

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            size: root.glyphSize
            color: root.ink
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label !== ""
            width: Math.min(implicitWidth, 260)
            elide: Text.ElideRight
            text: root.label
            textFormat: Text.PlainText
            font.pixelSize: root.labelSize
            color: root.ink
        }

        Kbd {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.key !== ""
            key: root.key
            color: Qt.tint(root.resting, Qt.alpha(root.ink, 0.2))
            ink: root.ink
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
