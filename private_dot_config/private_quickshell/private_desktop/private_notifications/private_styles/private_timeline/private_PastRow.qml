import QtQuick
import qs.bar
import qs.theme
import "River.js" as River

// One row below now: a gap, a card or a quiet line.
Item {
    id: root

    required property var modelData
    required property int index
    required property var g
    property var weekdays: []
    property bool last: false
    property bool folded: false
    property bool selected: false
    // digits go into the filter while it has text
    property bool numbered: false
    readonly property var entry: modelData.entry ?? null
    readonly property string level: entry?.level ?? "normal"
    readonly property bool line: entry !== null && (folded || level === "low")
    readonly property bool stacked: !line && (entry?.items.length ?? 0) > 1
    readonly property var labels: (modelData.times ?? []).map(time => River.timeLabel(time, Notifs.now, weekdays))
    readonly property Item body: content.item

    signal activated(var action)
    signal dismissed

    visible: entry !== null || !folded
    implicitHeight: entry ? (body?.implicitHeight ?? 0) + (line ? 4 : 10) : modelData.height

    NumberAnimation on opacity {
        from: 0
        to: 1
        duration: Theme.animNormal
    }

    Ruler {
        anchors.fill: parent
        g: root.g
        node: !root.entry ? "break" : root.level === "critical" ? "critical" : root.level === "low" ? "low" : root.stacked && root.body.lastY > root.body.firstY ? "stack" : "dot"
        nodeY: !root.entry || root.line || !root.body ? root.height / 2 : content.y + (root.stacked ? root.body.firstY : root.body.headY)
        nodeEnd: node === "stack" ? nodeY + root.body.lastY - root.body.firstY : nodeY
        ends: root.last
        label: !root.entry ? root.modelData.label : root.stacked ? "" : root.labels[0] ?? ""
        strong: root.level === "critical"
        tone: root.level === "critical" ? Theme.stCritical : root.selected ? Theme.fg : root.entry ? Base16.subtext0 : Theme.fgDim
    }

    Loader {
        id: content

        x: root.g.pad
        y: root.line ? 2 : 5
        width: root.g.content
        sourceComponent: !root.entry ? null : root.line ? lineComponent : cardComponent
    }

    Component {
        id: lineComponent

        NoteLine {
            g: root.g
            items: root.entry.items
            level: root.level
            selected: root.selected
            numbered: root.numbered
            onActivated: action => root.activated(action)
            onDismissed: root.dismissed()
        }
    }

    Component {
        id: cardComponent

        NoteCard {
            g: root.g
            items: root.entry.items
            times: root.labels
            level: root.level
            selected: root.selected
            numbered: root.numbered
            onActivated: action => root.activated(action)
            onDismissed: root.dismissed()
        }
    }
}
