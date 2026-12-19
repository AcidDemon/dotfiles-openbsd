import QtQuick
import QtQuick.Layouts
import qs.bar
import "../../Notify.js" as Notify

// One sender's messages: headline, a line per message, buttons. The plate around it is the owner's.
Item {
    id: root

    required property var entry
    property bool selected: false
    // a popup: no ages and roomier
    property bool toast: false
    // what Enter would run, for the hints of the selected card
    property var enterAction: null
    // digits go into the filter while it has text
    property bool filtering: false
    readonly property real iconSize: toast ? 40 : 38
    readonly property real textX: iconSize + (toast ? 14 : 13)
    // the cross has its own column, lines and buttons end before it
    readonly property real closeColumn: 31
    readonly property bool critical: entry.level === "critical"
    readonly property bool merged: entry.items.length > 1
    readonly property var buttons: Notifs.buttonsOf(entry.newest)
    readonly property string summary: entry.newest?.summary ?? ""
    // a single short button sits beside a single message
    readonly property bool inline: buttons.length === 1 && !merged && buttons[0].text.length <= 18
    readonly property int shownLines: selected ? 12 : 3
    readonly property bool strong: selected || critical

    signal closed
    signal ran(var action)

    function hintOf(action, index) {
        return !selected ? "" : action === enterAction ? "Enter" : `${filtering ? "Alt " : ""}${index + 1}`;
    }

    implicitHeight: texts.height

    AppIcon {
        y: 1
        notification: root.entry.newest
        size: root.iconSize
    }

    Column {
        id: texts

        x: root.textX
        width: root.width - x
        spacing: 2

        RowLayout {
            id: head

            // what is left for the app's name once the headline has its full width
            readonly property real spare: width - Math.ceil(headline.implicitWidth) - 22 - 3 * spacing
                - [tag, age, del].reduce((sum, item) => sum + (item.visible ? item.implicitWidth + spacing : 0), 0)

            width: parent.width
            height: 20
            spacing: 9

            Mono {
                id: headline

                Layout.fillWidth: true
                Layout.maximumWidth: Math.ceil(implicitWidth)
                text: root.summary || root.entry.name
                font.pixelSize: 15
                font.weight: Font.Bold
                color: Kit.text
            }

            Chip {
                id: tag

                visible: root.critical
                glyph: "\u{F0026}"
                label: "Critical"
                tint: Kit.tag
            }

            Mono {
                Layout.preferredWidth: Math.min(implicitWidth, 150, head.spare)
                // without a body the name is the second line
                visible: head.spare > 40 && root.summary !== "" && (root.merged || (root.entry.newest?.body ?? "") !== "")
                text: root.entry.name
                color: root.strong ? Kit.text2 : Kit.text3
            }

            Item {
                Layout.fillWidth: true
            }

            Mono {
                id: age

                visible: !root.toast && !root.merged
                text: Notifs.ageOf(root.entry.newest)
                font.pixelSize: 12
                color: root.strong ? Kit.text2 : Kit.text3
            }

            Kbd {
                id: del

                visible: root.selected
                text: "Del"
                ink: Kit.text2
            }

            CloseKey {
                ink: root.strong ? Kit.text2 : Kit.text3
                onClicked: root.closed()
            }
        }

        Mono {
            visible: root.entry.items.length > root.shownLines
            height: 20
            text: `${root.entry.items.length - root.shownLines} earlier`
            font.pixelSize: 12
            color: root.strong ? Kit.text2 : Kit.text3
        }

        Repeater {
            // oldest first, as in a conversation
            model: root.entry.items.slice(0, root.shownLines).reverse()

            delegate: Item {
                id: line

                required property var modelData
                readonly property string body: modelData?.body ?? ""

                width: texts.width
                height: Math.max(root.inline ? 28 : 20, message.height)

                Mono {
                    id: message

                    anchors.verticalCenter: root.inline && lineCount === 1 ? parent.verticalCenter : undefined
                    width: parent.width - (root.inline ? single.width + 12 : 0) - (!root.toast && root.merged ? lineAge.width + 12 : 0)
                        - (root.inline || !root.toast ? root.closeColumn : 0)
                    text: line.body === "" ? Notify.escapeText(root.entry.name) : Notify.sanitizeBody(line.body)
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: root.selected ? 10 : 3
                    lineHeightMode: Text.FixedHeight
                    lineHeight: 20
                    font.pixelSize: 14
                    color: root.selected ? Kit.text : Kit.text2
                }

                Mono {
                    id: lineAge

                    anchors {
                        right: parent.right
                        rightMargin: root.closeColumn
                    }
                    visible: !root.toast && root.merged
                    height: 20
                    text: Notifs.ageOf(line.modelData)
                    font.pixelSize: 12
                    color: root.strong ? Kit.text2 : Kit.text3
                }

                Key {
                    id: single

                    anchors {
                        right: parent.right
                        rightMargin: root.closeColumn
                    }
                    visible: root.inline
                    implicitHeight: 28
                    label: root.buttons[0]?.text ?? ""
                    hint: root.hintOf(root.buttons[0], 0)
                    onClicked: root.ran(root.buttons[0])
                }
            }
        }

        // the buttons keep more distance than the lines
        Item {
            visible: buttonRow.visible
            width: 1
            height: root.toast ? 6 : 5
        }

        Flow {
            id: buttonRow

            width: parent.width
            visible: root.buttons.length > 0 && !root.inline
            spacing: 7

            Repeater {
                model: root.inline ? [] : root.buttons

                delegate: Key {
                    required property var modelData
                    required property int index

                    width: Math.min(implicitWidth, buttonRow.width)
                    label: modelData?.text ?? ""
                    hint: root.hintOf(modelData, index)
                    onClicked: root.ran(modelData)
                }
            }
        }
    }
}
