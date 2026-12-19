import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Notifications
import qs.bar
import qs.notifications
import qs.theme
import "timeline"
import "timeline/River.js" as River

// The panel's spine runs down from the bar and the popups hang on it. A popup's time drains along
// the spine below its node.
Item {
    id: root

    required property var host
    readonly property var g: River.metrics(host.screen?.width ?? 1920)
    readonly property real windowWidth: 530
    readonly property Item maskItem: stack
    readonly property int maxShown: 5

    Column {
        id: stack

        x: root.width - root.g.edge - root.g.spine - width
        y: 8
        width: 460
        spacing: 10

        move: Transition {
            NumberAnimation { property: "y"; duration: Theme.animNormal; easing.type: Easing.OutQuint }
        }

        Repeater {
            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: Item {
                id: slot

                required property var modelData
                required property int index
                readonly property bool low: modelData.urgency === NotificationUrgency.Low
                readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                readonly property bool lowest: index === Math.min(root.maxShown, Notifs.popups.length) - 1
                readonly property string level: critical ? "critical" : low ? "low" : "normal"
                readonly property real nodeY: low ? height / 2 : card.item?.headY ?? 0
                // how far the node still has to fall from the bar, and how far the card is out of it
                property real fall: 1
                property real unfold: 0

                visible: index < root.maxShown
                width: stack.width
                height: card.implicitHeight

                SequentialAnimation {
                    running: true

                    NumberAnimation { target: slot; property: "fall"; to: 0; duration: 160; easing.type: Easing.OutQuint }
                    NumberAnimation { target: slot; property: "unfold"; to: 1; duration: 240; easing.type: Easing.OutQuint }
                }

                SequentialAnimation {
                    running: life.leaving

                    NumberAnimation { target: slot; property: "unfold"; to: 0; duration: 160; easing.type: Easing.InCubic }
                    NumberAnimation { target: slot; property: "fall"; to: 1; duration: 120; easing.type: Easing.InCubic }
                }

                ToastLife {
                    id: life

                    notification: slot.modelData
                    hovered: card.item?.hovered ?? false
                    leaveMs: 290
                }

                Item {
                    id: spine

                    readonly property real start: -(slot.index === 0 ? stack.y : stack.spacing)

                    x: slot.width + root.g.spine / 2

                    Rectangle {
                        x: -4
                        y: spine.start
                        width: 8
                        height: slot.height - y
                        bottomLeftRadius: slot.lowest ? 4 : 0
                        bottomRightRadius: slot.lowest ? 4 : 0
                        color: Qt.alpha(Base16.base01, 0.85 * (1 - slot.fall))
                    }

                    Rectangle {
                        x: -1
                        y: spine.start
                        width: 2
                        height: slot.nodeY - y
                        color: Theme.overlay0
                        opacity: 1 - slot.fall
                    }

                    Rectangle {
                        x: -2
                        y: slot.nodeY
                        visible: life.timeoutMs > 0
                        width: 4
                        height: life.remaining * (slot.height - slot.nodeY - 2)
                        radius: 2
                        color: Theme.accClock
                        opacity: 1 - slot.fall
                    }

                    Rectangle {
                        x: -10
                        y: slot.nodeY - 10 - slot.fall * (slot.y + stack.y + slot.nodeY)
                        width: 20
                        height: 20
                        radius: 10
                        color: Base16.base01

                        Rectangle {
                            anchors.centerIn: parent
                            width: slot.critical ? 11 : 12
                            height: width
                            radius: slot.critical ? 1 : 6
                            rotation: slot.critical ? 45 : 0
                            antialiasing: true
                            color: slot.critical ? Theme.stCritical : slot.low ? "transparent" : Theme.fg
                            border.width: slot.low ? 2 : 0
                            border.color: Base16.subtext0
                        }
                    }
                }

                RectangularShadow {
                    anchors.fill: folding
                    opacity: slot.unfold
                    radius: 12
                    offset.y: 6
                    blur: 22
                    color: Qt.alpha(Theme.light ? Theme.fg : "black", Theme.light ? 0.2 : 0.35)
                }

                Item {
                    id: folding

                    anchors.right: parent.right
                    width: slot.width * slot.unfold
                    height: slot.height
                    clip: slot.unfold < 1

                    Loader {
                        id: card

                        anchors.right: parent.right
                        width: slot.width
                        sourceComponent: slot.low ? lineComponent : cardComponent
                    }
                }

                Component {
                    id: lineComponent

                    NoteLine {
                        implicitHeight: 38
                        g: root.g
                        items: [slot.modelData]
                        fill: Qt.alpha(Base16.base00, 0.95)
                        onActivated: action => Notifs.activate(slot.modelData, action)
                        onDismissed: life.leave(true)
                    }
                }

                Component {
                    id: cardComponent

                    NoteCard {
                        g: root.g
                        items: [slot.modelData]
                        times: [Qt.formatTime(new Date(Notifs.arrivals[slot.modelData.id] ?? Date.now()), "HH:mm")]
                        level: slot.level
                        popup: true
                        lines: 4
                        fill: Qt.alpha(Base16.base00, 0.95)
                        onActivated: action => Notifs.activate(slot.modelData, action)
                        onDismissed: life.leave(true)
                    }
                }
            }
        }

        Rectangle {
            anchors.right: parent.right
            visible: Notifs.popups.length > root.maxShown
            width: more.implicitWidth + 24
            height: 30
            radius: 8
            color: Qt.alpha(Base16.base00, 0.95)

            Txt {
                id: more

                anchors.centerIn: parent
                text: `${Notifs.popups.length - root.maxShown} more`
                font.pixelSize: root.g.label
                color: Base16.subtext0
            }
        }
    }
}
