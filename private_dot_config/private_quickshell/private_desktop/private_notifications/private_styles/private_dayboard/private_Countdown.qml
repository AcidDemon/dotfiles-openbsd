import QtQuick
import qs.bar
import qs.theme
import "../../Duration.js" as Duration

// the timer, its digits as tall as the calculator's result; minutes are typed straight into them
Column {
    id: root

    required property var look
    property bool active: false
    readonly property real k: look.k
    readonly property bool idle: ShellTimer.phase === "idle"
    readonly property bool running: ShellTimer.phase === "running"
    property string typed: ""
    readonly property string digits: typed || Duration.formatClock(ShellTimer.remainingMs).replace(/^0(\d:)/, "$1")

    signal wanted

    function start() {
        ShellTimer.start();
        typed = "";
    }

    function preset(minutes) {
        typed = "";
        ShellTimer.select(minutes * 60000);
        start();
    }

    function addMinute() {
        ShellTimer.durationMs += 60000;
        if (running) ShellTimer.endsAt += 60000;
        ShellTimer.remainingMs += 60000;
    }

    function type(text) {
        if (text.length > 7) return;
        typed = text;
        ShellTimer.select(Duration.parseDuration(text));
    }

    function key(event) {
        const enter = [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key);
        if (idle && /^[0-9:]$/.test(event.text)) type(typed + event.text);
        else if (idle && event.key === Qt.Key_Backspace) type(typed.slice(0, -1));
        else if (!idle && event.text === "+") addMinute();
        else if (enter && running) ShellTimer.pause();
        else if (enter) start();
        else if (!idle && event.key === Qt.Key_Delete) ShellTimer.stop();
        else return false;
        return true;
    }

    spacing: 14 * k

    Tag {
        look: root.look
        title: "Timer"
        note: ({ idle: "ready", running: "running", paused: "paused" })[ShellTimer.phase]
        accent: root.running
    }

    Glass {
        id: card

        look: root.look
        color: root.look.deep
        width: parent.width
        height: 262 * root.k
        onClicked: root.wanted()

        Ring {
            inner: card.radius
            shown: root.active
        }

        Row {
            x: 26 * root.k
            y: 14 * root.k
            height: 140 * root.k
            spacing: 26 * root.k

            Text {
                // an hour or more has seven characters
                readonly property real size: (root.digits.length > 5 ? 100 : 140) * root.k

                anchors.verticalCenter: parent.verticalCenter
                text: root.digits
                font.family: Theme.fontFamily
                font.pixelSize: size
                font.weight: Font.Thin
                font.letterSpacing: -size * 0.05
                color: root.idle && root.typed === "" ? root.look.soft : root.look.ink

                Rectangle {
                    x: parent.width + 2
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.active && root.idle
                    width: 5 * root.k
                    height: parent.size * 0.8
                    radius: width / 2
                    color: Theme.accClock
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.idle && ShellTimer.remainingMs > 0
                width: 72 * root.k
                height: width
                radius: width / 2
                color: Theme.accClock
                scale: play.pressed ? 0.94 : 1

                Glyph {
                    anchors.centerIn: parent
                    text: "\u{F040A}"
                    size: 34 * root.k
                    color: Theme.onAccent
                }

                MouseArea {
                    id: play

                    anchors.fill: parent
                    onClicked: root.start()
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.idle || ShellTimer.remainingMs === 0
                spacing: 4 * root.k

                Txt {
                    text: root.idle ? "Type minutes" : `of ${Duration.formatClock(ShellTimer.durationMs).replace(/^0(\d:)/, "$1")}`
                    font.pixelSize: root.look.px(18)
                    color: root.idle ? root.look.soft : Theme.fg
                }

                Txt {
                    text: root.idle ? "or pick some" : root.running ? `rings at ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")}` : "paused"
                    font.pixelSize: root.look.px(18)
                    font.weight: Font.Normal
                    color: root.look.soft
                }
            }
        }

        Track {
            x: 26 * root.k
            y: 166 * root.k
            width: parent.width - 2 * x
            height: 8 * root.k
            visible: !root.idle
            dim: !root.running
            value: ShellTimer.remainingMs / Math.max(1, ShellTimer.durationMs)
        }

        Row {
            x: 24 * root.k
            anchors {
                bottom: parent.bottom
                bottomMargin: 22 * root.k
            }
            spacing: 8 * root.k

            Repeater {
                model: root.idle ? [1, 2, 5, 10, 15, 30] : []

                delegate: Key {
                    required property int modelData

                    look: root.look
                    size: 40
                    label: `${modelData} min`
                    onClicked: root.preset(modelData)
                }
            }

            Key {
                visible: !root.idle
                look: root.look
                accent: !root.running
                glyph: root.running ? "\u{F03E4}" : "\u{F040A}"
                label: root.running ? "Pause" : "Resume"
                onClicked: root.running ? ShellTimer.pause() : root.start()
            }

            Key {
                visible: !root.idle
                look: root.look
                glyph: "\u{F0415}"
                label: "1 min"
                onClicked: root.addMinute()
            }

            Key {
                visible: !root.idle
                look: root.look
                glyph: "\u{F04DB}"
                label: "Stop"
                onClicked: ShellTimer.stop()
            }
        }
    }
}
