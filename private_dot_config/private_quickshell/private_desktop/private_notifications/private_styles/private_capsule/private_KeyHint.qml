import QtQuick
import qs.theme

// a key in bold and what it does
Row {
    id: root

    property string key
    property string label
    property real size: 13

    spacing: 8

    Mono {
        text: root.key
        font.pixelSize: root.size
        font.weight: Font.Bold
    }

    Mono {
        text: root.label
        font.pixelSize: root.size
        color: Base16.subtext0
    }
}
