import QtQuick
import qs.theme

// what a card hangs from, with a knob where it ends
Rectangle {
    width: 2
    color: Theme.accClock

    Rectangle {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.bottom
        }
        width: 9
        height: 9
        radius: 4.5
        color: parent.color
    }
}
