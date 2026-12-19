import QtQuick
import Quickshell.Widgets
import qs.bar

// the sender's icon, a bell when it has none
IconImage {
    id: icon

    required property var look
    property var note

    source: look.iconOf(note)
    asynchronous: !String(source).startsWith("image://")

    Glyph {
        anchors.centerIn: parent
        visible: icon.source.toString() === ""
        text: "\u{F009A}"
        size: icon.implicitSize * 0.85
        color: icon.look.soft
    }
}
