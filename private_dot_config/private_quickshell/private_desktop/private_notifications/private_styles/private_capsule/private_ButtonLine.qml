import QtQuick

// the sender's buttons on one line; if they do not fit into `room`, the longest give way
Row {
    id: root

    required property var buttons
    required property real room
    // the one Enter runs
    property var primary: null
    property bool onAccent: false
    property real textSize: 13
    readonly property real widest: {
        const widths = [];
        for (let i = 0; i < pills.count; i++) widths.push(pills.itemAt(i)?.implicitWidth ?? 0);
        widths.sort((a, b) => a - b);
        let left = room - spacing * (widths.length - 1);
        for (let i = 0; i < widths.length; i++) {
            const share = left / (widths.length - i);
            if (widths[i] > share) return Math.floor(share);
            left -= widths[i];
        }
        return room;
    }

    signal picked(var action)

    spacing: 8

    Repeater {
        id: pills

        model: root.buttons

        delegate: ActionPill {
            required property var modelData

            width: Math.min(implicitWidth, root.widest)
            label: modelData.text
            primary: modelData === root.primary
            onAccent: root.onAccent
            textSize: root.textSize
            onClicked: root.picked(modelData)
        }
    }
}
