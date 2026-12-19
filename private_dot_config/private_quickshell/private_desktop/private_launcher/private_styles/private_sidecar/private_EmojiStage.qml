import QtQuick
import QtQuick.Shapes
import qs.bar
import qs.theme

// an emoji on a specimen plate, with its code points
Item {
    id: root

    required property var sc
    required property var item
    readonly property var g: sc.g
    // Noto Color Emoji is a bitmap font; its strike stays sharp up to about this size
    readonly property real glyphSize: 110
    readonly property var points: sc.codePoints(item.glyph)
    readonly property var counts: ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

    function pointName(point) {
        if (point === 0xFE0F) return "Variation selector 16, emoji style";
        if (point === 0xFE0E) return "Variation selector 15, text style";
        if (point === 0x200D) return "Zero-width joiner";
        if (point === 0x20E3) return "Combining enclosing keycap";
        if (point >= 0x1F3FB && point <= 0x1F3FF) return `Skin tone ${point - 0x1F3FA} of 5`;
        if (point >= 0x1F1E6 && point <= 0x1F1FF) return `Regional indicator ${String.fromCharCode(65 + point - 0x1F1E6)}`;
        if (point >= 0xE0020 && point <= 0xE007F) return "Tag";
        if (points.length === 1) return item.title;
        const glyph = String.fromCodePoint(point);
        return sc.host.sources.emojiItems.find(e => e.glyph === glyph || e.glyph === glyph + "️")?.title ?? "";
    }

    function hex(point) {
        return `U+${point.toString(16).toUpperCase().padStart(4, "0")}`;
    }

    // code points that draw nothing on their own
    function invisible(point) {
        return point === 0xFE0F || point === 0xFE0E || point === 0x200D || point === 0x20E3 || (point >= 0xE0020 && point <= 0xE007F);
    }

    // a square for the glyph and the specimen row under it; the glyph is capped, so the plate is too
    Rectangle {
        id: plate

        width: root.g.compact ? 300 : 520
        height: Math.min(root.height, width + (root.g.compact ? 120 : 150))
        radius: 20
        color: root.sc.card

        Item {
            width: parent.width
            height: parent.width

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Base16.base02
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 1
                height: parent.height
                color: Base16.base02
            }

            Shape {
                anchors.centerIn: parent
                width: root.glyphSize * 1.6
                height: width

                ShapePath {
                    strokeColor: Base16.base03
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [4, 4]
                    fillColor: "transparent"

                    PathPolyline {
                        path: [Qt.point(0, 0), Qt.point(root.glyphSize * 1.6, 0), Qt.point(root.glyphSize * 1.6, root.glyphSize * 1.6), Qt.point(0, root.glyphSize * 1.6), Qt.point(0, 0)]
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: root.item.glyph
                font.family: "Noto Color Emoji"
                font.pixelSize: root.glyphSize
            }
        }

        Txt {
            x: 18
            y: 14
            text: `Noto Color Emoji, ${root.glyphSize} px`
            textFormat: Text.PlainText
            font.pixelSize: 12
            font.weight: Font.Normal
            color: Base16.overlay0
        }

        // smaller sizes along the foot, as on a type specimen
        Row {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 36
            }
            spacing: root.g.compact ? 22 : 40

            Repeater {
                model: [64, 40, 24, 16]

                delegate: Column {
                    id: size

                    required property int modelData

                    anchors.bottom: parent.bottom
                    spacing: 10

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.item.glyph
                        font.family: "Noto Color Emoji"
                        font.pixelSize: size.modelData
                    }

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: size.modelData
                        textFormat: Text.PlainText
                        font.pixelSize: 12
                        font.weight: Font.Normal
                        color: Base16.overlay0
                    }
                }
            }
        }
    }

    Column {
        x: plate.width + (root.g.compact ? 40 : 64)
        width: root.width - x

        Title {
            width: parent.width
            topPadding: 12
            text: root.item.title.charAt(0).toUpperCase() + root.item.title.slice(1)
            font.pixelSize: root.g.compact ? 64 : 96
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: root.g.compact ? 40 : 56
        }

        Txt {
            topPadding: 18
            text: root.points.length === 1 ? "A single code point" : `A sequence of ${root.counts[root.points.length] ?? root.points.length} code points`
            textFormat: Text.PlainText
            font.pixelSize: root.g.compact ? 17 : 20
            font.weight: Font.Normal
            color: root.sc.dim
        }

        Column {
            topPadding: root.g.compact ? 28 : 44
            bottomPadding: root.g.compact ? 32 : 48
            width: parent.width
            spacing: 6

            Repeater {
                model: root.points.slice(0, 8)

                delegate: Rectangle {
                    id: point

                    required property int modelData

                    width: parent.width
                    height: root.g.compact ? 50 : 58
                    radius: 12
                    color: root.sc.card

                    Item {
                        id: cell

                        width: 52
                        height: parent.height

                        Text {
                            anchors.centerIn: parent
                            visible: !root.invisible(point.modelData)
                            text: String.fromCodePoint(point.modelData)
                            font.family: "Noto Color Emoji"
                            font.pixelSize: 28
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: root.invisible(point.modelData)
                            width: 2
                            height: parent.height
                            color: Base16.base03
                        }
                    }

                    Txt {
                        id: code

                        x: cell.width + 10
                        width: 130
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.hex(point.modelData)
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.compact ? 17 : 19
                        font.weight: Font.DemiBold
                    }

                    Txt {
                        anchors {
                            left: code.right
                            right: parent.right
                            rightMargin: 18
                            verticalCenter: parent.verticalCenter
                        }
                        text: root.pointName(point.modelData)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 15
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }
            }
        }

        Facts {
            sc: root.sc
            boxWidth: parent.width
            facts: [
                ["Keywords", root.item.detail],
                ["Copied", root.item.usage === 1 ? "once" : root.item.usage > 1 ? `${root.item.usage} times` : "never"]
            ].filter(fact => fact[1])
        }
    }
}
