import QtQuick
import qs.bar

// a due date or the word Critical
Plate {
    id: root

    property string glyph: ""
    property string label: ""
    property color tint: "transparent"
    readonly property bool plain: kind !== "lit"
    readonly property color ink: !plain ? Kit.litInk : tint.a > 0 ? Kit.tagInk : Kit.text2

    implicitWidth: row.implicitWidth + 14
    implicitHeight: 20
    radius: 6

    Rectangle {
        anchors.fill: parent
        visible: root.plain
        radius: parent.radius
        color: root.tint.a > 0 ? root.tint : Kit.mix(Kit.off, 0.55, Kit.well)
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 5

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            text: root.glyph
            size: 13
            color: root.ink
        }

        Mono {
            text: root.label
            font.pixelSize: 12
            font.weight: root.plain && root.tint.a === 0 ? Font.Normal : Font.Bold
            color: root.ink
        }
    }
}
