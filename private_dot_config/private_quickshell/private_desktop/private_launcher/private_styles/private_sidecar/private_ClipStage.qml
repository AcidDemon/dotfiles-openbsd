import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Match.js" as Match

// a clipboard entry: the image, or the full text, decoded on demand
Item {
    id: root

    required property var sc
    required property var item
    readonly property var g: sc.g
    readonly property var sources: sc.host.sources
    readonly property string kind: Match.clipKind(item)
    readonly property var image: kind === "images" ? sc.imageInfo(item) : null
    readonly property string source: sources.clipImages[item.key] ?? ""
    readonly property string full: sources.clipTexts[item.key] ?? item.title
    readonly property real boxHeight: Math.min(Math.round(width * 9 / 16), height - (g.compact ? 200 : 260))
    readonly property int position: sources.clipboardItems.findIndex(entry => entry.key === item.key)
    readonly property var facts: {
        const history = ["History", `${position + 1} of ${sources.clipboardItems.length} entries`];
        if (image) return [["Size", image.size], ["Format", image.format], ["Dimensions", `${image.width} × ${image.height}`], history];
        const lines = full.replace(/\n+$/, "").split("\n").length;
        return [["Characters", `${full.length}${full.length >= 16384 ? "+" : ""}`], ["Lines", `${lines}`], ["Kind", kind === "links" ? "link" : "text"], history];
    }

    onItemChanged: sources.decode(item)
    Component.onCompleted: sources.decode(item)

    Column {
        width: parent.width
        spacing: root.g.compact ? 28 : 40

        ClippingRectangle {
            width: root.width
            // an image box takes the image's proportions, up to 16:9 of the stage
            height: root.image ? Math.min(root.boxHeight, Math.round(width * (Number(root.image.height) || 9) / (Number(root.image.width) || 16))) : body.height
            radius: 16
            color: root.sc.card

            Image {
                anchors.fill: parent
                visible: root.image !== null
                source: root.image ? root.source : ""
                sourceSize.width: width
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }

            Txt {
                anchors.centerIn: parent
                visible: root.image !== null && root.source === ""
                text: root.item.key in root.sources.clipImages ? "Could not decode the image" : "Decoding"
                textFormat: Text.PlainText
                color: root.sc.dim
            }

            Text {
                id: body

                width: parent.width
                visible: root.image === null
                padding: root.g.compact ? 22 : 28
                // ponytail: line height estimated from the font size, JetBrains Mono at 1.25 spacing
                maximumLineCount: Math.max(1, Math.floor((root.boxHeight - 2 * padding) / (font.pixelSize * 1.66)))
                text: root.full
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideRight
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: root.g.compact ? 15 : 17
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
                lineHeight: 1.25
            }
        }

        Row {
            spacing: root.g.compact ? 24 : 36

            Title {
                id: title

                text: root.image ? "Image" : root.kind === "links" ? "Link" : "Text"
                font.pixelSize: root.g.compact ? 64 : 84
            }

            Txt {
                anchors.baseline: title.baseline
                width: root.width - title.width - parent.spacing
                text: root.image ? `${root.image.width} × ${root.image.height} ${root.image.format} image` : root.kind === "links" ? root.full.trim().replace(/^\w+:\/\//, "").split("/")[0] : root.full.split("\n")[0]
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.g.compact ? 16 : 18
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        Stats {
            sc: root.sc
            facts: root.facts
        }
    }
}
