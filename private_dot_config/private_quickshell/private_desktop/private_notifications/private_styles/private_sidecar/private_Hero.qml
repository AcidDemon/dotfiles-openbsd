import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"

// picture, big title and a line or two under it; the title shrinks until it fits, then wraps and shrinks on
Item {
    id: root

    required property var sc
    property string title
    property string icon
    // the sender's own picture, with the app icon as its badge
    property string image
    property string glyph
    property string note
    default property alias below: lines.data
    readonly property real iconSize: sc.g.heroI
    readonly property real gap: sc.g.compact ? 20 : 32
    // the smallest on one or two lines, and on more
    readonly property real minSize: sc.g.compact ? 34 : 56
    readonly property real longSize: sc.g.compact ? 24 : 34

    implicitHeight: Math.max(iconSize, texts.implicitHeight)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.icon === "" && root.image === ""
        width: root.iconSize
        height: root.iconSize
        radius: root.iconSize * 0.22
        color: root.sc.card

        Glyph {
            anchors.centerIn: parent
            text: root.glyph
            size: Math.round(root.iconSize / 2)
            color: root.sc.accent
        }
    }

    IconImage {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.image === ""
        implicitSize: root.iconSize
        source: root.icon
    }

    ClippingRectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.image !== ""
        width: root.iconSize
        height: root.iconSize
        radius: root.iconSize * 0.22
        color: root.sc.card

        Image {
            anchors.fill: parent
            source: root.image
            fillMode: Image.PreserveAspectCrop
            asynchronous: !String(source).startsWith("image://")
        }
    }

    IconImage {
        x: root.iconSize - width + 8
        anchors.bottom: texts.bottom
        visible: root.image !== ""
        implicitSize: root.sc.g.compact ? 28 : 40
        source: root.icon
    }

    Column {
        id: texts

        x: root.iconSize + root.gap
        anchors.verticalCenter: parent.verticalCenter
        width: root.width - x

        // HorizontalFit misjudges the variable axes, so a hidden copy measures at 100 px
        Title {
            id: probe

            visible: false
            text: root.title
            elide: Text.ElideNone
            font.pixelSize: 100
        }

        Title {
            // what fits on one line; two lines hold less than twice that
            readonly property int fit: Math.floor(98 * width / Math.max(1, probe.implicitWidth))

            width: parent.width
            text: root.title
            font.pixelSize: fit >= root.minSize ? Math.min(root.sc.g.titleS, fit) : Math.max(root.longSize, Math.min(root.minSize, Math.floor(1.8 * fit)))
            wrapMode: Text.Wrap
        }

        Column {
            id: lines

            width: parent.width
            topPadding: root.sc.g.compact ? 10 : 14
            spacing: root.sc.g.compact ? 5 : 8

            Txt {
                width: parent.width
                visible: text !== ""
                text: root.note
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: root.sc.g.compact ? 15 : 19
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }
    }
}
