import QtQuick
import qs.bar
import qs.theme

// a toggle: the disc carries the state, the text names it
Rectangle {
    id: root

    property string glyph: ""
    property string title: ""
    property string status: ""
    property bool on: false
    property bool focused: false
    readonly property color resting: on ? Qt.tint(Ink.well, Qt.alpha(Ink.accent, Theme.light ? 0.18 : 0.24)) : Ink.well

    signal clicked
    signal rightClicked

    implicitHeight: 64
    radius: height / 2
    color: mouse.containsMouse ? Ink.hover(resting) : resting
    border.width: focused ? 2 : Theme.light ? 1 : 0
    border.color: focused ? Ink.accent : Ink.wellEdge
    opacity: enabled ? 1 : 0.45

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Rectangle {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        radius: 20
        color: root.on ? Ink.accent : Ink.wellHigh

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        Glyph {
            anchors.centerIn: parent
            text: root.glyph
            size: 20
            color: root.on ? Theme.onAccent : Ink.dim
        }
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: 62
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 1

        Txt {
            width: parent.width
            text: root.title
            elide: Text.ElideRight
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }

        Txt {
            width: parent.width
            text: root.status
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 14
            color: root.on ? Theme.fg : Ink.dim
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton) root.rightClicked();
            else root.clicked();
        }
    }
}
