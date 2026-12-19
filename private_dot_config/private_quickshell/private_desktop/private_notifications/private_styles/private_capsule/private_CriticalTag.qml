import QtQuick

// a glyph and the word, because the work themes have no other red
Row {
    id: root

    property real size: 13
    property color color

    spacing: 6

    Sym {
        height: parent.height
        text: "\u{F0026}"
        font.pixelSize: root.size + 2
        color: root.color
    }

    Mono {
        height: parent.height
        text: "Critical"
        font.pixelSize: root.size
        font.weight: Font.Bold
        color: root.color
    }
}
