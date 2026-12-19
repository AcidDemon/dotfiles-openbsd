import QtQuick

// one entry in the panel's list
Plate {
    id: root

    required property var entry
    property bool selected: false
    property alias enterAction: note.enterAction
    property alias filtering: note.filtering

    signal opened
    signal picked
    signal closed
    signal ran(var action)

    implicitHeight: note.implicitHeight + 24
    radius: 10
    kind: note.critical ? "critical" : selected ? "selected" : "card"
    lift: mouse.containsMouse && !selected ? 0.4 : 0

    MouseArea {
        id: mouse

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onClicked: event => event.button === Qt.RightButton ? root.picked() : root.opened()
    }

    Note {
        id: note

        x: 14
        y: 12
        width: parent.width - 26
        entry: root.entry
        selected: root.selected
        onClosed: root.closed()
        onRan: action => root.ran(action)
    }

    Rectangle {
        anchors.fill: parent
        visible: root.selected
        radius: parent.radius
        color: "transparent"
        border.width: 2
        border.color: Kit.accent
    }
}
