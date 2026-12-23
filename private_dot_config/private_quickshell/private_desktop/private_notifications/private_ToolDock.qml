import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme

Plastic {
    id: root

    // openbsd: "" folds the dock to a row of its keys, the default while no timer runs, so nemo's short
    // screen keeps room for notifications; ted opens on the calendar
    property string page: ShellTimer.phase === "idle" ? "" : "timer"

    signal releaseFocus

    onPageChanged: {
        if (page === "todo") todoCard.focusInput();
        else root.releaseFocus();
    }

    implicitHeight: page === "" ? 62 : 252
    color: Base16.base01
    radius: 14
    depth: 3

    RowLayout {
        anchors {
            fill: parent
            margins: 10
            bottomMargin: 8
        }
        spacing: 10

        GridLayout {
            Layout.alignment: Qt.AlignTop
            columns: root.page === "" ? 3 : 1
            rowSpacing: 6
            columnSpacing: 6

            Keycap {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                glyph: "\u{F00ED}"
                active: root.page === "calendar"
                onClicked: root.page = root.page === "calendar" ? "" : "calendar"
            }

            Keycap {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                glyph: "\u{F13AB}"
                active: root.page === "timer"
                onClicked: root.page = root.page === "timer" ? "" : "timer"
            }

            Keycap {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                glyph: "\u{F0756}"
                active: root.page === "todo"
                onClicked: root.page = root.page === "todo" ? "" : "todo"
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.page !== ""

            MonthCard {
                anchors.fill: parent
                visible: opacity > 0
                opacity: root.page === "calendar" ? 1 : 0
                onDayClicked: iso => {
                    root.page = "todo";
                    todoCard.setDue(iso);
                }

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }
            }

            TimerCard {
                anchors.fill: parent
                visible: opacity > 0
                opacity: root.page === "timer" ? 1 : 0
                onReleaseFocus: root.releaseFocus()

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }
            }

            TodoCard {
                id: todoCard

                anchors.fill: parent
                visible: opacity > 0
                opacity: root.page === "todo" ? 1 : 0
                onReleaseFocus: root.releaseFocus()

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }
            }
        }
    }
}
