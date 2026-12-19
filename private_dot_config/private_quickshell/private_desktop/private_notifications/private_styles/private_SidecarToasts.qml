import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../Notify.js" as Notify
import "sidecar"

// Tabs of the sheet pulled out of the right edge: a strip of the rail with the app's icon and the text in
// the list's colour. The spine between them drains while the toast has time left.
Item {
    id: root

    required property var host
    readonly property Item maskItem: stack
    readonly property bool compact: (host.screen?.width ?? 1920) < 3000
    readonly property real windowWidth: tabWidth + room
    readonly property real stripWidth: compact ? 64 : 88
    readonly property real tabWidth: stripWidth + (compact ? 372 : 424)
    // for the shadow
    readonly property real room: 60
    readonly property real gap: 12
    readonly property int full: 5
    // the sheet's tones
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02

    Column {
        id: stack

        x: root.room
        y: 12
        width: root.tabWidth
        move: Transition {
            NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
        }

        Repeater {
            id: tabs

            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: Item {
                id: toast

                required property var modelData
                required property int index
                // further ones wait at the end of the stack and keep their time
                readonly property bool waiting: index >= root.full
                readonly property bool critical: life.timeoutMs === 0
                readonly property var buttons: Notifs.buttonsOf(modelData)
                property bool out: false

                width: root.tabWidth
                height: waiting ? 0 : tab.height + root.gap
                visible: !waiting

                Component.onCompleted: out = true

                ToastLife {
                    id: life

                    notification: toast.modelData
                    hovered: hover.hovered || toast.waiting
                    leaveMs: 190
                }

                Item {
                    id: tab

                    width: parent.width
                    height: Math.max(root.compact ? 78 : 88, texts.implicitHeight + (root.compact ? 32 : 38))

                    // never past the edge it hangs on
                    transform: Translate {
                        x: toast.out && !life.leaving ? 0 : root.tabWidth + root.room

                        Behavior on x {
                            id: sliding

                            NumberAnimation {
                                duration: sliding.targetValue > 0 ? 180 : 260
                                easing.type: sliding.targetValue > 0 ? Easing.InCubic : Easing.OutQuint
                            }
                        }
                    }

                    HoverHandler {
                        id: hover
                    }

                    RectangularShadow {
                        width: parent.width + 40
                        height: parent.height
                        radius: 16
                        blur: 36
                        offset: Qt.vector2d(-4, 5)
                        color: Qt.alpha(Theme.crust, Theme.light ? 0.4 : 0.5)
                    }

                    Rectangle {
                        width: parent.width - root.stripWidth
                        height: parent.height
                        topLeftRadius: 16
                        bottomLeftRadius: 16
                        color: bodyMouse.containsMouse ? Qt.tint(root.listBg, Qt.alpha(Theme.fg, 0.03)) : root.listBg

                        MouseArea {
                            id: bodyMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: event => event.button === Qt.MiddleButton ? life.leave(true) : Notifs.activate(toast.modelData, null)
                        }

                        Column {
                            id: texts

                            x: root.compact ? 20 : 26
                            y: root.compact ? 15 : 18
                            width: parent.width - x - (root.compact ? 20 : 26)
                            spacing: 5

                            Item {
                                width: parent.width
                                height: summary.implicitHeight

                                Glyph {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: toast.critical
                                    text: "\u{F0026}"
                                    size: 17
                                    color: Theme.stCritical
                                }

                                Txt {
                                    id: summary

                                    x: toast.critical ? 26 : 0
                                    width: from.x - x - 14
                                    text: (toast.modelData?.summary || toast.modelData?.appName || "").replace(/\s+/g, " ").trim()
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.pixelSize: root.compact ? 15.5 : 17
                                    font.weight: Font.DemiBold
                                }

                                Txt {
                                    id: from

                                    anchors {
                                        right: parent.right
                                        baseline: summary.baseline
                                    }
                                    width: Math.min(implicitWidth, parent.width * 0.45)
                                    text: toast.critical ? "Critical" : toast.modelData?.appName ?? ""
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.pixelSize: 13
                                    font.weight: toast.critical ? Font.Bold : Font.Normal
                                    color: toast.critical ? Theme.stCritical : Theme.fgDim
                                }
                            }

                            Txt {
                                width: parent.width
                                visible: text !== ""
                                text: Notify.sanitizeBody(toast.modelData?.body ?? "")
                                textFormat: Text.StyledText
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                font.pixelSize: root.compact ? 14 : 15
                                font.weight: Font.Normal
                            }

                            Flow {
                                width: parent.width
                                topPadding: 7
                                visible: toast.buttons.length > 0
                                spacing: 8

                                Repeater {
                                    model: toast.buttons

                                    delegate: Rectangle {
                                        id: button

                                        required property var modelData
                                        required property int index
                                        readonly property color fill: index === 0 ? root.listBg : root.raised

                                        width: label.width + 32
                                        height: root.compact ? 34 : 36
                                        radius: 10
                                        color: buttonMouse.containsMouse ? Qt.tint(fill, Qt.alpha(Theme.fg, 0.1)) : fill
                                        border.width: index === 0 ? 2 : 0
                                        border.color: Theme.accClock

                                        Txt {
                                            id: label

                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, texts.width - 32)
                                            text: button.modelData.text
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            font.pixelSize: 14
                                            font.weight: button.index === 0 ? Font.DemiBold : Font.Normal
                                        }

                                        MouseArea {
                                            id: buttonMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: Notifs.activate(toast.modelData, button.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // the strip is also the key that dismisses
                    Rectangle {
                        id: strip

                        x: parent.width - width
                        width: root.stripWidth
                        height: parent.height
                        color: stripMouse.containsMouse ? Qt.tint(root.railBg, Qt.alpha(Theme.fg, 0.06)) : root.railBg

                        IconImage {
                            id: icon

                            anchors.centerIn: parent
                            implicitSize: root.compact ? 34 : 40
                            source: Notifs.iconOf(toast.modelData) || Notifs.imageOf(toast.modelData)
                            opacity: hover.hovered ? 0 : 1

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animFast }
                            }
                        }

                        Glyph {
                            anchors.centerIn: parent
                            text: hover.hovered ? "\u{F0156}" : "\u{F009A}"
                            size: 26
                            opacity: hover.hovered ? 1 : icon.source.toString() === "" ? 0.7 : 0
                        }

                        MouseArea {
                            id: stripMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: life.leave(true)
                        }
                    }

                    Rectangle {
                        x: strip.x - 4
                        y: 12
                        width: 4
                        height: parent.height - 24
                        radius: 2
                        color: Base16.base02

                        Rectangle {
                            y: parent.height - height
                            width: 4
                            height: parent.height * (toast.critical ? 1 : life.remaining)
                            radius: 2
                            color: toast.critical ? Theme.stCritical : Theme.accClock
                        }
                    }

                    Fillet {
                        x: parent.width - width
                        y: -height
                        size: toast.index === 0 ? root.gap : root.gap / 2
                        color: root.railBg
                    }

                    Fillet {
                        x: parent.width - width
                        y: parent.height
                        size: toast.index === Math.min(tabs.count, root.full) - 1 ? 18 : root.gap / 2
                        below: true
                        color: root.railBg
                    }
                }
            }
        }

        Rectangle {
            x: root.tabWidth - width
            visible: tabs.count > root.full
            width: more.implicitWidth + 40
            height: 36
            topLeftRadius: 12
            bottomLeftRadius: 12
            color: root.railBg

            Txt {
                id: more

                anchors.centerIn: parent
                text: `${tabs.count - root.full} more waiting`
                font.pixelSize: 13
            }
        }
    }
}
