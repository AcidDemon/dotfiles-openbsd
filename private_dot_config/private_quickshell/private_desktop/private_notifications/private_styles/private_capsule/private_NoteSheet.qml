import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// one sender: the newest message on a sheet, the earlier ones on a second sheet hanging out below it
Item {
    id: root

    // the entry's key
    required property string modelData
    required property int index
    required property var panel
    // what the list shows; a sheet rolls up at that edge and loses its text on the way
    required property real viewTop
    required property real viewBottom
    property point origin
    readonly property var m: panel.m
    // a removed entry is gone a moment before its delegate
    readonly property var entry: panel.host.entries.find(e => e.key === modelData) ?? ({ key: "", level: "", name: "", newest: null, items: [] })
    readonly property var note: entry.newest
    readonly property string heading: note?.summary || entry.name
    readonly property var older: entry.items.slice(1)
    readonly property bool low: entry.level === "low"
    readonly property bool critical: entry.level === "critical"
    readonly property var buttons: Notifs.buttonsOf(note)
    readonly property var enterAction: panel.host.enterAction(entry)
    readonly property bool selected: panel.host.currentEntry?.key === modelData
    readonly property bool unrolled: panel.host.query !== "" || panel.unrolled[modelData] === true
    readonly property var shownOlder: older.slice(0, unrolled ? 8 : low ? 0 : 2)
    readonly property int hiddenOlder: older.length - shownOlder.length
    readonly property bool longBody: !low && (body.truncated || body.lineCount > 2)
    readonly property bool rollable: older.length > (low ? 0 : 2) || longBody
    // a quiet line stays one line until it is unrolled
    readonly property bool hinting: rollable && panel.host.query === "" && (unrolled || !low)
    readonly property bool hasUnder: shownOlder.length > 0 || hinting
    readonly property bool canClose: front.hovered || selected || critical
    readonly property color ink: selected ? Theme.onAccent : Theme.fg
    readonly property color softInk: selected ? Qt.alpha(Theme.onAccent, 0.8) : Base16.subtext0

    readonly property real frontHeight: low ? 56 : Math.max(m.icon, words.implicitHeight) + 32
    readonly property real underHeight: hasUnder ? lines.implicitHeight + 16 : 0
    readonly property real from: viewTop - y
    readonly property real to: viewBottom - y
    property real shownUnder: underHeight
    property real fold: panel.folding === modelData || panel.folding === "*" ? 1 : 0
    readonly property list<Region> glass: [front, under].filter(piece => piece.opacity > 0.5).map(piece => piece.region)

    // what is left of a piece at the list's edge fades before it becomes a sliver
    function presence(piece, full) {
        return (1 - fold) * Math.min(1, piece.height / Math.min(full, 40));
    }

    function legibility(piece, full) {
        return Math.max(0, Math.min(1, 2 * piece.height / Math.min(full, 76) - 1));
    }

    implicitHeight: frontHeight + Math.max(0, underHeight - 2)

    Behavior on shownUnder {
        NumberAnimation { duration: 260; easing.type: Easing.OutQuint }
    }

    // dismissed: the sheet shrinks to its icon
    Behavior on fold {
        NumberAnimation { duration: 140; easing.type: Easing.InCubic }
    }

    GlassPiece {
        id: under

        readonly property real start: root.frontHeight - 2

        x: 20
        y: Math.max(start, Math.min(root.from, start + root.shownUnder))
        width: root.width - 40
        height: Math.max(0, Math.min(start + root.shownUnder, root.to) - y)
        visible: height > 1 && root.fold < 1
        opacity: root.presence(under, root.shownUnder)
        origin: Qt.point(root.origin.x + root.x, root.origin.y + root.y)
        radius: 24
        hanging: true
        clipped: true
        glass: Theme.light ? 0.8 : 0.84
        hoverable: root.rollable
        onClicked: root.panel.toggleUnrolled(root.entry)

        Column {
            id: lines

            x: 22
            y: 8 + under.start - under.y
            width: parent.width - 44
            opacity: root.legibility(under, root.shownUnder)
            spacing: 5

            Repeater {
                model: root.shownOlder

                delegate: Item {
                    id: line

                    required property var modelData

                    width: lines.width
                    height: lineText.implicitHeight

                    Label {
                        id: lineText

                        x: root.m.icon - 10
                        width: parent.width - x - lineAge.implicitWidth - 12
                        text: Notify.sanitizeBody(line.modelData?.body ?? "")
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: root.unrolled ? 4 : 1
                        elide: Text.ElideRight
                        font.pixelSize: root.m.body - 1
                        color: Base16.subtext0
                    }

                    Mono {
                        id: lineAge

                        anchors.right: parent.right
                        height: root.m.body + 5
                        text: Notifs.ageOf(line.modelData)
                        font.pixelSize: 12
                        color: Base16.subtext0
                    }
                }
            }

            Item {
                width: lines.width
                height: 18
                visible: root.hinting

                Mono {
                    x: root.m.icon - 10
                    width: parent.width - x - hint.width - 12
                    height: parent.height
                    text: root.hiddenOlder > 0 ? `${root.hiddenOlder} more from ${root.heading}` : root.unrolled ? "" : "Long message"
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    color: Base16.subtext0
                }

                KeyHint {
                    id: hint

                    anchors.right: parent.right
                    key: "Space"
                    label: root.unrolled ? "roll up" : "unroll"
                    size: 12
                }
            }
        }
    }

    GlassPiece {
        id: front

        y: Math.max(0, Math.min(root.from, root.frontHeight))
        width: root.width + (root.m.icon + 32 - root.width) * root.fold
        height: Math.max(0, Math.min(root.frontHeight, root.to) - y)
        visible: height > 1 && root.fold < 1
        opacity: root.presence(front, root.frontHeight)
        origin: Qt.point(root.origin.x + root.x, root.origin.y + root.y)
        radius: root.low ? 28 : root.m.sheet
        casts: !under.visible
        ring: root.critical ? Theme.stCritical : "transparent"
        selected: root.selected
        hoverable: true
        clipped: true
        onClicked: root.panel.open(root.entry, Notifs.actionsOf(root.note).find(a => a.identifier === "default"))

        Item {
            y: -front.y
            width: root.width
            height: root.frontHeight
            opacity: root.legibility(front, root.frontHeight)

            SenderIcon {
                x: root.low ? 14 : 16
                y: root.low ? 13 : 16
                width: root.low ? 30 : root.m.icon
                height: width
                notification: root.note
                count: root.entry.items.length
                onAccent: root.selected
            }

            // low urgency: one quiet line
            Item {
                id: quiet

                anchors {
                    fill: parent
                    leftMargin: 58
                    rightMargin: 14
                }
                visible: root.low

                Label {
                    id: quietTitle

                    width: Math.min(implicitWidth, parent.width * 0.5, quietEnd.x - 12)
                    height: parent.height
                    text: root.heading
                    elide: Text.ElideRight
                    font.pixelSize: root.m.body
                    color: root.ink
                }

                Label {
                    anchors {
                        left: quietTitle.right
                        right: quietEnd.left
                        leftMargin: 12
                        rightMargin: 12
                    }
                    height: parent.height
                    visible: width > 30
                    text: Notify.sanitizeBody(root.note?.body ?? "").replace(/<br>/g, " ")
                    textFormat: Text.StyledText
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    font.pixelSize: root.m.body - 1
                    color: root.softInk
                }

                Row {
                    id: quietEnd

                    anchors {
                        right: parent.right
                        rightMargin: root.canClose ? 42 : 4
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 8

                    Behavior on anchors.rightMargin {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }

                    ButtonLine {
                        visible: root.low && root.canClose && root.buttons.length > 0
                        buttons: root.buttons
                        room: quiet.width / 2
                        primary: root.selected ? root.enterAction : null
                        onAccent: root.selected
                        textSize: root.m.mono
                        onPicked: action => root.panel.open(root.entry, action)
                    }

                    Mono {
                        height: 36
                        text: Notifs.ageOf(root.note)
                        font.pixelSize: root.m.mono
                        color: root.softInk
                    }
                }
            }

            Column {
                id: words

                x: 16 + root.m.icon + 16
                y: Math.round((root.frontHeight - implicitHeight) / 2)
                width: parent.width - x - 18
                visible: !root.low

                Item {
                    width: parent.width
                    height: title.implicitHeight

                    Label {
                        id: title

                        width: parent.width - meta.width - meta.anchors.rightMargin - 14
                        text: root.heading
                        elide: Text.ElideRight
                        font.pixelSize: root.m.name
                        font.weight: Font.DemiBold
                        color: root.ink
                    }

                    Row {
                        id: meta

                        anchors {
                            right: parent.right
                            rightMargin: root.canClose ? 42 : 0
                        }
                        height: parent.height
                        spacing: 10

                        Behavior on anchors.rightMargin {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }

                        CriticalTag {
                            height: parent.height
                            visible: root.critical
                            size: root.m.mono
                            color: root.selected ? Theme.onAccent : Theme.matchOnDark
                        }

                        Mono {
                            width: Math.min(implicitWidth, 150)
                            height: parent.height
                            visible: root.entry.name !== root.heading
                            text: root.entry.name
                            elide: Text.ElideRight
                            font.pixelSize: root.m.mono
                            color: root.ink
                        }

                        Mono {
                            height: parent.height
                            text: Notifs.ageOf(root.note)
                            font.pixelSize: root.m.mono
                            color: root.softInk
                        }
                    }
                }

                Label {
                    id: body

                    width: parent.width
                    visible: body.text !== ""
                    topPadding: 3
                    text: Notify.sanitizeBody(root.note?.body ?? "")
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: root.unrolled ? 12 : 2
                    elide: Text.ElideRight
                    font.pixelSize: root.m.body
                    color: root.softInk
                }

                Item {
                    width: parent.width
                    height: 12 + actions.implicitHeight
                    visible: root.buttons.length > 0

                    Flow {
                        id: actions

                        y: 12
                        width: parent.width - (dismissHint.visible ? dismissHint.width + 12 : 0)
                        spacing: 8

                        Repeater {
                            model: root.buttons

                            delegate: ActionPill {
                                required property var modelData

                                label: modelData.text
                                primary: root.selected && root.enterAction === modelData
                                onAccent: root.selected
                                textSize: root.m.mono
                                onClicked: root.panel.open(root.entry, modelData)
                            }
                        }
                    }

                    Mono {
                        id: dismissHint

                        anchors {
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: 36
                        visible: root.selected
                        text: "Del dismiss"
                        font.pixelSize: root.m.mono
                        color: root.softInk
                    }
                }
            }

            RoundKey {
                x: parent.width - width - 13
                y: root.low ? 11 : words.y + (title.implicitHeight - height) / 2
                size: 34
                glyph: "\u{F0156}"
                glyphSize: 17
                onAccent: root.selected
                opacity: root.canClose ? 1 : 0
                onClicked: root.panel.dismiss(root.entry)
            }
        }
    }
}
