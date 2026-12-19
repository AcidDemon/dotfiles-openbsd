import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"
import "../../Duration.js" as Duration

// the countdown set huge, or the time a preset or the typed text would start
Column {
    id: root

    required property var sc
    readonly property var g: sc.g
    readonly property bool live: sc.row?.kind === "running"
    readonly property int ms: live ? ShellTimer.remainingMs : sc.row?.ms ?? 0
    readonly property string number: sc.clock(ms)

    width: sc.contentWidth

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Txt {
        width: parent.width
        text: root.ms > 0 ? `${Duration.label(root.live ? ShellTimer.durationMs : root.ms)} timer` : "No time yet"
        font.pixelSize: root.g.compact ? 24 : 34
        font.weight: Font.Normal
    }

    Txt {
        width: parent.width
        topPadding: root.g.compact ? 10 : 16
        text: root.live ? root.sc.ringText
            : root.ms === 0 ? "45 is minutes, 1:30 is minutes and seconds"
            : ShellTimer.phase !== "idle" ? `Replaces the one with ${root.sc.clock(ShellTimer.remainingMs)} left`
            : `Would ring at ${Qt.formatTime(new Date(clock.date.getTime() + root.ms), "HH:mm")}`
        wrapMode: Text.Wrap
        font.pixelSize: root.g.compact ? 15 : 20
        font.weight: Font.Normal
        color: root.sc.dim
    }

    Item {
        width: parent.width
        height: digits.height + (root.g.compact ? 30 : 44)

        // measured with zeros, so the size holds while the seconds run
        Title {
            id: probe

            visible: false
            text: root.number.replace(/\d/g, "0")
            stretch: 62
            weight: 800
            elide: Text.ElideNone
            font.pixelSize: 100
        }

        Title {
            id: digits

            x: root.g.compact ? -4 : -8
            anchors.verticalCenter: parent.verticalCenter
            text: root.number
            stretch: 62
            weight: 800
            lineHeight: 0.78
            color: root.ms > 0 ? Theme.fg : Base16.base03
            font.pixelSize: Math.min(root.g.compact ? 190 : 380, Math.floor(100 * root.width / Math.max(1, probe.implicitWidth)))
            font.features: ({ "tnum": 1 })
        }

        Txt {
            x: digits.x + digits.contentWidth + 24
            anchors.baseline: digits.baseline
            visible: root.live && x + implicitWidth <= root.width
            text: ShellTimer.phase === "paused" ? "paused" : `left of ${root.sc.clock(ShellTimer.durationMs)}`
            font.pixelSize: root.g.compact ? 15 : 20
            font.weight: Font.Normal
            color: root.sc.dim
        }
    }

    Rectangle {
        width: parent.width
        height: root.g.compact ? 36 : 52
        radius: 14
        color: root.sc.card

        Rectangle {
            visible: width >= 1
            width: root.live && ShellTimer.durationMs > 0 ? parent.width * ShellTimer.remainingMs / ShellTimer.durationMs : 0
            height: parent.height
            radius: 14
            color: root.sc.accent
        }
    }

    Item {
        width: parent.width
        height: root.g.compact ? 34 : 46

        Repeater {
            model: 3

            delegate: Txt {
                required property int index

                x: (parent.width - implicitWidth) * index / 2
                y: 10
                text: root.sc.clock((root.live ? ShellTimer.durationMs : root.ms) * index / 2)
                font.pixelSize: 13
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }
    }

    Facts {
        topPadding: root.g.compact ? 16 : 26
        sc: root.sc
        boxWidth: root.width
        facts: [["When done", "A critical notification, also in Do Not Disturb"], ["This panel", "Can close, the timer keeps counting"]]
    }
}
