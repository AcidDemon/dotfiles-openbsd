import QtQuick

// a piece falls the last 24 px into its slot, a moment after the one above it
Translate {
    id: root

    required property Item piece
    required property var panel
    property int order: 0
    readonly property SequentialAnimation fall: SequentialAnimation {
        PropertyAction { target: root.piece; property: "opacity"; value: 0 }
        PauseAnimation { duration: root.panel.settled ? 0 : Math.min(root.order, 6) * 30 }
        ParallelAnimation {
            NumberAnimation { target: root; property: "y"; from: -24; to: 0; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            NumberAnimation { target: root.piece; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
        }
    }
    // the empty sheet or the media capsule can turn up while the panel is open
    readonly property Connections later: Connections {
        target: root.piece

        function onVisibleChanged() {
            if (root.piece.visible && root.panel.settled && root.panel.reveal === 1) root.fall.restart();
        }
    }

    // a segment change unrolls the whole set instead
    Component.onCompleted: if (panel.reveal === 1) fall.start()
}
