import QtQuick
import Quickshell

// the time; its card is the calendar: scroll turns the pages, right click changes between month and year
Cell {
    id: root

    readonly property alias date: clock.date
    property int mode: 0
    property int offset: 0

    hoverable: false
    panel: Component {
        Calendar {
            mode: root.mode
            offset: root.offset
            today: clock.date
            roomy: true
        }
    }
    onHoveredChanged: if (!hovered) offset = 0
    onClicked: button => {
        if (button === Qt.RightButton) {
            mode = 1 - mode;
            offset = 0;
        }
    }
    onScrolled: steps => offset += steps
    data: SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
