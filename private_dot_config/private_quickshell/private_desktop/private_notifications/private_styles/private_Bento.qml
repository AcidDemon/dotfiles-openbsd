import QtQuick
import QtQuick.Effects
import Quickshell
import qs.bar
import qs.theme
import "bento"

// A tray of compartments on one module grid, hanging from the bell. Only the list is elastic;
// everything below it moves with its height, and missing parts change the spans instead of leaving a gap.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property bool keepSelection: true
    readonly property int closeDuration: 180
    readonly property bool compact: module < 160
    readonly property real module: Kit.moduleOf(host.screen)
    readonly property real gap: Kit.gap
    readonly property real half: 2 * module + gap
    readonly property bool hasMedia: controls.player !== null
    readonly property bool flatSound: !hasMedia && controls.streams.length === 0
    readonly property real rest: gap + half + gap + soundTarget + gap + module + gap
    readonly property real soundTarget: flatSound ? (module - gap) / 2 : module
    property real soundHeight: soundTarget
    // 24 px stay free below
    readonly property real listWanted: Math.min(list.wanted, height - tray.y - 24 - gap - rest)
    property real listTarget: 0
    property real listHeight: listTarget
    readonly property real fullHeight: gap + listHeight + rest - soundTarget + soundHeight
    // the last input came from the keyboard, so the pointer is only parked where it is
    property bool typing: false

    property bool opened: false
    readonly property bool shown: opened && !host.closing
    property real roll: shown ? 1 : 0
    // niri's blur cannot fade, so it comes and goes halfway through the tray's fade
    readonly property Region blurRegion: tray.opacity > 0.5 ? blur : null

    // an arrival must not push a key away under the pointer; the list scrolls until the pointer has left
    function settleList() {
        if (opened && lower.hovered && !typing) return;
        listTarget = listWanted;
    }

    function keyPressed(event) {
        typing = true;
        settleList();
        if (event.key === Qt.Key_Tab && ShellTimer.phase === "idle") timer.focusInput();
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) todo.focusInput();
        else return false;
        return true;
    }

    onListWantedChanged: settleList()
    Component.onCompleted: opened = true

    Behavior on listHeight {
        enabled: root.roll === 1
        NumberAnimation { duration: 200; easing.type: Easing.OutQuint }
    }

    Behavior on soundHeight {
        enabled: root.roll === 1
        NumberAnimation { duration: 200; easing.type: Easing.OutQuint }
    }

    // the direction comes from the target, which is set before the animation starts
    Behavior on roll {
        id: rolling

        NumberAnimation {
            duration: rolling.targetValue === 1 ? 300 : root.closeDuration
            // no overshoot: the tray hangs from the bar
            easing.type: rolling.targetValue === 1 ? Easing.OutQuint : Easing.InCubic
        }
    }

    Region {
        id: blur

        item: tray
        radius: tray.radius
    }

    RectangularShadow {
        anchors.fill: tray
        opacity: tray.opacity
        radius: tray.radius
        offset.y: 18
        blur: 48
        color: Kit.shadow
    }

    Rectangle {
        id: tray

        x: parent.width - width - 6
        y: Theme.railMarginTop + Theme.railHeight + 8
        width: 4 * root.module + 5 * root.gap
        height: 24 + (root.fullHeight - 24) * root.roll
        opacity: root.shown ? 1 : 0
        radius: 26
        color: Kit.tray
        border.width: 1
        border.color: Kit.rim

        Behavior on opacity {
            id: fading

            NumberAnimation { duration: fading.targetValue === 1 ? 90 : root.closeDuration }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.host.focusKeys()
        }

        Item {
            anchors {
                fill: parent
                margins: root.gap
            }
            clip: true

            // first, so the switches never move
            Shelf {
                step: 0

                QuickWell {
                    width: parent.width
                    height: root.module
                    controls: root.controls
                    compact: root.compact
                }
            }

            Shelf {
                step: 1
                y: root.module + root.gap

                ListWell {
                    id: list

                    width: parent.width
                    height: root.listHeight
                    host: root.host
                    settledHeight: root.listTarget
                }
            }

            Item {
                y: root.module + root.listHeight + 2 * root.gap
                width: parent.width
                height: root.half + root.gap + root.soundHeight

                HoverHandler {
                    id: lower

                    onPointChanged: root.typing = false
                    onHoveredChanged: root.settleList()
                }

                Shelf {
                    step: 2

                    CalendarWell {
                        width: root.half
                        height: root.half
                        compact: root.compact
                        picked: todo.due
                        onDayClicked: iso => todo.pick(iso)
                    }

                    TimerWell {
                        id: timer

                        x: root.half + root.gap
                        width: root.half
                        height: root.module
                        compact: root.compact
                        onReleaseFocus: root.host.focusKeys()
                        onNextField: todo.focusInput()
                    }

                    TodoWell {
                        id: todo

                        x: root.half + root.gap
                        y: root.module + root.gap
                        width: root.half
                        height: root.module
                        compact: root.compact
                        onReleaseFocus: root.host.focusKeys()
                    }
                }

                Shelf {
                    step: 3
                    y: root.half + root.gap

                    MediaWell {
                        width: root.half
                        height: root.module
                        visible: root.hasMedia
                        controls: root.controls
                        compact: root.compact
                    }

                    SoundWell {
                        x: root.hasMedia ? root.half + root.gap : 0
                        width: parent.width - x
                        height: root.soundHeight
                        controls: root.controls
                        compact: root.compact
                        flat: root.flatSound
                    }
                }
            }
        }
    }

    // one row of wells; the rows settle from above, one after the other
    component Shelf: Item {
        id: shelf

        required property int step
        property real arrived: 0

        width: parent?.width ?? 0
        opacity: arrived
        transform: Translate {
            y: -28 * (1 - shelf.arrived)
        }

        SequentialAnimation on arrived {
            running: root.opened

            PauseAnimation { duration: 35 * shelf.step }
            NumberAnimation { to: 1; duration: 240; easing.type: Easing.OutQuint }
        }
    }
}
