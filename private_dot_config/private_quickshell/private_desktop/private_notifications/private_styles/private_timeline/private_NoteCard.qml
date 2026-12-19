import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// One sender's card. Its messages stack newest first, each with its time beside the card on the ruler.
Rectangle {
    id: root

    required property var g
    // newest first
    required property var items
    // one label per message
    property var times: []
    property string level: "normal"
    property bool selected: false
    property bool numbered: false
    // a popup stands alone, so it carries its time itself
    property bool popup: false
    property int lines: 6
    property color fill: Base16.base00
    property bool expanded: items.length <= 3
    readonly property int shownCount: expanded ? items.length : items.length > 3 ? 3 : 1
    readonly property var newest: items[0] ?? null
    readonly property bool critical: level === "critical"
    readonly property var buttons: Notifs.buttonsOf(newest)
    readonly property bool hovered: hover.hovered
    readonly property real lineHeight: Math.round(g.body * 1.45)
    readonly property real textX: 12 + g.icon + 12
    // where the ruler puts the node: the heading, or the first and last message of a stack
    readonly property real headY: content.y + heading.height / 2
    readonly property real firstY: content.y + messages.y + lineHeight / 2
    readonly property real lastY: firstY + (stack.count > 0 ? stack.itemAt(stack.count - 1)?.y ?? 0 : 0)

    signal activated(var action)
    signal dismissed

    implicitHeight: Math.max(g.icon + 24, content.y + content.implicitHeight + 11)
    topLeftRadius: 12
    bottomLeftRadius: 12
    topRightRadius: 5
    bottomRightRadius: 5
    color: hovered ? Qt.tint(fill, Qt.alpha(Theme.fg, 0.04)) : fill
    border.width: 1
    border.color: critical ? Qt.tint(Base16.base02, Qt.alpha(Theme.stCritical, 0.5)) : Theme.light ? Base16.base02 : Qt.alpha(Base16.base03, 0.7)

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.activated(null)
    }

    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            bottom: parent.bottom
        }
        visible: root.critical
        width: 5
        topRightRadius: 5
        bottomRightRadius: 5
        color: Theme.stCritical
    }

    Rectangle {
        anchors {
            fill: parent
            margins: -1
        }
        visible: root.selected
        topLeftRadius: 13
        bottomLeftRadius: 13
        topRightRadius: 6
        bottomRightRadius: 6
        color: "transparent"
        border.width: 2
        border.color: Theme.accClock
    }

    Portrait {
        x: 12
        y: 12
        notification: root.newest
        size: root.g.icon
    }

    Column {
        id: content

        x: root.textX
        y: 10
        width: root.width - x - 12

        RowLayout {
            id: heading

            width: parent.width
            height: 26
            spacing: 8

            Head {
                Layout.fillWidth: true
                Layout.maximumWidth: Math.ceil(implicitWidth)
                text: root.newest?.summary || root.newest?.appName || ""
                font.pixelSize: root.g.title
            }

            Txt {
                // only what the summary leaves
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                opacity: width > 40 ? 1 : 0
                text: root.newest?.summary && root.newest.appName !== root.newest.summary ? root.newest.appName : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.g.label
                font.weight: Font.Normal
                color: Theme.fgDim
            }

            Row {
                visible: root.critical
                spacing: 5

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F0403}"
                    size: 16
                    color: Theme.stCritical
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Critical"
                    font.pixelSize: root.g.label
                    font.weight: Font.Bold
                    color: Theme.stCritical
                }
            }

            Txt {
                visible: root.popup
                text: root.times[0] ?? ""
                font.pixelSize: root.g.label
                font.weight: Font.Normal
                color: Theme.fgDim
            }

            Btn {
                implicitHeight: 24
                visible: root.items.length > 1
                size: 13
                primary: true
                text: `${root.items.length} ${root.expanded ? "\u{F0143}" : "\u{F0140}"}`
                onClicked: root.expanded = !root.expanded
            }

            Btn {
                implicitHeight: 24
                opacity: root.selected || root.hovered ? 1 : 0.5
                size: 12
                primary: true
                glyph: "\u{F0156}"
                onClicked: root.dismissed()
            }
        }

        Column {
            id: messages

            width: parent.width
            spacing: 2

            Repeater {
                id: stack

                model: root.items.slice(0, root.shownCount)

                delegate: Item {
                    id: message

                    required property var modelData
                    required property int index
                    // a stack needs a line for every time
                    readonly property string words: modelData?.body || (root.items.length > 1 ? modelData?.summary ?? "" : "")

                    width: messages.width
                    height: words === "" ? 0 : Math.max(root.lineHeight, text.implicitHeight)

                    Txt {
                        id: text

                        width: parent.width
                        visible: message.words !== ""
                        text: Notify.sanitizeBody(message.words)
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: message.index === 0 ? root.lines : 2
                        elide: Text.ElideRight
                        lineHeightMode: Text.FixedHeight
                        lineHeight: root.lineHeight
                        font.pixelSize: root.g.body
                        font.weight: Font.Normal
                        color: message.index === 0 ? Base16.subtext1 : Base16.subtext0
                    }

                    Txt {
                        x: root.g.content + root.g.time - 2 - width - root.textX
                        visible: root.items.length > 1 && !root.popup
                        width: root.g.time - 8
                        height: root.lineHeight
                        horizontalAlignment: Text.AlignRight
                        text: root.times[message.index] ?? ""
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 11
                        font.pixelSize: root.g.label
                        font.weight: root.critical ? Font.Bold : Font.Normal
                        color: root.critical ? Theme.stCritical : message.index === 0 ? Theme.fg : Base16.subtext0
                    }
                }
            }
        }

        Item {
            width: 1
            height: 8
            visible: root.buttons.length > 0
        }

        Flow {
            width: parent.width
            visible: root.buttons.length > 0
            spacing: 6

            Repeater {
                model: root.buttons

                delegate: Btn {
                    required property var modelData
                    required property int index

                    size: root.g.label
                    primary: index === 0
                    hint: root.numbered ? String(index + 1) : ""
                    text: modelData.text
                    onClicked: root.activated(modelData)
                }
            }
        }
    }
}
