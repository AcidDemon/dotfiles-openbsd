import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "dayboard"
import "../Notify.js" as Notify

// The board's cards, small, under the bar's right end.
Item {
    id: root

    required property var host
    readonly property bool big: (host.screen?.width ?? 0) >= 3400
    readonly property int most: 5
    readonly property real windowWidth: stack.width + 16 + 60
    readonly property Item maskItem: stack
    readonly property Region blurRegion: ui.blur

    Look {
        id: ui

        k: root.big ? 1 : 0.88
    }

    Column {
        id: stack

        anchors {
            right: parent.right
            rightMargin: 16
        }
        y: 14
        width: ui.whole(480)
        spacing: 14 * ui.k
        onHeightChanged: ui.settle()

        move: Transition {
            NumberAnimation { property: "y"; duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: Toast {
                look: ui
                // what is pushed off still counts down, so it does not pop up again long after
                visible: index < root.most
                width: stack.width
            }
        }

        Tag {
            visible: Notifs.popups.length > root.most
            look: ui
            title: `${Notifs.popups.length - root.most} more`
        }
    }

    component Toast: Item {
        id: toast

        required property var modelData
        required property int index
        property var look
        readonly property var note: modelData
        readonly property real k: look.k
        readonly property bool critical: note?.urgency === NotificationUrgency.Critical
        readonly property var buttons: Notifs.buttonsOf(note)
        // low urgency is one quiet line
        readonly property bool quiet: note?.urgency === NotificationUrgency.Low && buttons.length === 0
        readonly property string image: look.pictureOf(note)
        readonly property color onHead: critical ? look.onCritical : look.soft
        readonly property real pad: look.whole(20)
        property real intro: 0
        property real gone: life.leaving ? 1 : 0

        implicitHeight: quiet ? 52 * k : head.height + body.implicitHeight + 30 * k
        height: implicitHeight
        opacity: intro * (1 - gone)
        scale: 0.96 + 0.04 * intro - 0.06 * gone
        transform: Translate {
            y: -14 * (1 - toast.intro)
        }

        Behavior on gone {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        NumberAnimation on intro {
            running: toast.visible
            from: 0
            to: 1
            duration: 240
            easing.type: Easing.OutCubic
        }

        ToastLife {
            id: life

            notification: toast.note
            hovered: hover.hovered
            leaveMs: 170
        }

        HoverHandler {
            id: hover
        }

        Glass {
            id: face

            look: toast.look
            anchors.fill: parent
            blurred: toast.opacity > 0.5
            shadow: 0.8
            border.color: Qt.alpha(Theme.fg, hover.hovered ? 0.26 : 0.12)
            onClicked: Notifs.activate(toast.note, null)
        }

        Rectangle {
            id: head

            width: parent.width
            height: toast.quiet ? parent.height : (toast.critical ? 52 : 50) * toast.k
            topLeftRadius: face.radius
            topRightRadius: face.radius
            color: toast.critical ? Theme.stCritical : "transparent"

            Row {
                id: who

                x: toast.pad
                height: parent.height
                spacing: 11 * toast.k

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: toast.critical
                    text: "\u{F0026}"
                    size: 25 * toast.k
                    color: toast.onHead
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: toast.critical
                    text: "Critical"
                    font.pixelSize: toast.look.px(17)
                    font.weight: Font.ExtraBold
                    color: toast.onHead
                }

                AppIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !toast.critical
                    implicitSize: 24 * toast.k
                    look: toast.look
                    note: toast.note
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 190 * toast.k)
                    text: (toast.quiet && toast.note?.summary) || (toast.note?.appName ?? "")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: toast.look.px(15)
                    color: toast.quiet ? Theme.fg : toast.onHead
                }
            }

            Txt {
                anchors {
                    left: who.right
                    leftMargin: 11 * toast.k
                    right: age.left
                    rightMargin: 11 * toast.k
                    verticalCenter: parent.verticalCenter
                }
                visible: toast.quiet
                text: Notify.sanitizeBody(toast.note?.body).replace(/<br>/g, " ")
                textFormat: Text.StyledText
                maximumLineCount: 1
                elide: Text.ElideRight
                font.pixelSize: toast.look.px(15)
                font.weight: Font.Normal
                color: toast.look.soft
            }

            Txt {
                id: age

                anchors {
                    right: close.left
                    rightMargin: 10 * toast.k
                    verticalCenter: parent.verticalCenter
                }
                text: hover.hovered && life.timeoutMs > 0 ? "paused" : Notifs.ageOf(toast.note)
                font.pixelSize: toast.look.px(15)
                font.weight: Font.Normal
                color: toast.onHead
            }

            Rectangle {
                id: close

                anchors {
                    right: parent.right
                    rightMargin: 12 * toast.k
                    verticalCenter: parent.verticalCenter
                }
                width: 30 * toast.k
                height: width
                radius: 10 * toast.k
                color: Qt.alpha(toast.critical ? toast.onHead : Theme.fg, closeMouse.containsMouse ? 0.24 : 0.08)

                Glyph {
                    anchors.centerIn: parent
                    text: "\u{F0156}"
                    size: 16 * toast.k
                    color: toast.critical ? toast.onHead : Theme.fg
                }

                MouseArea {
                    id: closeMouse

                    anchors {
                        fill: parent
                        margins: -8 * toast.k
                    }
                    hoverEnabled: true
                    onClicked: life.leave(true)
                }
            }
        }

        Column {
            id: body

            x: toast.pad
            y: head.height + (toast.critical ? 12 : 2) * toast.k
            width: parent.width - 2 * x
            visible: !toast.quiet
            spacing: 12 * toast.k

            Row {
                width: parent.width
                spacing: 14 * toast.k

                ClippingRectangle {
                    id: picture

                    visible: toast.image !== ""
                    width: 60 * toast.k
                    height: width
                    radius: 14 * toast.k
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: toast.image
                        sourceSize: Qt.size(120, 120)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: !String(source).startsWith("image://")
                    }
                }

                Column {
                    width: parent.width - (picture.visible ? picture.width + parent.spacing : 0)
                    spacing: 4 * toast.k

                    Txt {
                        width: parent.width
                        visible: text !== ""
                        text: toast.note?.summary ?? ""
                        textFormat: Text.PlainText
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        font.pixelSize: 23 * toast.k
                        font.weight: Font.Light
                        color: toast.look.ink
                    }

                    Txt {
                        width: parent.width
                        visible: text !== ""
                        text: Notify.sanitizeBody(toast.note?.body)
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.pixelSize: toast.look.px(17)
                        font.weight: Font.Normal
                        color: toast.critical ? toast.look.ink : toast.look.soft
                    }
                }
            }

            Flow {
                width: parent.width
                visible: toast.buttons.length > 0
                spacing: 10 * toast.k

                Repeater {
                    model: toast.buttons

                    delegate: Key {
                        required property var modelData

                        look: toast.look
                        size: 38
                        maxWidth: body.width
                        label: modelData.text
                        onClicked: Notifs.activate(toast.note, modelData)
                    }
                }
            }
        }

        // a critical one carries no line and waits
        Rectangle {
            x: 22 * toast.k
            y: parent.height - height
            visible: life.timeoutMs > 0
            width: (parent.width - 2 * x) * life.remaining
            height: 3
            radius: 1.5
            color: hover.hovered ? Qt.alpha(Theme.fg, 0.55) : Theme.accClock
        }
    }
}
