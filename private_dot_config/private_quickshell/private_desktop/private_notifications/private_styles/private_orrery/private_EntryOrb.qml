import QtQuick
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// one sender on the ring
Orb {
    id: root

    required property var modelData
    readonly property var entry: panel.host.entries.find(e => e.key === modelData.key) ?? modelData
    readonly property var note: entry.newest
    readonly property bool critical: entry.level === "critical"
    readonly property bool low: entry.level === "low"
    // the earlier messages are unfolded
    property bool all: false
    readonly property real cardHeight: Math.max(184, card.height + 48)

    function flat(text) {
        return (text ?? "").replace(/\s+/g, " ");
    }

    // the slot takes the focused card's height; a Binding here kept a stale one when an arrival moved the focus
    function report() {
        if (focused) panel.noteH = cardHeight;
    }

    onFocusedChanged: {
        if (!focused) all = false;
        report();
    }
    onCardHeightChanged: report()
    Component.onCompleted: report()

    // more than one message: a second disc behind the first
    Rectangle {
        x: -width / 2 - 6
        y: -height / 2 - 6
        visible: root.entry.items.length > 1
        width: root.disc
        height: width
        radius: width / 2
        color: Base16.base03
        border.color: Look.line
    }

    Disc {
        x: -size / 2
        y: -size / 2
        size: root.low ? Math.max(34, root.disc - 12 * root.rowFade) : root.disc
        notification: root.note
        critical: root.critical
        // the reticle's ring would run through it, and the card says it too
        badge: root.near < 0.5
        color: root.near > 0.5 ? Base16.base00 : row.hot ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : Base16.base02
        border.color: critical ? Theme.stCritical : row.hot ? Look.accent : Look.line
    }

    Plate {
        id: row

        x: -root.disc / 2 - 10 - width
        y: -height / 2
        width: root.panel.g.row
        height: root.rowHeight
        visible: opacity > 0
        opacity: root.rowFade
        hot: hover.hovered

        HoverHandler {
            id: hover
        }

        MouseArea {
            // up to and including the disc
            width: parent.width + 10 + root.disc
            height: parent.height
            cursorShape: Qt.PointingHandCursor
            onClicked: root.panel.host.select(root.entry)
        }

        Text {
            x: 20
            anchors.verticalCenter: summary.verticalCenter
            visible: root.critical
            text: "\u{F0026}"
            color: Theme.stCritical
            font.family: Theme.iconFamily
            font.pixelSize: 16
        }

        Name {
            id: word

            x: 42
            anchors.verticalCenter: summary.verticalCenter
            visible: root.critical
            text: "Critical"
            color: Theme.stCritical
            font.pixelSize: 15
            wide: true
        }

        Name {
            id: summary

            x: root.critical ? word.x + word.width + 10 : 20
            y: root.low ? (parent.height - height) / 2 : 8
            width: Math.min(implicitWidth, when.x - x - 14 - (count.visible ? count.width + 10 : 0) - (root.low ? 120 : 0))
            text: root.flat(root.note?.summary)
            color: root.low ? Look.dim : Base16.base05
            font.pixelSize: root.low ? 16 : 18
            font.weight: root.low ? 500 : 600
        }

        Rectangle {
            id: count

            x: summary.x + summary.width + 10
            anchors.verticalCenter: summary.verticalCenter
            visible: root.entry.items.length > 1
            width: Math.max(20, countText.implicitWidth + 12)
            height: 20
            radius: 10
            color: Base16.base02
            border.color: Look.line

            Mono {
                id: countText

                anchors.centerIn: parent
                text: root.entry.items.length
                color: Base16.base05
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }

        Mono {
            x: root.low ? summary.x + summary.width + 14 : 20
            y: root.low ? (parent.height - height) / 2 : 33
            width: (root.low ? when.x - 14 : parent.width - 40) - x
            textFormat: Text.StyledText
            text: Notify.sanitizeBody(root.flat(root.note?.body)).replace(/<br>/g, " ")
            color: root.low ? Look.dim : Look.soft
        }

        Mono {
            id: when

            anchors.verticalCenter: summary.verticalCenter
            x: parent.width - 40 - width
            visible: !hover.hovered
            text: Notifs.ageOf(root.note)
            font.pixelSize: 13
        }

        Round {
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - 18 - width
            visible: hover.hovered
            size: 26
            glyph: "\u{F0156}"
            onClicked: root.panel.host.dismiss(root.entry)
        }
    }

    Loader {
        id: card

        x: -80 - root.panel.g.inner
        y: -height / 2
        active: root.focused || root.near > 0
        visible: opacity > 0
        opacity: root.near
        sourceComponent: Column {
            id: content

            readonly property var buttons: Notifs.buttonsOf(root.note)
            readonly property var enter: root.panel.host.enterAction(root.entry)
            readonly property bool one: root.entry.items.length === 1

            width: root.panel.g.inner

            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.critical
                        text: "\u{F0026}"
                        color: Theme.stCritical
                        font.family: Theme.iconFamily
                        font.pixelSize: 17
                    }

                    Name {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.critical
                        text: "Critical"
                        color: Theme.stCritical
                        font.pixelSize: 15
                        wide: true
                    }

                    Name {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 260)
                        text: root.flat(root.entry.name)
                        color: Look.dim
                        font.pixelSize: 15
                        wide: true
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !content.one
                        width: Math.max(22, total.implicitWidth + 14)
                        height: 20
                        radius: 10
                        color: Base16.base02
                        border.color: Look.line

                        Mono {
                            id: total

                            anchors.centerIn: parent
                            text: root.entry.items.length
                            color: Base16.base05
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }
                }

                Mono {
                    anchors {
                        right: close.left
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    text: Notifs.ageOf(root.note)
                }

                Round {
                    id: close

                    anchors.right: parent.right
                    glyph: "\u{F0156}"
                    onClicked: root.panel.host.dismiss(root.entry)
                }
            }

            Name {
                topPadding: 6
                width: parent.width
                text: root.flat(root.note?.summary)
                color: Look.strong
                // a long one takes two smaller lines instead of losing its end
                font.pixelSize: text.length * 18 > width ? 25 : 34
                font.weight: 620
                wrapMode: Text.Wrap
                maximumLineCount: font.pixelSize === 25 ? 2 : 1
            }

            Text {
                topPadding: 6
                width: parent.width
                visible: content.one && text !== ""
                text: Notify.sanitizeBody(root.note?.body)
                color: Base16.base05
                font.family: Theme.fontFamily
                font.pixelSize: 17
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 10
                elide: Text.ElideRight
                lineHeight: 1.1
            }

            Repeater {
                model: content.one ? [] : root.entry.items.slice(0, root.all ? 12 : 4)

                delegate: Item {
                    id: message

                    required property var modelData
                    required property int index

                    width: content.width
                    height: body.height + 8

                    Text {
                        id: body

                        y: 8
                        width: parent.width - age.width - 16
                        text: Notify.sanitizeBody(message.modelData?.body)
                        color: message.index === 0 ? Base16.base05 : Look.soft
                        font.family: Theme.fontFamily
                        font.pixelSize: root.panel.compact ? 16 : 17
                        font.hintingPreference: Font.PreferFullHinting
                        renderType: Text.NativeRendering
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Mono {
                        id: age

                        anchors {
                            right: parent.right
                            top: body.top
                            topMargin: 3
                        }
                        text: Notifs.ageOf(message.modelData).replace(" ago", "")
                        font.pixelSize: 13
                    }
                }
            }

            Mono {
                topPadding: 8
                visible: root.entry.items.length > 4 && !root.all
                text: `and ${root.entry.items.length - 4} earlier`
                color: earlier.containsMouse ? Look.accent : Look.soft

                MouseArea {
                    id: earlier

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.all = true
                }
            }

            Item {
                width: parent.width
                height: 18 + Math.max(content.buttons.length > 0 ? 38 : 24, actions.height)

                Flow {
                    id: actions

                    y: 18
                    width: parent.width - keys.width - 16
                    spacing: 10

                    Repeater {
                        model: content.buttons

                        delegate: Chip {
                            required property var modelData
                            required property int index

                            primary: modelData === content.enter
                            // digits belong to the filter once something is typed
                            key: primary ? "↵" : root.panel.host.query === "" ? `${index + 1}` : `Alt ${index + 1}`
                            text: root.flat(modelData?.text)
                            onClicked: Notifs.activate(root.note, modelData)
                        }
                    }

                    Hint {
                        visible: content.buttons.length === 0
                        height: 24
                        key: "↵"
                        label: content.enter ? "open" : content.one ? "dismiss" : "dismiss newest"
                    }
                }

                Hint {
                    id: keys

                    anchors.right: parent.right
                    y: 18 + (content.buttons.length > 0 ? (38 - height) / 2 : 0)
                    visible: content.buttons.length > 0 || content.enter !== null || !content.one
                    key: "Del"
                    label: content.one ? "dismiss" : "dismiss all"
                }
            }
        }
    }
}
