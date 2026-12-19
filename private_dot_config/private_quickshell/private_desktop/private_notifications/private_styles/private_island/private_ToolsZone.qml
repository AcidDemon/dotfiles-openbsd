import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.notifications
import qs.theme
import "../../Todo.js" as Todo

// Timer, to-dos and calendar, all in sight. A clicked day adds a composer below, so the zone only grows down.
Column {
    id: root

    // Tab reached this area
    property bool active: false
    property bool composing: false
    property string due: ""
    // the day the arrow keys are on
    property string cursor: Todos.today
    readonly property int open: Todos.items.filter(item => !item.done).length
    readonly property var sameDay: Todos.sorted.filter(item => !item.done && item.due === due && due !== "")

    signal releaseFocus

    function dayLabel(iso) {
        const [year, month, day] = iso.split("-").map(Number);
        const label = Todo.dueLabel(iso, Todos.today);
        const weekday = Qt.locale("de_DE").dayName(new Date(year, month - 1, day).getDay(), Locale.ShortFormat).replace(".", "");
        return /^\d/.test(label) ? `${weekday} ${label}` : label;
    }

    function compose(iso) {
        due = iso;
        cursor = iso;
        composing = true;
        task.focusInput();
    }

    function add() {
        if (task.text.trim() === "") return;
        Todos.add(task.text.trim(), due);
        stopComposing();
    }

    function stopComposing() {
        composing = false;
        task.text = "";
        releaseFocus();
    }

    function handleKey(event) {
        const days = ({ [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -7, [Qt.Key_Down]: 7 })[event.key];
        if (days) {
            cursor = Todo.addDays(cursor, days);
            month.show(cursor);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            compose(cursor);
        } else if (event.key === Qt.Key_Space) {
            timer.startOrPause();
        } else {
            return false;
        }
        return true;
    }

    spacing: 22

    TimerDial {
        id: timer

        width: root.width
        onReleaseFocus: root.releaseFocus()
    }

    Column {
        width: root.width
        spacing: 4

        RowLayout {
            x: 4
            width: root.width - 8
            height: 30
            spacing: 10

            Txt {
                text: "To do"
                font.weight: Font.DemiBold
            }

            Txt {
                Layout.fillWidth: true
                text: root.open > 0 ? `${root.open} open` : "nothing open"
                font.pixelSize: 14
                color: Ink.dim
            }

            Blip {
                visible: Todos.items.length > root.open
                implicitHeight: 28
                label: "Clear done"
                onClicked: Todos.clearDone()
            }
        }

        ListView {
            id: tasks

            width: root.width
            // the rest scrolls
            height: Math.min(contentHeight, 5 * 38)
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: KeyedModel {
                items: Todos.sorted
                objectProp: "id"
            }

            delegate: Task {
                width: ListView.view.width
            }

            displaced: Transition {
                NumberAnimation { property: "y"; duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }
        }

        Field {
            id: quick

            width: root.width
            glyph: "\u{F0415}"
            placeholder: "Add a to-do"
            onAccepted: {
                if (text.trim() === "") return;
                Todos.add(text.trim(), "");
                text = "";
                root.releaseFocus();
            }
            onEscaped: root.releaseFocus()
        }
    }

    Month {
        id: month

        width: root.width
        selected: root.composing ? root.due : root.active ? root.cursor : ""
        onDayClicked: iso => {
            if (root.composing && root.due === iso) root.stopComposing();
            else root.compose(iso);
        }
    }

    Rectangle {
        visible: root.composing
        width: root.width
        height: composer.implicitHeight + 28
        radius: 26
        color: Ink.well

        Column {
            id: composer

            x: 14
            y: 14
            width: root.width - 28
            spacing: 10

            Field {
                id: task

                width: parent.width
                placeholder: "What is due?"
                color: Ink.wellHigh
                onAccepted: root.add()
                onEscaped: root.stopComposing()
            }

            RowLayout {
                width: parent.width
                spacing: 8

                Blip {
                    visible: root.due !== ""
                    fill: Ink.wellHigh
                    glyph: "\u{F00ED}"
                    glyphSize: 16
                    label: root.due !== "" ? `${root.dayLabel(root.due)}  \u{F0156}` : ""
                    onClicked: {
                        root.due = "";
                        task.focusInput();
                    }
                }

                Txt {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    text: root.due === "" ? "No date" : ""
                    font.pixelSize: 14
                    color: Ink.dim
                }

                Blip {
                    primary: true
                    enabled: task.text.trim() !== ""
                    label: "Add"
                    labelSize: 15
                    onClicked: root.add()
                }
            }

            Txt {
                x: 4
                width: parent.width - 8
                visible: root.sameDay.length > 0
                text: `Also due: ${root.sameDay.map(item => item.text).join(", ")}`
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 14
                color: Ink.dim
            }
        }
    }
}
