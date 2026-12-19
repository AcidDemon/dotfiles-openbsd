import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// one sender: a headline, then its message, or several as a conversation; critical wears a red band
Item {
    id: card

    required property var entry
    required property var look
    property bool selected: false
    // the digits run its buttons right now
    property bool numbered: false
    property bool sunk: false
    property bool leaving: false
    readonly property real k: look.k
    readonly property real radius: 22 * k
    readonly property bool critical: entry.level === "critical"
    readonly property var note: entry.newest
    readonly property string image: look.pictureOf(note)
    readonly property var buttons: Notifs.buttonsOf(note)
    // oldest first, as a conversation reads
    readonly property var messages: entry.items.filter(n => n?.body).slice(0, 4).reverse()
    readonly property int hidden: entry.items.filter(n => n?.body).length - messages.length

    signal hovered(var event, Item area)
    signal run(var action)
    signal dismiss

    implicitHeight: face.implicitHeight
    opacity: leaving ? 0 : sunk ? 0.22 : 1
    scale: leaving || sunk ? 0.94 : 1
    onSunkChanged: look.settle()

    Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Behavior on scale {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Glass {
        id: face

        look: card.look
        scrolls: true
        blurred: !card.sunk && !card.leaving
        y: card.selected ? -6 * card.k : 0
        width: card.width
        height: card.height
        implicitHeight: (card.critical ? band.height : 0) + body.implicitHeight + 38 * card.k
        radius: card.radius
        shadow: card.selected ? 1 : 0

        Behavior on y {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        MouseArea {
            id: area

            anchors.fill: parent
            enabled: !card.sunk
            hoverEnabled: true
            onPositionChanged: event => card.hovered(event, area)
            onClicked: card.run(null)
        }

        Rectangle {
            id: band

            enabled: !card.sunk && !card.leaving
            visible: card.critical
            width: parent.width
            height: 64 * card.k
            topLeftRadius: card.radius
            topRightRadius: card.radius
            color: Theme.stCritical

            Row {
                x: 22 * card.k
                height: parent.height
                spacing: 13 * card.k

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F0026}"
                    size: 30 * card.k
                    color: card.look.onCritical
                }

                Txt {
                    id: word

                    anchors.verticalCenter: parent.verticalCenter
                    text: "Critical"
                    font.pixelSize: card.look.px(19)
                    font.weight: Font.ExtraBold
                    color: card.look.onCritical
                }

                Txt {
                    anchors.baseline: word.baseline
                    text: "stays until you dismiss it"
                    font.pixelSize: card.look.px(16)
                    color: card.look.onCritical
                }
            }
        }

        Column {
            id: body

            enabled: !card.sunk && !card.leaving
            x: 22 * card.k
            y: (card.critical ? band.height : 0) + 20 * card.k
            width: parent.width - 2 * x
            spacing: 14 * card.k

            Row {
                width: parent.width
                spacing: 16 * card.k

                ClippingRectangle {
                    id: picture

                    visible: card.image !== ""
                    width: 72 * card.k
                    height: width
                    radius: 16 * card.k
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: card.image
                        sourceSize: Qt.size(144, 144)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: !String(source).startsWith("image://")
                    }
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (picture.visible ? picture.width + parent.spacing : 0)
                    text: card.note?.summary || card.entry.name
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: 28 * card.k
                    font.weight: Font.Light
                    color: card.look.ink
                }
            }

            Txt {
                width: parent.width
                visible: card.messages.length === 1 && card.entry.items.length === 1
                text: visible ? Notify.sanitizeBody(card.note?.body) : ""
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 6
                elide: Text.ElideRight
                lineHeight: 1.12
                font.pixelSize: card.look.px(19)
                font.weight: Font.Normal
                color: card.critical ? card.look.ink : card.look.soft
            }

            Txt {
                visible: card.hidden > 0
                text: `${card.hidden} earlier`
                font.pixelSize: card.look.px(15)
                color: card.look.soft
            }

            Column {
                width: parent.width
                visible: card.entry.items.length > 1 && card.messages.length > 0
                spacing: 9 * card.k

                Repeater {
                    model: card.entry.items.length > 1 ? card.messages : []

                    delegate: Rectangle {
                        id: bubble

                        required property var modelData

                        width: message.width + 36 * card.k
                        height: message.implicitHeight + 20 * card.k
                        radius: 18 * card.k
                        bottomLeftRadius: 6 * card.k
                        color: Qt.alpha(Theme.fg, 0.09)

                        Txt {
                            id: message

                            x: 18 * card.k
                            y: 10 * card.k
                            width: Math.min(implicitWidth, card.width - 80 * card.k)
                            text: `${Notify.sanitizeBody(bubble.modelData?.body)}&nbsp; <font size="1" color="${card.look.soft}">${Notifs.ageOf(bubble.modelData).replace(/ /g, "&nbsp;")}</font>`
                            textFormat: Text.StyledText
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            font.pixelSize: card.look.px(19)
                            font.weight: Font.Normal
                            color: card.look.ink
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                visible: card.critical || card.buttons.length > 0
                spacing: 12 * card.k

                Repeater {
                    model: card.buttons

                    delegate: Key {
                        required property var modelData
                        required property int index

                        look: card.look
                        maxWidth: body.width
                        label: modelData.text
                        number: index < 9 ? index + 1 : 0
                        numbered: card.numbered
                        onClicked: card.run(modelData)
                    }
                }

                Key {
                    visible: card.critical
                    look: card.look
                    glyph: "\u{F0156}"
                    label: "Dismiss"
                    onClicked: card.dismiss()
                }
            }

            Item {
                width: parent.width
                height: age.implicitHeight

                Txt {
                    id: age

                    text: Notifs.ageOf(card.note)
                    font.pixelSize: card.look.px(15)
                    font.weight: Font.Normal
                    color: card.selected ? Theme.fg : card.look.soft
                }

                Txt {
                    anchors.right: parent.right
                    visible: card.entry.items.length > 1
                    text: `${card.entry.items.length} messages`
                    font.pixelSize: card.look.px(15)
                    font.weight: Font.Normal
                    color: card.selected ? Theme.fg : card.look.soft
                }
            }
        }
    }
}
