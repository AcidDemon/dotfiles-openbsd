import QtQuick
import qs.bar
import qs.theme

// `primary` is what Enter does: the accent, or inverted on a selected piece as in the launcher
Rectangle {
    id: root

    property string label
    property string glyph: ""
    property bool primary: false
    property bool onAccent: false
    property real textSize: 13
    readonly property color ink: primary ? (onAccent ? Theme.accClock : Theme.onAccent) : onAccent ? Theme.onAccent : Base16.base05
    readonly property string shownGlyph: primary ? "\u{F0311}" : glyph
    readonly property real chrome: shownGlyph ? 28 + symbol.implicitWidth + row.spacing : 30

    signal clicked

    // button texts come from the sender; a narrower pill elides them
    implicitWidth: Math.min(250, Math.ceil(words.implicitWidth + chrome))
    implicitHeight: 36
    radius: 18
    color: !onAccent ? "transparent" : primary ? Theme.onAccent : Qt.alpha(Theme.onAccent, mouse.containsMouse ? 0.28 : 0.16)

    Solid {
        visible: !root.onAccent
        tone: root.primary ? Theme.accClock : dye(mouse.containsMouse ? 0.16 : 0.1)
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 8

        Sym {
            id: symbol

            anchors.verticalCenter: parent.verticalCenter
            visible: root.shownGlyph !== ""
            text: root.shownGlyph
            font.pixelSize: 17
            color: root.ink
        }

        Mono {
            id: words

            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Math.ceil(implicitWidth), root.width - root.chrome)
            text: root.label
            elide: Text.ElideRight
            font.pixelSize: root.textSize
            font.weight: Font.DemiBold
            color: root.ink
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
