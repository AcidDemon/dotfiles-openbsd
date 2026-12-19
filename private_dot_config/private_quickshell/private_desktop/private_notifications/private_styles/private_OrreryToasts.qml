import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.notifications
import qs.theme
import "../Notify.js" as Notify
import "orrery"
import "orrery/Dial.js" as Dial

// Beads on a string that hangs from the bar; each bead's ring drains while its toast lives.
Item {
    id: root

    required property var host
    readonly property Item maskItem: stack
    readonly property Item maskExtra: rest > 0 ? more : null
    readonly property real windowWidth: 530
    readonly property int most: 5
    readonly property int rest: Notifs.popups.length - most
    readonly property real plateW: 500

    Rectangle {
        x: root.width - 52 - 0.75
        width: 1.5
        height: stack.y
        color: Look.line
    }

    // hovering any of them holds every ring
    HoverHandler {
        id: hold
    }

    // the ones behind the counter run out too, or critical ones in front would keep them forever
    Repeater {
        model: ScriptModel {
            values: Notifs.popups.slice(root.most)
        }

        delegate: ToastLife {
            required property var modelData

            notification: modelData
            hovered: hold.hovered
        }
    }

    Column {
        id: stack

        x: root.width - 8 - width
        y: 14
        width: root.plateW

        Repeater {
            id: toasts

            model: ScriptModel {
                values: Notifs.popups.slice(0, root.most)
            }

            delegate: Item {
                id: toast

                required property var modelData
                required property int index
                readonly property bool critical: Notifs.timeoutOf(modelData) === 0
                readonly property var buttons: Notifs.buttonsOf(modelData)
                readonly property real full: Math.max(92, words.height + 26)
                // the bead drops down the string, then its plate unfolds to the left; leaving runs it backwards
                property real drop: 0
                property real unfold: 0

                function flat(text) {
                    return (text ?? "").replace(/\s+/g, " ");
                }

                width: root.plateW
                height: (full + 12) * drop

                Component.onCompleted: arrive.start()

                SequentialAnimation {
                    id: arrive

                    NumberAnimation { target: toast; property: "drop"; to: 1; duration: 160; easing.type: Easing.OutQuint }
                    NumberAnimation { target: toast; property: "unfold"; to: 1; duration: 200; easing.type: Easing.OutQuint }
                }

                SequentialAnimation {
                    running: life.leaving

                    ScriptAction { script: arrive.stop() }
                    NumberAnimation { target: toast; property: "unfold"; to: 0; duration: 130; easing.type: Easing.InCubic }
                    NumberAnimation { target: toast; property: "drop"; to: 0; duration: 120; easing.type: Easing.InCubic }
                }

                ToastLife {
                    id: life

                    notification: toast.modelData
                    hovered: hold.hovered
                    leaveMs: 260
                }

                HoverHandler {
                    id: hover
                }

                Plate {
                    id: plate

                    x: parent.width - width
                    width: 92 + (root.plateW - 92) * toast.unfold
                    height: 92 + (toast.full - 92) * toast.unfold
                    opacity: toast.drop
                    tail: 14 + 32 * (1 - toast.unfold)
                    nose: 46
                    bottomRightRadius: 46 - 30 * (toast.full > 92 ? toast.unfold : 0)
                    hot: hover.hovered && !toast.critical
                    border.color: toast.critical ? Qt.alpha(Theme.stCritical, 0.7) : hot ? Look.accent : Look.hairline

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => event.button === Qt.RightButton ? life.leave(true) : Notifs.activate(toast.modelData, null)
                    }
                }

                // the string runs on to the next bead
                Rectangle {
                    x: bead.x - 0.75
                    width: 1.5
                    height: toast.index < toasts.count - 1 || root.rest > 0 ? parent.height : Math.min(46, parent.height)
                    color: Look.line
                }

                Column {
                    id: words

                    x: 20
                    y: 13
                    width: root.plateW - 20 - 100
                    visible: opacity > 0
                    opacity: Dial.clamp01((toast.unfold - 0.7) / 0.3)

                    Item {
                        width: parent.width
                        height: 22

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: toast.critical
                                text: "\u{F0026}"
                                color: Theme.stCritical
                                font.family: Theme.iconFamily
                                font.pixelSize: 15
                            }

                            Name {
                                visible: toast.critical
                                text: "Critical"
                                color: Theme.stCritical
                                font.pixelSize: 14
                                wide: true
                            }

                            Name {
                                id: app

                                width: Math.min(implicitWidth, 190)
                                text: toast.flat(toast.modelData?.appName)
                                color: Look.dim
                                font.pixelSize: 14
                                wide: true
                            }

                            Mono {
                                anchors.baseline: app.baseline
                                text: Notifs.ageOf(toast.modelData).toLowerCase()
                                font.pixelSize: 13
                            }
                        }

                        Mono {
                            anchors {
                                right: close.left
                                rightMargin: 8
                                verticalCenter: parent.verticalCenter
                            }
                            visible: toast.critical
                            text: "stays"
                            font.pixelSize: 13
                        }

                        Round {
                            id: close

                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            visible: toast.critical || hover.hovered
                            size: 24
                            glyph: "\u{F0156}"
                            onClicked: life.leave(true)
                        }
                    }

                    Name {
                        width: parent.width
                        text: toast.flat(toast.modelData?.summary)
                        color: Look.strong
                        font.pixelSize: 18
                        font.weight: 620
                    }

                    Text {
                        topPadding: 1
                        width: parent.width
                        visible: text !== ""
                        text: Notify.sanitizeBody(toast.modelData?.body)
                        color: Base16.base05
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.hintingPreference: Font.PreferFullHinting
                        renderType: Text.NativeRendering
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    Flow {
                        topPadding: 11
                        width: parent.width
                        visible: toast.buttons.length > 0
                        spacing: 8

                        Repeater {
                            model: toast.buttons

                            delegate: Chip {
                                required property var modelData
                                required property int index

                                implicitHeight: 30
                                textSize: 14
                                primary: index === 0
                                text: toast.flat(modelData?.text)
                                onClicked: Notifs.activate(toast.modelData, modelData)
                            }
                        }
                    }
                }

                Item {
                    id: bead

                    x: root.plateW - 44
                    y: 46 - 60 * (1 - toast.drop)
                    opacity: toast.drop

                    Shape {
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: Base16.base00
                            strokeColor: Look.line
                            strokeWidth: 4

                            PathAngleArc {
                                radiusX: 33
                                radiusY: 33
                                startAngle: 0
                                sweepAngle: 360
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: toast.critical ? Theme.stCritical : life.remaining > 0 ? Look.accent : "transparent"
                            strokeWidth: 4
                            capStyle: ShapePath.RoundCap

                            PathAngleArc {
                                radiusX: 33
                                radiusY: 33
                                startAngle: -90
                                sweepAngle: 360 * (toast.critical ? 1 : life.remaining)
                            }
                        }
                    }

                    Repeater {
                        model: 12

                        delegate: Rectangle {
                            required property int index
                            readonly property bool major: index % 3 === 0
                            readonly property real r: 39 + width / 2

                            x: r * Math.cos(index * Math.PI / 6) - width / 2
                            y: r * Math.sin(index * Math.PI / 6) - height / 2
                            width: major ? 5 : 3
                            height: major ? 1.6 : 1
                            rotation: index * 30
                            antialiasing: true
                            color: Look.line
                        }
                    }

                    Disc {
                        x: -27
                        y: -27
                        size: 54
                        notification: toast.modelData
                        critical: toast.critical
                        color: Base16.base00
                        border.width: 0
                    }
                }
            }
        }
    }

    // beside the column, so the empty strip next to it stays click-through
    Rectangle {
        id: more

        x: stack.x + root.plateW - 44 - width / 2
        y: stack.y + stack.height
        visible: root.rest > 0
        width: 44
        height: 44
        radius: 22
        color: moreArea.containsMouse ? Qt.tint(Base16.base00, Qt.alpha(Look.accent, 0.2)) : Base16.base00
        border.width: 2
        border.color: moreArea.containsMouse ? Look.accent : Look.line

        Mono {
            anchors.centerIn: parent
            text: `+${root.rest}`
            color: Base16.base05
            font.pixelSize: 15
        }

        MouseArea {
            id: moreArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.panelOpen = true
        }
    }
}
