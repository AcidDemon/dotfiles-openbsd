import QtQuick
import qs.bar
import qs.theme

// label and value pairs in one or two columns; a third truthy field sets the value as code
Grid {
    id: root

    required property var sc
    property var facts: []
    required property real boxWidth
    readonly property real labelWidth: sc.g.compact ? 100 : 110
    readonly property real cellWidth: (boxWidth - (columns - 1) * columnSpacing) / columns

    columns: 1
    columnSpacing: 32
    rowSpacing: sc.g.compact ? 12 : 16

    Repeater {
        model: root.facts

        delegate: Row {
            id: fact

            required property var modelData

            width: root.cellWidth
            spacing: 20

            Txt {
                width: root.labelWidth
                text: fact.modelData[0]
                textFormat: Text.PlainText
                font.pixelSize: root.sc.g.compact ? 14 : 15
                font.weight: Font.Normal
                color: root.sc.dim
            }

            Rectangle {
                readonly property real room: root.cellWidth - root.labelWidth - fact.spacing

                width: Math.min(value.implicitWidth, room)
                height: value.height
                radius: 6
                color: fact.modelData[2] ? root.sc.card : "transparent"

                Txt {
                    id: value

                    width: parent.room
                    leftPadding: fact.modelData[2] ? 8 : 0
                    rightPadding: leftPadding
                    text: fact.modelData[1]
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    font.pixelSize: root.sc.g.compact ? 14 : 15
                    font.weight: Font.Normal
                }
            }
        }
    }
}
