import QtQuick
import qs.bar
import qs.theme

// nothing to show: either there is nothing, or the filter left nothing
GlassPiece {
    id: root

    required property var panel
    readonly property var m: panel.m
    readonly property bool filtered: panel.host.query !== ""
    readonly property bool silent: Notifs.dnd && !filtered

    height: words.implicitHeight + 56
    radius: m.sheet

    Rectangle {
        x: 30
        y: 28
        width: 64
        height: 64
        radius: 32
        color: Qt.alpha(Theme.accClock, 0.16)

        Sym {
            anchors.centerIn: parent
            text: root.filtered ? "\u{F0349}" : root.panel.controls.glyph("dnd")
            font.pixelSize: 28
            color: Theme.accClock
        }
    }

    Column {
        id: words

        x: 116
        y: 28
        width: parent.width - x - 30

        Label {
            width: parent.width
            text: root.filtered ? "Nothing matches" : "Nothing new"
            font.pixelSize: 30
            font.weight: Font.Light
        }

        Label {
            width: Math.min(parent.width, 440)
            topPadding: 6
            text: root.filtered ? "Esc clears the filter."
                : Notifs.dnd ? "Silence is on, so new notifications land here without a toast. Critical alerts, like a finished timer, still show."
                : "New notifications show up as a toast and stay here."
            wrapMode: Text.Wrap
            lineHeight: 1.08
            font.pixelSize: root.m.body
            color: Base16.subtext0
        }

        Item {
            width: parent.width
            height: 54
            visible: root.silent

            ActionPill {
                y: 18
                primary: true
                label: "Turn off Silence"
                textSize: root.m.mono
                onClicked: Notifs.toggleDnd()
            }
        }
    }
}
