import QtQuick
import qs.bar
import qs.theme
import "../../Duration.js" as Duration

// The timer at its end time, joined to now by a bar on the spine. With `tools` also what starts a new one.
Item {
    id: root

    required property var g
    property bool tools: false
    property bool selected: false
    property alias next: custom.next
    readonly property alias entry: custom.entry
    readonly property alias typing: custom.focused
    readonly property bool idle: ShellTimer.phase === "idle"
    readonly property bool paused: ShellTimer.phase === "paused"

    signal released
    signal escaped

    function focusInput() {
        custom.focusInput();
    }

    function begin(milliseconds) {
        if (milliseconds <= 0) return;
        ShellTimer.stop();
        ShellTimer.select(milliseconds);
        ShellTimer.start();
        custom.text = "";
        root.released();
    }

    function toggle() {
        if (paused) ShellTimer.start();
        else ShellTimer.pause();
    }

    function extend(milliseconds) {
        ShellTimer.durationMs += milliseconds;
        ShellTimer.endsAt += milliseconds;
        ShellTimer.remainingMs += milliseconds;
    }

    function clock(milliseconds) {
        return Duration.formatClock(milliseconds).replace(/^0(?=\d:)/, "");
    }

    implicitHeight: card.height + 10

    Ruler {
        id: ruler

        anchors.fill: parent
        g: root.g
        node: "timer"
        nodeY: 5 + 26
        dashed: true
        label: root.idle ? "timer" : root.paused ? "paused" : Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")
        tone: root.idle ? Theme.fgDim : Theme.fg
    }

    Rectangle {
        x: ruler.centre - 3
        y: ruler.nodeY + 7
        visible: !root.idle
        width: 6
        // past the sheet's own gap, down to the line
        height: parent.height - y + 8
        gradient: Gradient {
            GradientStop { position: 0; color: root.paused ? Qt.tint(Base16.base01, Qt.alpha(Theme.sapphire, 0.4)) : Theme.sapphire }
            GradientStop { position: 1; color: root.paused ? Qt.tint(Base16.base01, Qt.alpha(Theme.accClock, 0.4)) : Theme.accClock }
        }
    }

    Rectangle {
        id: card

        x: root.g.pad
        y: 5
        width: root.g.content
        height: content.implicitHeight + 22
        topLeftRadius: 12
        bottomLeftRadius: 12
        topRightRadius: 5
        bottomRightRadius: 5
        color: Qt.tint(Base16.base00, Qt.alpha(Theme.sapphire, 0.12))
        border.width: root.selected ? 2 : 1
        border.color: root.selected ? Theme.accClock : Qt.tint(Base16.base02, Qt.alpha(Theme.sapphire, 0.35))

        Column {
            id: content

            x: 14
            y: 11
            width: parent.width - 28
            spacing: 9

            Item {
                visible: !root.idle
                width: parent.width
                height: 30

                Head {
                    id: left

                    height: parent.height
                    text: root.clock(ShellTimer.remainingMs)
                    font.pixelSize: 32
                    stretch: 72
                    weight: 720
                }

                Txt {
                    anchors.baseline: left.baseline
                    x: left.width + 12
                    text: root.paused ? `of ${root.clock(ShellTimer.durationMs)}` : `of ${root.clock(ShellTimer.durationMs)}, rings ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm:ss")}`
                    font.pixelSize: root.g.label
                    font.weight: Font.Normal
                    color: Base16.subtext0
                }

                Row {
                    anchors.right: parent.right
                    spacing: 5

                    Btn {
                        size: root.g.label
                        text: "+1 min"
                        onClicked: root.extend(60000)
                    }

                    Btn {
                        glyph: root.paused ? "\u{F040A}" : "\u{F03E4}"
                        onClicked: root.toggle()
                    }

                    Btn {
                        glyph: "\u{F04DB}"
                        onClicked: ShellTimer.stop()
                    }
                }
            }

            Rectangle {
                visible: !root.idle
                width: parent.width
                height: 6
                radius: 3
                color: Base16.base02

                Rectangle {
                    width: parent.width * (ShellTimer.durationMs > 0 ? ShellTimer.remainingMs / ShellTimer.durationMs : 0)
                    height: parent.height
                    radius: 3
                    opacity: root.paused ? 0.4 : 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal

                        GradientStop { position: 0; color: Theme.sapphire }
                        GradientStop { position: 1; color: Theme.accClock }
                    }
                }
            }

            Row {
                id: presets

                visible: root.tools
                spacing: 5

                Repeater {
                    model: [1, 3, 5, 10, 25]

                    delegate: Btn {
                        required property int modelData

                        implicitHeight: 32
                        size: root.g.label
                        text: `${modelData} min`
                        onClicked: root.begin(modelData * 60000)
                    }
                }

                Field {
                    id: custom

                    width: content.width - x
                    size: root.g.label
                    placeholder: "1:30"
                    maximumLength: 8
                    validator: RegularExpressionValidator {
                        regularExpression: /[0-9:]*/
                    }
                    onAccepted: root.begin(Duration.parseDuration(text))
                    onEscaped: root.escaped()
                }
            }
        }
    }
}
