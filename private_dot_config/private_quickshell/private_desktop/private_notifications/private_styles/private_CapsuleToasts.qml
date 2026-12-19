import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Notifications
import qs.bar
import qs.notifications
import qs.theme
import "capsule"
import "../Notify.js" as Notify

// small capsules in the control capsule's place: the rim counts down, buttons sit in a tray below,
// and an expired toast folds into its lens and rises to the bell
Item {
    id: root

    required property var host
    readonly property bool compact: host.screen.width < 3000
    readonly property var m: compact
        ? { width: 480, height: 72, top: 14, right: 20, inset: 20, name: 16, body: 14 }
        : { width: 600, height: 80, top: 20, right: 24, inset: 24, name: 18, body: 15 }
    readonly property int limit: 5
    // room for the halo and the shadow
    readonly property real windowWidth: m.width + m.right + 50
    // the lens rises into the bar
    readonly property bool overBar: true
    readonly property Item maskItem: stack
    property Region blurRegion: Region {
        regions: {
            const parts = [];
            for (let i = 0; i < toasts.count; i++) parts.push(...(toasts.itemAt(i)?.glass ?? []));
            return parts;
        }
    }

    Column {
        id: stack

        x: root.width - root.m.right - width
        y: Theme.railMarginTop + Theme.railHeight + root.m.top
        width: root.m.width
        spacing: 12

        move: Transition {
            NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
        }

        Repeater {
            id: toasts

            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: Item {
                id: toast

                required property var modelData
                required property int index
                readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
                readonly property var buttons: Notifs.buttonsOf(modelData)
                readonly property bool rises: life.leaving && !life.closes && !(modelData?.transient ?? false)
                readonly property list<Region> glass: opacity > 0.5 && rise === 0 ? [pill.region, tray.region] : []
                property real fold: life.leaving ? 1 : 0
                property real rise: 0
                property real arrive: 0

                width: stack.width
                height: root.m.height + (buttons.length > 0 ? 46 : 0)
                // the rest counts down unseen
                visible: index < root.limit
                opacity: Math.min(1, Math.max(0, arrive)) * (life.leaving && !rises ? 1 - fold : 1)
                Component.onCompleted: arrive = 1
                onRisesChanged: if (rises) rising.start()

                Behavior on arrive {
                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }

                Behavior on fold {
                    NumberAnimation { duration: 160; easing.type: Easing.InCubic }
                }

                SequentialAnimation {
                    id: rising

                    PauseAnimation { duration: 170 }
                    NumberAnimation { target: toast; property: "rise"; to: 1; duration: 240; easing.type: Easing.InCubic }
                }

                ToastLife {
                    id: life

                    notification: toast.modelData
                    hovered: hover.hovered
                    leaveMs: 420
                }

                HoverHandler {
                    id: hover
                }

                GlassPiece {
                    id: tray

                    x: root.m.inset
                    y: root.m.height - 4 - 20 * toast.fold
                    width: parent.width - 2 * root.m.inset
                    height: 50
                    visible: toast.buttons.length > 0 && toast.fold < 0.5
                    opacity: 1 - 2 * toast.fold
                    radius: 24
                    hanging: true
                    origin: pill.origin

                    ButtonLine {
                        anchors {
                            right: parent.right
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        buttons: toast.buttons
                        room: tray.width - 16
                        onPicked: action => Notifs.activate(toast.modelData, action)
                    }
                }

                GlassPiece {
                    id: pill

                    // the bell is a little left of the clock
                    readonly property real bellX: toast.width + root.m.right - 160 - height / 2

                    x: bellX * toast.fold
                    y: -24 * (1 - toast.arrive)
                    width: toast.width + (height - toast.width) * toast.fold
                    height: root.m.height
                    visible: toast.rise < 1
                    opacity: 1 - toast.rise
                    origin: Qt.point(stack.x + toast.x, stack.y + toast.y)
                    casts: !tray.visible
                    ring: toast.critical ? Theme.stCritical : "transparent"
                    hoverable: true
                    clipped: true
                    onClicked: Notifs.activate(toast.modelData, null)
                    transform: [
                        Scale {
                            origin.x: pill.width / 2
                            origin.y: pill.height / 2
                            xScale: 1 - 0.6 * toast.rise
                            yScale: xScale
                        },
                        Translate {
                            y: -toast.rise * (stack.y + toast.y + pill.height / 2 - Theme.railMarginTop - Theme.railHeight / 2)
                        }
                    ]

                    Rectangle {
                        id: lens

                        x: 10
                        y: 10
                        width: parent.height - 20
                        height: width
                        radius: width / 2
                        color: Qt.alpha(toast.critical ? Theme.stCritical : Theme.accClock, 0.18)

                        SenderIcon {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.6)
                            height: width
                            notification: toast.modelData
                        }

                        CountBadge {
                            text: toast.critical ? "!" : ""
                            critical: true
                        }
                    }

                    Item {
                        x: pill.height + 6
                        width: toast.width - x - 24
                        height: parent.height
                        opacity: 1 - 2 * toast.fold

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width

                            Item {
                                width: parent.width
                                height: title.implicitHeight

                                Label {
                                    id: title

                                    width: meta.x - 12
                                    text: toast.modelData?.summary || toast.modelData?.appName || ""
                                    elide: Text.ElideRight
                                    font.pixelSize: root.m.name
                                    font.weight: Font.DemiBold
                                }

                                Row {
                                    id: meta

                                    anchors {
                                        right: parent.right
                                        rightMargin: close.shown ? 40 : 0
                                    }
                                    height: parent.height
                                    spacing: 10

                                    Behavior on anchors.rightMargin {
                                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }

                                    CriticalTag {
                                        height: parent.height
                                        visible: toast.critical
                                        size: 12
                                        color: Theme.matchOnDark
                                    }

                                    Mono {
                                        width: Math.min(implicitWidth, 150)
                                        height: parent.height
                                        visible: text !== title.text
                                        text: toast.modelData?.appName ?? ""
                                        elide: Text.ElideRight
                                        font.pixelSize: 12
                                        color: Base16.subtext0
                                    }

                                    Mono {
                                        height: parent.height
                                        text: Notifs.ageOf(toast.modelData)
                                        font.pixelSize: 12
                                        color: Base16.subtext0
                                    }
                                }
                            }

                            Label {
                                width: parent.width - (close.shown ? 40 : 0)
                                visible: text !== ""
                                text: Notify.sanitizeBody(toast.modelData?.body ?? "")
                                textFormat: Text.StyledText
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.pixelSize: root.m.body
                                color: Base16.subtext0
                            }
                        }

                        RoundKey {
                            id: close

                            readonly property bool shown: toast.critical || hover.hovered

                            anchors {
                                right: parent.right
                                rightMargin: -4
                                verticalCenter: parent.verticalCenter
                            }
                            size: 34
                            opacity: shown ? 1 : 0
                            glyph: "\u{F0156}"
                            glyphSize: 17
                            onClicked: life.leave(true)
                        }
                    }

                    // the countdown: a track all around and what is left of the time on it
                    Shape {
                        anchors.fill: parent
                        visible: life.timeoutMs > 0 && !life.leaving
                        preferredRendererType: Shape.CurveRenderer

                        Rim {
                            strokeColor: Qt.alpha(Base16.base05, 0.2)
                        }

                        Rim {
                            strokeColor: Theme.accClock
                            trim.start: 1 - life.remaining
                        }
                    }
                }

                component Rim: ShapePath {
                    strokeWidth: 4
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap

                    PathRectangle {
                        x: 2
                        y: 2
                        width: toast.width - 4
                        height: root.m.height - 4
                        radius: height / 2
                    }
                }
            }
        }

        Rectangle {
            readonly property int more: Notifs.popups.length - root.limit

            anchors.right: parent.right
            visible: more > 0
            width: moreText.implicitWidth + 30
            height: 32
            radius: 16
            color: Qt.alpha(Base16.base00, 0.86)
            border.width: 1
            border.color: Qt.alpha(Base16.base05, 0.12)

            Mono {
                id: moreText

                anchors.centerIn: parent
                text: `${parent.more} more`
                font.pixelSize: 12
            }
        }
    }
}
