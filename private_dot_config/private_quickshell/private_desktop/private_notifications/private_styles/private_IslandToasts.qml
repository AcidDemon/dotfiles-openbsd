import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Notifications
import qs.bar as Bar
import qs.notifications
import qs.theme
import "island"
import "island/Liquid.js" as Liquid

// Drops hanging from the bar's centre pill, each joined to the one above by a thin neck, all in one
// outline. The newest hangs on top at full size; older ones narrow to a single line.
Item {
    id: root

    required property var host
    readonly property bool centered: true
    readonly property bool overBar: true
    readonly property real windowWidth: 780
    readonly property Item maskItem: reach

    readonly property var pill: Bar.Notifs.islands.find(island => island.screenName === host.screen?.name) ?? null
    readonly property bool fromPill: pill?.shown ?? false
    readonly property real pillTop: Theme.railMarginTop + (Theme.railHeight - Theme.pillHeight) / 2
    readonly property real shoulder: Theme.railMarginTop + Theme.railHeight + 8
    readonly property real center: windowWidth / 2
    readonly property real neck: 96
    readonly property real gap: 26
    property bool ready: false

    // critical ones always, then the newest
    readonly property var visibleOnes: {
        const critical = n => n.urgency === NotificationUrgency.Critical;
        return Bar.Notifs.popups.filter(critical).concat(Bar.Notifs.popups.filter(n => !critical(n))).slice(0, 5);
    }

    // a drop its sender took back is gone at once; the place it leaves still closes softly
    property var hole: null
    property real holeGrow: 0

    // itemAt() does not tell when the order changes
    property int revision: 0
    readonly property var drops: {
        revision;
        const list = [];
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (item) list.push({ grow: item.grow, width: item.fullWidth, height: item.fullHeight });
        }
        if (holeGrow > 0) list.splice(hole.at, 0, { grow: holeGrow, width: hole.width, height: hole.height });
        return list;
    }
    readonly property real grown: Math.max(0, ...drops.map(drop => drop.grow))
    // without a track the pill is a small one with a bell, there only as long as a drop is
    readonly property real pillWidth: fromPill ? pill.width : 38 + 22 * grown
    readonly property var placed: Liquid.hang(drops, pillWidth, shoulder, neck, gap)

    Connections {
        target: root.Window.window
        enabled: !root.ready

        function onFrameSwapped() {
            root.ready = true;
        }
    }

    NumberAnimation {
        id: close

        target: root
        property: "holeGrow"
        from: 1
        to: 0
        duration: 240
        easing.type: Easing.InOutCubic
    }

    // below the bar only: its own pill keeps its clicks
    Item {
        id: reach

        readonly property var last: root.placed[root.placed.length - 1] ?? null

        x: root.center - width / 2
        y: root.shoulder
        width: 640
        height: last ? Math.max(0, last.y + last.height - y) : 0
    }

    HoverHandler {
        id: hover
    }

    Repeater {
        // by number: the list itself is a new one every frame while something moves
        model: root.placed.length

        delegate: RectangularShadow {
            required property int index
            readonly property var place: root.placed[index] ?? null

            x: root.center - width / 2
            y: place?.y ?? 0
            width: place?.width ?? 0
            height: place?.height ?? 0
            opacity: Math.min(1, height / 40)
            radius: 26
            blur: 22
            offset.y: 8
            color: Ink.shadow
        }
    }

    Blob {
        anchors.fill: parent
        opacity: root.fromPill ? 1 : Math.min(1, root.grown * 4)
        outline: Liquid.chain(root.center, root.pillWidth - 1, root.pillTop + 0.5, root.pillTop + Theme.pillHeight - 0.5, root.shoulder + 0.5, root.neck,
            root.placed.map(drop => ({ y: drop.y + 0.5, width: drop.width - 1, height: drop.height - 1 })))
    }

    Loader {
        x: root.center - width / 2
        y: root.pillTop
        active: root.fromPill
        sourceComponent: Bar.Island {
            bare: true
            width: root.pill?.width ?? 0
            maxWidth: root.pill?.maxWidth ?? 600
        }
    }

    Bar.Glyph {
        x: root.center - width / 2
        y: root.pillTop
        height: Theme.pillHeight
        visible: !root.fromPill
        opacity: root.grown
        text: Bar.Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
        size: 18
        color: Ink.accent
    }

    Repeater {
        id: repeater

        model: ScriptModel {
            values: Bar.Notifs.popups
        }
        onItemAdded: root.revision++
        onItemRemoved: (index, item) => {
            if (item.grow > 0.5) {
                root.hole = { at: index, width: item.fullWidth, height: item.fullHeight };
                close.restart();
            }
            root.revision++;
        }

        delegate: Item {
            id: drop

            required property var modelData
            required property int index
            readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
            readonly property bool low: modelData?.urgency === NotificationUrgency.Low
            readonly property bool compact: low || index > 0 && !critical
            readonly property bool there: root.ready && !life.leaving && root.visibleOnes.includes(modelData)
            readonly property var place: root.placed[index + (root.holeGrow > 0 && root.hole.at <= index ? 1 : 0)] ?? null
            property real grow: there ? 1 : 0
            property real fullWidth: compact ? 580 : index > 0 ? 610 : 640
            property real fullHeight: (compact ? line.implicitHeight : note.implicitHeight + 12) + (critical ? 0 : 10)

            x: root.center - width / 2
            y: place?.y ?? 0
            width: place?.width ?? 0
            height: place?.height ?? 0
            clip: true

            Behavior on grow {
                id: growing

                // not by `there`: its bindings here would only update after the animation has started
                NumberAnimation {
                    duration: growing.targetValue > 0 ? 380 : 240
                    easing.type: growing.targetValue > 0 ? Easing.OutQuint : Easing.InOutCubic
                }
            }

            Behavior on fullWidth {
                NumberAnimation { duration: 300; easing.type: Easing.OutQuint }
            }

            Behavior on fullHeight {
                enabled: drop.grow === 1
                NumberAnimation { duration: 300; easing.type: Easing.OutQuint }
            }

            ToastLife {
                id: life

                notification: drop.modelData
                // one look at any of them holds them all
                hovered: hover.hovered
                leaveMs: 260
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: event => {
                    if (event.button === Qt.MiddleButton) life.leave(true);
                    else Bar.Notifs.activate(drop.modelData, null);
                }
            }

            Item {
                id: content

                x: (drop.width - width) / 2
                width: drop.fullWidth
                height: drop.fullHeight
                opacity: drop.there ? 1 : 0

                Behavior on opacity {
                    id: showing

                    SequentialAnimation {
                        PauseAnimation { duration: showing.targetValue > 0 ? 130 : 0 }
                        NumberAnimation { duration: showing.targetValue > 0 ? 170 : 90 }
                    }
                }

                Rectangle {
                    anchors {
                        fill: parent
                        margins: 5
                    }
                    visible: drop.critical
                    radius: 22
                    color: Ink.alarmWell
                    border.width: 2
                    border.color: Ink.alarm
                }

                Note {
                    id: note

                    x: 6
                    y: 6
                    width: parent.width - 12
                    visible: opacity > 0
                    opacity: drop.compact ? 0 : 1
                    notification: drop.modelData
                    critical: drop.critical
                    closable: true
                    ground: Ink.alarmWell
                    onActivated: action => Bar.Notifs.activate(drop.modelData, action)
                    onDismissed: life.leave(true)

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }
                }

                NoteLine {
                    id: line

                    x: 6
                    y: 4
                    width: parent.width - 12
                    visible: opacity > 0
                    opacity: drop.compact ? 1 : 0
                    notification: drop.modelData
                    quiet: drop.low
                    closable: true
                    onActivated: action => Bar.Notifs.activate(drop.modelData, action)
                    onDismissed: life.leave(true)

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }
                }

                // shrinks towards the neck the drop will be drawn back into
                Rectangle {
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                        bottomMargin: 8
                    }
                    visible: !drop.critical
                    width: (parent.width - 64) * life.remaining
                    height: 3
                    radius: 1.5
                    color: drop.low ? Theme.overlay0 : Qt.alpha(Ink.accent, 0.75)
                }
            }
        }
    }
}
