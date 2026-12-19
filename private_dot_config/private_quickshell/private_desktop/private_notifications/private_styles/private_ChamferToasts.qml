import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../Notify.js" as Notify
import "chamfer"

// Toasts drop out of the bell plate as the panel's head does: each hangs on two wires from the plate above it,
// the newest first. The countdown is a step meter running down; a critical one has none and a red outline.
Item {
    id: root

    required property var host
    readonly property bool centered: true
    readonly property bool overBar: true
    readonly property Item maskItem: hanging
    // the window is centred, so it reaches as far to each side as the column does to the further one
    readonly property real windowWidth: Math.ceil(2 * drop.k * Math.max(drop.mid - drop.colX, drop.colX + drop.colWidth - drop.mid) + 60)

    readonly property Drop drop: Drop {
        screen: root.host.screen
    }
    readonly property real k: drop.k
    readonly property real colWidth: drop.colWidth
    readonly property real hangerGap: 22

    // critical first, then the newest
    readonly property var shown: {
        const critical = n => n.urgency === NotificationUrgency.Critical;
        return Notifs.popups.filter(critical).concat(Notifs.popups.filter(n => !critical(n))).slice(0, 3);
    }

    component Small: Text {
        color: Look.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: 600
        font.letterSpacing: 1.5
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }

    Item {
        id: stage

        // the column's place across the screen, moved into this narrower window
        readonly property real colX: root.drop.colX - (root.drop.stageWidth - width) / 2

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        // everything below the bar's foot; a toast slides out from under the bell plate
        Item {
            id: hanging

            x: stage.colX - 10
            y: root.drop.barFoot
            width: root.colWidth + 20
            height: column.height + 16
            clip: true

            Column {
                id: column

                x: 10
                width: root.colWidth

                Repeater {
                    id: repeater

                    model: ScriptModel {
                        values: root.shown
                    }

                    delegate: Item {
                        id: toast

                        required property var modelData
                        readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                        readonly property var buttons: Notifs.buttonsOf(modelData)
                        readonly property string image: Notifs.imageOf(modelData)
                        property real grow: 0
                        property real drain: 1

                        width: column.width
                        height: (root.hangerGap + plate.height) * grow
                        Component.onCompleted: grow = 1

                        Behavior on grow {
                            NumberAnimation {
                                duration: toast.life.leaving || toast.drain <= 0 ? 300 : 460
                                easing.type: toast.life.leaving || toast.drain <= 0 ? Easing.InCubic : Easing.OutCubic
                            }
                        }

                        readonly property ToastLife life: ToastLife {
                            notification: toast.modelData
                            hovered: hover.hovered
                            leaveMs: 300
                            onLeavingChanged: if (leaving) toast.grow = 0
                        }

                        // the visible countdown, on the frame clock; it ends the toast the way the life's timer does
                        NumberAnimation on drain {
                            running: toast.life.timeoutMs > 0 && !toast.life.leaving && !hover.hovered
                            from: 1
                            to: 0
                            duration: toast.life.timeoutMs
                        }

                        onDrainChanged: if (drain <= 0) life.leave(false)

                        HoverHandler {
                            id: hover
                        }

                        Repeater {
                            model: root.drop.hangers

                            delegate: Wire {
                                required property real modelData

                                anchors.fill: parent
                                points: [[modelData, 1], [modelData, plate.y + 2]]
                            }
                        }

                        Item {
                            id: plate

                            y: toast.height - height
                            width: parent.width
                            height: content.implicitHeight + 28

                            Shadow {
                                anchors.fill: parent
                            }

                            Outline {
                                id: shape

                                anchors.fill: parent
                                stroke: toast.critical ? Look.critical : Look.hairline
                            }

                            Edges {
                                anchors.fill: parent
                                shape: shape
                                lit: toast.critical
                                color: toast.critical ? Look.critical : Look.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: Notifs.activate(toast.modelData, null)
                            }

                            ColumnLayout {
                                id: content

                                x: 18
                                y: 14
                                width: parent.width - 34
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    IconImage {
                                        implicitSize: 18
                                        visible: source != ""
                                        source: Notifs.iconOf(toast.modelData) || toast.image
                                    }

                                    Small {
                                        text: (toast.modelData.appName ?? "").toUpperCase()
                                        color: toast.critical ? Look.critical : Look.soft
                                    }

                                    Small {
                                        text: Notifs.ageOf(toast.modelData).toUpperCase()
                                        font.letterSpacing: 0.5
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    Tag {
                                        visible: toast.critical
                                        text: "CRITICAL"
                                        ink: Theme.onAccent
                                        fill: Look.critical
                                        stroke: Look.critical
                                    }

                                    Meter {
                                        Layout.preferredWidth: 96
                                        visible: !toast.critical && toast.life.timeoutMs > 0
                                        enabled: false
                                        value: toast.drain
                                    }

                                    Key {
                                        size: 26
                                        glyph: "\u{F0156}"
                                        glyphSize: 13
                                        onClicked: toast.life.leave(true)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14

                                    Picture {
                                        Layout.preferredWidth: 56
                                        Layout.preferredHeight: 56
                                        Layout.alignment: Qt.AlignTop
                                        visible: toast.image !== ""
                                        source: toast.image
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        Word {
                                            Layout.fillWidth: true
                                            text: toast.modelData.summary ?? ""
                                            font.pixelSize: 18
                                            font.weight: 640
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: Notify.sanitizeBody(toast.modelData.body ?? "")
                                            textFormat: Text.StyledText
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 3
                                            elide: Text.ElideRight
                                            color: Look.soft
                                            font.family: "Archivo"
                                            font.pixelSize: 14
                                            font.weight: 450
                                        }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    visible: toast.buttons.length > 0
                                    spacing: 6

                                    Repeater {
                                        model: toast.buttons

                                        delegate: Key {
                                            required property var modelData

                                            size: 30
                                            label: modelData.text
                                            onClicked: Notifs.activate(toast.modelData, modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // more than fit: the rest wait in the panel
        Small {
            x: hanging.x + 10
            y: hanging.y + hanging.height
            visible: Notifs.popups.length > root.shown.length
            text: `+${Notifs.popups.length - root.shown.length} MORE`
        }
    }
}
