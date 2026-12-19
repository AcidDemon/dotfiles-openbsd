import QtQuick
import qs.theme

// the launcher's selection: an accent ring just outside what it selects
Rectangle {
    required property real inner
    property bool shown: false

    anchors {
        fill: parent
        margins: -4
    }
    radius: inner + 4
    color: "transparent"
    border.width: 4
    border.color: Theme.accClock
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast }
    }
}
