import QtQuick
import qs.bar
import qs.theme

Rectangle {
    id: root

    property alias text: input.text
    property alias validator: input.validator
    property alias maximumLength: input.maximumLength
    property Item next: null
    property string placeholder: ""
    property real size: 15
    property bool invalid: false
    readonly property Item entry: input
    readonly property bool focused: input.activeFocus

    signal accepted
    signal escaped

    function focusInput() {
        input.forceActiveFocus();
    }

    implicitHeight: 32
    radius: 8
    color: invalid ? Theme.fieldInvalid : Base16.base01
    border.width: focused ? 2 : 1
    border.color: focused ? Theme.accClock : Base16.base03

    TextInput {
        id: input

        anchors {
            left: parent.left
            right: parent.right
            leftMargin: 10
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        color: Theme.fg
        selectionColor: Theme.accClock
        selectedTextColor: Theme.onAccent
        font.family: Theme.fontFamily
        font.pixelSize: root.size
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        clip: true
        KeyNavigation.tab: root.next
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.escaped()

        Txt {
            visible: input.text === ""
            text: root.placeholder
            font.pixelSize: root.size
            font.weight: Font.Normal
            color: Theme.fgDim
        }
    }
}
