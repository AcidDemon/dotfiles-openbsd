import QtQuick
import qs.bar
import qs.theme

// a line of label-over-value facts
Row {
    id: root

    required property var sc
    property var facts: []

    spacing: sc.g.compact ? 40 : 56

    Repeater {
        model: root.facts

        delegate: Column {
            id: stat

            required property var modelData

            spacing: 8

            Txt {
                text: stat.modelData[0]
                textFormat: Text.PlainText
                font.pixelSize: root.sc.g.compact ? 14 : 15
                font.weight: Font.Normal
                color: root.sc.dim
            }

            Txt {
                text: stat.modelData[1]
                textFormat: Text.PlainText
                font.pixelSize: root.sc.g.compact ? 15 : 17
            }
        }
    }
}
