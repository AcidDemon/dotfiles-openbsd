import QtQuick
import qs.theme

// the launcher's footer: a hairline and one line of hints
Item {
    default property alias content: line.data

    height: 46

    Rectangle {
        x: 10
        y: 4
        width: parent.width - 20
        height: 1
        color: Qt.alpha(Base16.base05, 0.1)
    }

    Item {
        id: line

        x: 24
        y: 16
        width: parent.width - 48
        height: 18
    }
}
