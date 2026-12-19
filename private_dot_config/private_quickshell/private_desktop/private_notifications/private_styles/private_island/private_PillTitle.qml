import QtQuick
import qs.bar
import qs.theme

// what the pill says while the hub hangs from it
Row {
    spacing: 9

    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        text: Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
        size: 17
        color: Ink.accent
    }

    Txt {
        anchors.verticalCenter: parent.verticalCenter
        text: Notifs.count > 0 ? `${Notifs.count} notification${Notifs.count === 1 ? "" : "s"}`
            : Notifs.dnd ? "Do Not Disturb"
            : "No notifications"
    }
}
