import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Match.js" as Match

// one result: app, window or clipboard entry
Item {
    id: row

    required property var modelData
    required property int index
    required property var sc
    property bool selected: false
    // rows from another mode under the results; they run on click but never take the selection
    property bool related: false
    readonly property var item: modelData
    readonly property color ink: selected ? Theme.onAccent : Theme.fg
    readonly property color soft: selected ? Qt.tint(Theme.onAccent, Qt.alpha(sc.accent, 0.22)) : sc.dim
    readonly property string clipKind: item.kind === "clip" ? Match.clipKind(item) : ""
    readonly property var image: clipKind === "images" ? sc.imageInfo(item) : null
    readonly property bool swatch: item.kind === "clip" && /^#[0-9a-fA-F]{6}$/.test(item.title.trim())
    readonly property var workspace: item.kind === "window" ? sc.windowInfo(item.toplevel).workspace : null
    property real drift: 8

    height: sc.g.rowH
    opacity: 0

    Component.onCompleted: if (image) sc.host.sources.decode(item)

    // rows fade in place, staggered, instead of a view transition that can strand them at 0
    SequentialAnimation {
        running: true

        PauseAnimation { duration: Math.max(0, Math.min(row.index, 12)) * 12 }

        ParallelAnimation {
            NumberAnimation { target: row; property: "opacity"; to: 1; duration: 180 }
            NumberAnimation { target: row; property: "drift"; to: 0; duration: 240; easing.type: Easing.OutCubic }
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 30
            rightMargin: 28
        }
        spacing: 18
        transform: Translate { y: row.drift }

        Item {
            Layout.preferredWidth: row.item.kind === "clip" ? 66 : 36
            Layout.preferredHeight: 40

            IconImage {
                anchors.centerIn: parent
                implicitSize: 36
                visible: row.item.kind !== "clip"
                source: visible ? Quickshell.iconPath(row.item.icon, true) : ""
            }

            ClippingRectangle {
                anchors.fill: parent
                visible: row.image !== null
                radius: 7
                color: row.sc.card
                border.width: row.selected ? 2 : 1
                border.color: row.selected ? Theme.onAccent : Base16.base03
                contentUnderBorder: true

                Image {
                    anchors.fill: parent
                    source: parent.visible ? (row.sc.host.sources.clipImages[row.item.key] ?? "") : ""
                    sourceSize.width: 132
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            Rectangle {
                anchors.centerIn: parent
                visible: row.swatch
                width: 24
                height: 24
                radius: 6
                color: row.swatch ? row.item.title.trim() : "transparent"
                border.width: 1
                border.color: row.selected ? Theme.onAccent : Base16.base03
            }

            Glyph {
                anchors.centerIn: parent
                visible: row.item.kind === "clip" && !row.image && !row.swatch
                text: row.clipKind === "links" ? "\u{F0337}" : "\u{F09A8}"
                size: 22
                color: row.selected ? Theme.onAccent : row.sc.dim
            }
        }

        Txt {
            Layout.fillWidth: row.item.kind === "clip"
            Layout.maximumWidth: row.item.kind === "clip" ? -1 : row.width * 0.62
            text: row.image ? `${row.image.format} image  ${row.image.width} × ${row.image.height}` : row.sc.mark(row.item.title, row.selected)
            textFormat: row.image ? Text.PlainText : Text.StyledText
            elide: Text.ElideRight
            font.pixelSize: row.item.kind === "clip" ? 15.5 : 17
            font.weight: row.selected ? Font.DemiBold : Font.Normal
            color: row.ink
        }

        Txt {
            Layout.fillWidth: true
            visible: row.item.kind !== "clip"
            horizontalAlignment: Text.AlignRight
            text: row.sc.mark(row.item.kind === "window" ? row.sc.appName(row.item.detail) : row.item.detail, row.selected)
            textFormat: Text.StyledText
            elide: Text.ElideRight
            font.pixelSize: 15
            font.weight: Font.Normal
            color: row.soft
        }

        Txt {
            visible: row.image !== null
            text: row.image?.size ?? ""
            textFormat: Text.PlainText
            font.pixelSize: 13
            color: row.soft
        }

        Rectangle {
            Layout.preferredWidth: Math.max(24, wsLabel.implicitWidth + 10)
            Layout.preferredHeight: 24
            visible: row.workspace !== null
            radius: 6
            color: row.selected ? Theme.onAccent : Base16.base02

            Txt {
                id: wsLabel

                anchors.centerIn: parent
                text: row.workspace?.name ?? row.workspace?.idx ?? ""
                textFormat: Text.PlainText
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: row.selected ? row.sc.accent : Theme.fg
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: if (!row.related) row.sc.host.select(row.index)
        onClicked: row.sc.host.run(row.item)
    }
}
