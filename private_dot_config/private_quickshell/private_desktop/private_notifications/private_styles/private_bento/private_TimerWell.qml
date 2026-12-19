import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.bar
import "../../Duration.js" as Duration

// The countdown as a fuse of 30 ticks; idle it offers presets and takes a typed time.
Plate {
    id: root

    property bool compact: false
    readonly property bool idle: ShellTimer.phase === "idle"
    readonly property bool running: ShellTimer.phase === "running"
    readonly property string clockText: Kit.clock(ShellTimer.remainingMs)

    signal releaseFocus
    signal nextField

    function focusInput() {
        custom.forceActiveFocus();
    }

    function start() {
        ShellTimer.start();
        custom.clear();
        releaseFocus();
    }

    // five minutes are ready to start unless something else was chosen
    function preset() {
        if (idle && ShellTimer.durationMs === 0) ShellTimer.select(5 * 60000);
    }

    kind: "well"
    radius: 16

    Component.onCompleted: preset()

    SystemClock {
        id: clock

        // the idle well says when a timer started now would ring
        enabled: root.idle && ShellTimer.durationMs > 0
        precision: SystemClock.Seconds
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: 12
        }
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 61 : 70

            Disp {
                id: digits

                anchors.verticalCenter: parent.verticalCenter
                // an hour and more leaves room for the two lines beside it
                size: (root.compact ? 76 : 88) * (root.clockText.length > 7 ? 0.68 : root.clockText.length > 5 ? 0.8 : 1)
                text: root.clockText
                color: root.idle && ShellTimer.durationMs === 0 ? Kit.text3 : Kit.text

                MouseArea {
                    anchors.fill: parent
                    enabled: root.idle
                    cursorShape: Qt.IBeamCursor
                    onClicked: root.focusInput()
                }
            }

            Column {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                visible: !root.idle

                Mono {
                    anchors.right: parent.right
                    height: 18
                    text: `of ${Kit.clock(ShellTimer.durationMs)}`
                }

                Mono {
                    anchors.right: parent.right
                    height: 18
                    text: root.running ? `rings at ${Qt.formatTime(new Date(ShellTimer.endsAt), "hh:mm")}` : "paused"
                    font.weight: Font.Bold
                    color: Kit.text
                }
            }

            Key {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                width: 54
                height: 46
                visible: root.idle
                enabled: ShellTimer.remainingMs > 0
                radius: 12
                lit: true
                glyph: "\u{F040A}"
                glyphSize: 26
                onClicked: root.start()
            }
        }

        Item {
            Layout.fillHeight: true
        }

        Row {
            id: fuse

            readonly property int lit: ShellTimer.durationMs > 0 ? Math.ceil(30 * ShellTimer.remainingMs / ShellTimer.durationMs) : 0

            visible: !root.idle
            spacing: root.compact ? 3 : 4

            Repeater {
                model: 30

                delegate: Rectangle {
                    required property int index

                    width: (root.width - 24 - 29 * fuse.spacing) / 30
                    height: root.compact ? 14 : 16
                    radius: 2
                    color: index >= fuse.lit ? Kit.off : root.running ? Kit.accent : Kit.mix(Kit.accent, 0.55, Kit.well)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.idle
            spacing: 10

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 20

                Plate {
                    anchors {
                        fill: parent
                        leftMargin: -8
                        topMargin: -3
                        bottomMargin: -3
                    }
                    visible: custom.activeFocus
                    kind: "slot"
                    radius: 7

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: 2
                        border.color: Kit.accent
                    }
                }

                TextInput {
                    id: custom

                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    maximumLength: 8
                    color: Kit.text
                    font.family: hint.font.family
                    font.pixelSize: 13
                    renderType: TextInput.NativeRendering
                    selectionColor: Kit.accent
                    selectedTextColor: Kit.litInk
                    validator: RegularExpressionValidator {
                        regularExpression: /[0-9:]*/
                    }
                    onTextEdited: ShellTimer.select(Duration.parseDuration(text))
                    Keys.onReturnPressed: root.start()
                    Keys.onEnterPressed: root.start()
                    Keys.onEscapePressed: {
                        clear();
                        root.preset();
                        root.releaseFocus();
                    }
                    Keys.onTabPressed: root.nextField()
                    Keys.onBacktabPressed: root.releaseFocus()
                }

                Mono {
                    id: hint

                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                    visible: custom.text === ""
                    text: "Type 45 or 1:30"
                }
            }

            Mono {
                visible: ShellTimer.durationMs > 0
                text: `rings at ${Qt.formatTime(new Date(clock.date.getTime() + ShellTimer.durationMs), "hh:mm")}`
            }
        }

        Item {
            Layout.fillHeight: true
        }

        Row {
            id: keys

            readonly property int count: root.idle ? 6 : 3
            readonly property real keyWidth: (root.width - 24 - (count - 1) * spacing) / count

            spacing: 7

            Repeater {
                model: root.idle ? [1, 2, 5, 10, 15, 30] : []

                delegate: Key {
                    required property int modelData

                    width: keys.keyWidth
                    label: `${modelData}`
                    lit: ShellTimer.durationMs === modelData * 60000
                    onClicked: {
                        custom.clear();
                        ShellTimer.select(modelData * 60000);
                        root.releaseFocus();
                    }
                }
            }

            Key {
                width: keys.keyWidth
                visible: !root.idle
                glyph: "\u{F0415}"
                label: "1 min"
                onClicked: ShellTimer.add(60000)
            }

            Key {
                width: keys.keyWidth
                visible: !root.idle
                glyph: root.running ? "\u{F03E4}" : "\u{F040A}"
                label: root.running ? "Pause" : "Resume"
                onClicked: root.running ? ShellTimer.pause() : ShellTimer.start()
            }

            Key {
                width: keys.keyWidth
                visible: !root.idle
                glyph: "\u{F04DB}"
                label: "Stop"
                onClicked: ShellTimer.stop()
            }
        }
    }
}
