import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"
import "../../Notify.js" as Notify

// the selected entry in full: every message of that sender, what else the same app has here, and the facts
Column {
    id: root

    required property var sc
    readonly property var g: sc.g
    readonly property var entry: sc.host.currentEntry
    readonly property var newest: entry?.newest ?? null
    readonly property bool dnd: Notifs.dnd
    // a conversation reads downwards
    readonly property var messages: (entry?.items ?? []).filter(n => n?.body).reverse()
    readonly property int letters: messages.reduce((sum, n) => sum + n.body.length, 0)
    readonly property int messageSize: g.compact ? (letters < 160 ? 19 : 15) : letters < 160 ? 28 : letters < 500 ? 22 : 17
    readonly property var siblings: sc.host.entries.filter(e => entry && e.app === entry.app && e.key !== entry.key).slice(0, 6)
    // a screenshot or photo is shown whole; a small one is the sender's face
    readonly property bool photo: picture.implicitWidth > 1.5 * g.heroI
    readonly property string face: sc.pictureOf(newest)

    function received(n) {
        const date = new Date(Notifs.arrivals[n?.id] ?? Date.now());
        const time = Qt.formatTime(date, "HH:mm");
        return sc.sameDay(date, new Date()) ? `Today at ${time}` : `${sc.longDate(date)}, ${time}`;
    }

    width: sc.contentWidth
    spacing: g.compact ? 26 : 40

    Hero {
        width: parent.width
        visible: root.entry !== null
        sc: root.sc
        title: root.sc.titleOf(root.entry)
        icon: root.sc.iconOf(root.newest)
        image: root.photo ? "" : root.face
        glyph: "\u{F009A}"
        note: root.entry ? `${root.sc.flat(root.entry.name)}, ${Notifs.ageOf(root.newest).toLowerCase()}` : ""

        Txt {
            visible: text !== ""
            text: root.entry?.level === "critical" ? "\u{F0026}  Critical, stays until you dismiss it"
                : (root.entry?.items.length ?? 0) > 1 ? `${root.entry.items.length} messages`
                : ""
            textFormat: Text.PlainText
            font.pixelSize: root.g.compact ? 14 : 17
            font.weight: root.entry?.level === "critical" ? Font.DemiBold : Font.Normal
            color: root.entry?.level === "critical" ? Theme.stCritical : Theme.fg
        }
    }

    Hero {
        width: parent.width
        visible: root.entry === null
        sc: root.sc
        title: root.sc.host.query !== "" ? "Nothing matches" : root.dnd ? "Do Not Disturb" : "All clear"
        glyph: root.sc.host.query !== "" ? "\u{F0349}" : root.dnd ? "\u{F009B}" : "\u{F009A}"
        note: root.sc.host.query !== "" ? `None of the ${Notifs.count} notifications` : root.dnd ? "On until you turn it off" : "Nothing is waiting for you"
    }

    Facts {
        visible: root.entry === null && root.sc.host.query === ""
        sc: root.sc
        boxWidth: root.width
        facts: root.dnd
            ? [["Pop-ups", "Held back; notifications still land in the list"], ["Critical", "Still pop up, timer alarms included"]]
            : [["Pop-ups", "Show at this edge, then land in the list"], ["Critical", "Stay on screen until you dismiss them"]]
    }

    Column {
        width: parent.width
        visible: root.messages.length > 0
        spacing: 6

        Repeater {
            model: root.messages

            delegate: Rectangle {
                id: message

                required property var modelData
                readonly property bool current: modelData === root.newest
                readonly property real pad: root.g.compact ? 14 : 22

                width: root.width
                height: words.implicitHeight + 2 * (root.g.compact ? 13 : 18)
                radius: 14
                color: current ? root.sc.card : root.sc.stageBg

                Rectangle {
                    visible: message.current
                    width: 5
                    height: parent.height
                    topLeftRadius: 14
                    bottomLeftRadius: 14
                    color: root.entry?.level === "critical" ? Theme.stCritical : root.sc.accent
                }

                Txt {
                    id: time

                    x: message.pad
                    anchors.baseline: words.baseline
                    text: Qt.formatTime(new Date(Notifs.arrivals[message.modelData?.id] ?? Date.now()), "HH:mm")
                    font.pixelSize: root.g.compact ? 13 : 15
                    font.weight: Font.Normal
                    color: message.current ? Theme.fg : root.sc.dim
                }

                Txt {
                    id: words

                    x: message.pad + (root.g.compact ? 52 : 76)
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - message.pad
                    text: Notify.sanitizeBody(message.modelData?.body ?? "")
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    lineHeight: 1.12
                    font.pixelSize: root.messageSize
                    font.weight: Font.Normal
                    color: message.current ? Theme.fg : root.sc.dim
                }
            }
        }
    }

    ClippingRectangle {
        visible: root.photo
        width: Math.min(root.width, picture.implicitWidth, 420 * picture.implicitWidth / Math.max(1, picture.implicitHeight))
        height: width * picture.implicitHeight / Math.max(1, picture.implicitWidth)
        radius: 14
        color: root.sc.card

        Image {
            id: picture

            anchors.fill: parent
            source: root.face
            asynchronous: !String(source).startsWith("image://")
        }
    }

    Column {
        width: parent.width
        visible: root.siblings.length > 0

        Row {
            spacing: 10
            bottomPadding: 6

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0369}"
                size: 16
                color: root.sc.dim
            }

            Txt {
                text: `Also from ${root.sc.flat(root.entry?.name)}`
                textFormat: Text.PlainText
                font.pixelSize: 14
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        Repeater {
            model: root.siblings

            delegate: Rectangle {
                id: sibling

                required property var modelData

                width: root.width
                height: root.g.compact ? 40 : 46
                color: siblingMouse.containsMouse ? Qt.tint(root.sc.stageBg, Qt.alpha(Theme.fg, 0.05)) : root.sc.stageBg

                Txt {
                    id: who

                    anchors.verticalCenter: parent.verticalCenter
                    x: 4
                    width: Math.min(implicitWidth, parent.width * 0.45)
                    text: root.sc.titleOf(sibling.modelData)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.g.compact ? 14 : 15
                }

                Txt {
                    anchors {
                        left: who.right
                        leftMargin: 14
                        right: when.left
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.sc.oneLine(sibling.modelData.newest?.body)
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    font.pixelSize: root.g.compact ? 14 : 15
                    font.weight: Font.Normal
                    color: root.sc.dim
                }

                Txt {
                    id: when

                    anchors {
                        right: parent.right
                        rightMargin: 4
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.sc.age(sibling.modelData.newest)
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    color: root.sc.dim
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                MouseArea {
                    id: siblingMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.sc.host.select(sibling.modelData)
                }
            }
        }
    }

    Facts {
        visible: root.entry !== null
        sc: root.sc
        boxWidth: root.width
        columns: root.g.compact ? 1 : 2
        facts: root.entry && root.newest ? [
            ["App", root.newest?.desktopEntry || root.entry.name, true],
            ["Received", root.received(root.newest)],
            ["Urgency", root.entry.level === "critical" ? "Critical, pop-up stays" : `${root.entry.level === "low" ? "Low" : "Normal"}, pops up for ${Math.round(Notifs.timeoutOf(root.newest) / 1000)} s`],
            ["Actions", root.sc.actions.filter(action => action.sender).map(action => action.label).join(", ") || "None"]
        ] : []
    }
}
