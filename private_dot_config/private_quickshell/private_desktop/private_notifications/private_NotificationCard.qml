import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.bar
import qs.theme
import "Notify.js" as Notify

Item {
    id: root

    required property var notification
    // earlier messages of the same sender, newest first; their bodies stack under the newest
    property var older: []
    property bool selected: false
    property int bodyLines: 10
    property real remaining: -1
    property real slide: 0
    property real dragOffset: 0
    property bool dragging: false
    readonly property bool hovered: hover.hovered
    readonly property string image: Notifs.imageOf(notification)
    readonly property string appIcon: Notifs.iconOf(notification)
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
    // low urgency takes a single quiet line
    readonly property bool compact: notification?.urgency === NotificationUrgency.Low && buttons.length === 0 && remaining < 0
    readonly property var buttons: Notifs.buttonsOf(notification)
    readonly property real iconSize: compact ? 24 : 56
    readonly property color urgencyColor: critical ? Theme.stCritical
        : notification?.urgency === NotificationUrgency.Low ? Theme.overlay0
        : Theme.accClock

    signal closeRequested
    signal activated(var action)

    implicitHeight: content.implicitHeight + (compact ? 14 : 24) + body.depth

    HoverHandler {
        id: hover
    }

    Plastic {
        id: body

        x: root.slide + root.dragOffset
        width: parent.width
        height: parent.height
        color: root.selected ? Qt.tint(Base16.base01, Qt.alpha(Theme.accClock, 0.16)) : Base16.base01
        radius: 14
        depth: 3

        Behavior on x {
            enabled: !root.dragging
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }

        MouseArea {
            property real startX: 0
            property bool moved: false

            anchors.fill: parent
            onPressed: event => {
                startX = mapToItem(null, event.x, 0).x;
                moved = false;
                root.dragging = true;
            }
            onPositionChanged: event => {
                const offset = mapToItem(null, event.x, 0).x - startX;
                if (Math.abs(offset) > 6) moved = true;
                root.dragOffset = Math.max(0, offset);
            }
            onReleased: {
                root.dragging = false;
                if (root.dragOffset > root.width * 0.3) root.closeRequested();
                else root.dragOffset = 0;
                if (!moved) root.activated(null);
            }
        }

        Rectangle {
            x: 5
            y: root.compact ? 7 : 10
            width: 3
            height: parent.height - 2 * y
            radius: 1.5
            color: root.urgencyColor
        }

        Rectangle {
            anchors {
                fill: parent
                margins: -1
            }
            visible: root.selected
            radius: 14
            color: "transparent"
            border.width: 2
            border.color: Theme.accClock
        }

        ColumnLayout {
            id: content

            x: 16
            y: root.compact ? 7 : 12
            width: parent.width - 16 - 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item {
                    visible: root.image !== "" || root.appIcon !== ""
                    Layout.preferredWidth: root.iconSize
                    Layout.preferredHeight: root.iconSize
                    Layout.alignment: Qt.AlignTop

                    ClippingRectangle {
                        anchors.fill: parent
                        visible: root.image !== ""
                        radius: 10
                        color: "transparent"

                        Image {
                            anchors.fill: parent
                            source: root.image
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: !String(source).startsWith("image://")
                        }
                    }

                    IconImage {
                        anchors.fill: parent
                        visible: root.image === ""
                        source: root.appIcon
                    }

                    IconImage {
                        anchors {
                            right: parent.right
                            bottom: parent.bottom
                            margins: -4
                        }
                        visible: !root.compact && root.image !== "" && root.appIcon !== ""
                        implicitSize: 24
                        source: root.appIcon
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Txt {
                            Layout.fillWidth: !root.compact
                            Layout.maximumWidth: root.compact ? root.width * 0.5 : Number.POSITIVE_INFINITY
                            text: root.notification?.summary ?? ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: root.compact ? 13 : 15
                            font.weight: root.compact ? Font.Medium : Font.DemiBold
                            color: root.compact ? Theme.subtext1 : Theme.fg
                        }

                        Txt {
                            Layout.fillWidth: true
                            visible: root.compact
                            text: (root.notification?.body ?? "").replace(/\s+/g, " ")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            font.weight: Font.Normal
                            color: Theme.overlay0
                        }

                        Txt {
                            visible: root.critical
                            text: "\u{F0026} Critical"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: Theme.stCritical
                        }

                        Txt {
                            text: Notifs.ageOf(root.notification)
                            font.pixelSize: 12
                            color: Theme.overlay0
                        }

                        // always there, so a single notification can go without a swipe
                        Keycap {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            radius: 11
                            depth: 2
                            glyph: "\u{F0156}"
                            glyphSize: 12
                            opacity: root.hovered ? 1 : 0.7
                            onClicked: root.closeRequested()
                        }
                    }

                    Txt {
                        Layout.fillWidth: true
                        visible: !root.compact && text !== ""
                        text: Notify.sanitizeBody(root.notification?.body ?? "")
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: root.bodyLines
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        font.weight: Font.Normal
                        color: Theme.subtext1
                    }

                    Repeater {
                        model: root.compact ? [] : root.older.slice(0, 4)

                        delegate: Txt {
                            required property var modelData

                            Layout.fillWidth: true
                            text: Notify.sanitizeBody(modelData?.body ?? "")
                            textFormat: Text.StyledText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            font.weight: Font.Normal
                            color: Qt.alpha(Theme.subtext1, 0.7)
                        }
                    }

                    Txt {
                        visible: !root.compact && root.older.length > 4
                        text: `${root.older.length - 4} more`
                        font.pixelSize: 12
                        color: Theme.overlay0
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                visible: root.buttons.length > 0
                spacing: 6

                Repeater {
                    model: root.buttons

                    delegate: Keycap {
                        required property var modelData

                        height: 32
                        radius: 9
                        depth: 3
                        label: modelData.text
                        onClicked: root.activated(modelData)
                    }
                }
            }
        }

        Rectangle {
            anchors {
                left: parent.left
                bottom: parent.bottom
                leftMargin: 14
                bottomMargin: 2
            }
            visible: root.remaining >= 0
            width: Math.max(0, (parent.width - 28) * root.remaining)
            height: 2
            radius: 1
            color: root.urgencyColor
            opacity: 0.8
        }
    }
}
