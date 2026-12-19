import QtQuick
import qs.bar
import qs.theme

Rectangle {
    id: root

    property alias text: input.text
    property alias validator: input.validator
    property string placeholder: ""
    property string glyph: ""
    readonly property bool editing: input.activeFocus

    signal accepted
    signal escaped

    function focusInput() {
        input.forceActiveFocus();
    }

    implicitHeight: 40
    radius: height / 2
    color: mouse.containsMouse && !editing ? Ink.hover(Ink.well) : Ink.well
    border.width: editing ? 2 : Theme.light ? 1 : 0
    border.color: editing ? Ink.accent : Ink.wellEdge

    // the text itself is only one line high; a click beside it would reach the hub and leave the field
    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
        onPressed: input.forceActiveFocus()
    }

    Glyph {
        id: icon

        x: 14
        anchors.verticalCenter: parent.verticalCenter
        visible: root.glyph !== ""
        text: root.glyph
        size: 17
        color: Ink.dim
    }

    TextInput {
        id: input

        anchors {
            left: parent.left
            right: parent.right
            leftMargin: icon.visible ? 40 : 16
            rightMargin: 16
            verticalCenter: parent.verticalCenter
        }
        color: Theme.fg
        selectionColor: Ink.accent
        selectedTextColor: Theme.onAccent
        font.family: Theme.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        maximumLength: 200
        clip: true
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.escaped()

        Txt {
            visible: input.text === ""
            text: root.placeholder
            font.pixelSize: 15
            color: Ink.dim
        }
    }
}
