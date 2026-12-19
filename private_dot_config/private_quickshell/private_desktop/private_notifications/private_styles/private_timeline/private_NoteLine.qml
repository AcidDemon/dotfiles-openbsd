import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// A notification as one quiet line: low urgency, and every entry while the calendar is open.
Rectangle {
    id: root

    required property var g
    // newest first
    required property var items
    property string level: "low"
    property bool selected: false
    property bool numbered: false
    property color fill: "transparent"
    readonly property var newest: items[0] ?? null
    readonly property bool hovered: hover.hovered
    // as many as fit beside the cross and a bit of the summary; the number keys reach the others
    readonly property var buttons: selected || hovered ? Notifs.buttonsOf(newest).slice(0, Math.max(1, Math.floor((width - 190) / 130))) : []

    signal activated(var action)
    signal dismissed

    implicitHeight: 30
    radius: 8
    color: selected || hovered ? Qt.tint(Base16.base00, Qt.alpha(Theme.accClock, selected ? 0.12 : 0.05)) : fill
    border.width: selected ? 2 : 0
    border.color: Theme.accClock

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.activated(null)
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 12
            rightMargin: 4
        }
        spacing: 10

        Portrait {
            notification: root.newest
            size: 22
        }

        Glyph {
            visible: root.level === "critical"
            text: "\u{F0403}"
            size: 16
            color: Theme.stCritical
        }

        Txt {
            visible: root.level === "critical" && root.buttons.length === 0
            text: "Critical"
            font.pixelSize: root.g.label
            color: Theme.stCritical
        }

        Txt {
            Layout.fillWidth: root.buttons.length > 0
            Layout.maximumWidth: root.buttons.length > 0 ? Infinity : root.width * 0.5
            text: (root.newest?.summary || root.newest?.appName || "") + (root.items.length > 1 ? ` ×${root.items.length}` : "")
            textFormat: Text.PlainText
            maximumLineCount: 1
            elide: Text.ElideRight
            font.pixelSize: root.g.body
            font.weight: root.level === "low" ? Font.Normal : Font.Medium
            color: root.level === "low" ? Base16.subtext0 : Theme.fg
        }

        Txt {
            Layout.fillWidth: true
            visible: root.buttons.length === 0
            text: Notify.sanitizeBody(root.newest?.body ?? "").replace(/<br>/g, " ")
            textFormat: Text.StyledText
            maximumLineCount: 1
            elide: Text.ElideRight
            font.pixelSize: root.g.label
            font.weight: Font.Normal
            color: Theme.fgDim
        }

        Repeater {
            model: root.buttons

            delegate: Btn {
                required property var modelData
                required property int index

                implicitHeight: 24
                size: 13
                maxWidth: 120
                primary: true
                hint: root.numbered ? String(index + 1) : ""
                text: modelData.text
                onClicked: root.activated(modelData)
            }
        }

        Btn {
            implicitHeight: 24
            visible: root.selected || root.hovered
            size: 12
            primary: true
            glyph: "\u{F0156}"
            onClicked: root.dismissed()
        }
    }
}
