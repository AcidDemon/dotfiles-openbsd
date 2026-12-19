import QtQuick
import qs.bar

// a raised key; lit means on or the one to press
Item {
    id: root

    property string glyph: ""
    property string label: ""
    property string hint: ""
    property bool lit: false
    property int glyphSize: 16
    property int labelSize: 13
    property alias radius: plate.radius
    readonly property color ink: lit ? Kit.litInk : Kit.text
    // from the label's own width, so a narrower key elides it
    readonly property real extras: 24 + (glyph !== "" ? glyphText.width + 7 : 0) + (hint !== "" ? cap.width + 7 : 0)
    default property alias content: plate.data

    signal clicked
    signal rightClicked

    implicitWidth: label === "" ? implicitHeight : Math.ceil(caption.implicitWidth) + extras
    implicitHeight: 30
    opacity: enabled ? 1 : 0.45

    Plate {
        id: plate

        anchors.fill: parent
        kind: root.lit ? "lit" : "key"
        hovered: mouse.containsMouse
        pressed: mouse.pressed
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 7

        Glyph {
            id: glyphText

            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            size: root.glyphSize
            color: root.ink
        }

        Mono {
            id: caption

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), root.width - root.extras))
            visible: root.label !== ""
            text: root.label
            font.pixelSize: root.labelSize
            font.weight: root.lit ? Font.Bold : Font.Normal
            color: root.ink
        }

        Kbd {
            id: cap

            anchors.verticalCenter: parent.verticalCenter
            visible: root.hint !== ""
            text: root.hint
            ink: root.ink
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onClicked: event => event.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }
}
