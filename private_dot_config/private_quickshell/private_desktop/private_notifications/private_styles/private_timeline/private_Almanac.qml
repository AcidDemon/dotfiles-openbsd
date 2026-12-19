import QtQuick
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo
import "River.js" as River

// The far end of the ruler: the next seven days, or the whole month with a field for a new to-do.
Item {
    id: root

    required property var g
    property bool open: false
    property int offset: 0
    readonly property var names: Qt.locale("de_DE")
    property var weekdays: []
    // what Tab goes to after the two fields
    property Item next: null
    readonly property Item entry: task.entry
    readonly property bool typing: task.focused || dueField.focused
    readonly property var base: Todos.today.split("-").map(Number)
    readonly property date shownMonth: new Date(base[0], base[1] - 1 + offset, 1)
    readonly property date firstCell: new Date(shownMonth.getFullYear(), shownMonth.getMonth(), 1 - (shownMonth.getDay() + 6) % 7)
    readonly property var due: Todo.parseDue(dueField.text, Todos.today)
    readonly property bool canAdd: task.text.trim() !== "" && due !== null
    readonly property real full: open ? month.height + composer.height : strip.height

    signal folded
    // a day was clicked, or one of the strip's keys: "month", "todo" or "timer"
    signal wanted(string tool)

    function week(date) {
        return `KW ${Duration.weekNumber(date.getFullYear(), date.getMonth(), date.getDate())}`;
    }

    function choose(iso) {
        const parts = iso.split("-");
        // a short date would be read as the next one, so a past day keeps its year
        const year = iso < Todos.today || parts[0] !== Todos.today.slice(0, 4) ? `.${parts[0]}` : "";
        dueField.text = `${parts[2]}.${parts[1]}${year}`;
        wanted("todo");
    }

    function focusInput() {
        task.focusInput();
    }

    function add() {
        if (!canAdd) return;
        Todos.add(task.text.trim(), due);
        task.text = "";
        dueField.text = "";
        task.focusInput();
    }

    onOpenChanged: {
        if (open) return;
        offset = 0;
        task.text = "";
        dueField.text = "";
    }

    component Day: Rectangle {
        id: day

        required property date date
        property string weekday: ""
        property bool faint: false
        readonly property string iso: Todo.toIso(date)
        readonly property bool today: iso === Todos.today
        readonly property string mark: Todos.marks[iso] ?? ""
        readonly property bool weekend: date.getDay() % 6 === 0

        radius: 9
        color: today ? Theme.accClock : mouse.containsMouse ? Base16.base02 : "transparent"
        border.width: root.open && root.due === iso ? 2 : 0
        border.color: today ? Theme.onAccent : Theme.accClock

        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            visible: day.weekday !== ""
            text: day.weekday
            font.pixelSize: 13
            font.weight: Font.Normal
            color: day.today ? Theme.onAccent : Base16.subtext0
        }

        Head {
            anchors.horizontalCenter: parent.horizontalCenter
            y: day.weekday === "" ? (parent.height - height) / 2 - 1 : 20
            text: day.date.getDate()
            font.pixelSize: day.weekday === "" ? 16 : 19
            weight: day.faint ? 420 : 640
            color: day.today ? Theme.onAccent : day.faint ? Theme.fgDim : day.weekend && day.weekday === "" ? Base16.subtext0 : Theme.fg
        }

        Rectangle {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 3
            }
            visible: day.mark !== ""
            width: day.mark === "overdue" ? 12 : 5
            height: 5
            radius: 1.5
            color: day.today ? Theme.onAccent : day.mark === "overdue" ? Theme.stCritical : Theme.accClock
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.choose(day.iso)
        }
    }

    component Key: Btn {
        implicitHeight: 32
        size: 16
    }

    Ruler {
        width: root.g.sheet
        height: root.open ? month.height : strip.height
        g: root.g
        nodeY: strip.height / 2
        dashed: true
        label: root.open ? "" : root.week(new Date(root.base[0], root.base[1] - 1, root.base[2]))
    }

    Item {
        id: strip

        // the days share what the keys and the week mark leave
        readonly property real keys: 3 * 34 + 2 * 4 + 8
        readonly property real dayWidth: Math.floor((root.g.content - keys - 30) / 7)

        x: root.g.pad
        width: root.g.content
        height: 62
        opacity: root.open ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Row {
            y: 4

            Repeater {
                model: 7

                delegate: Row {
                    id: slot

                    required property int index
                    readonly property date date: new Date(root.base[0], root.base[1] - 1, root.base[2] + index)

                    // a new week has its own slot between the days
                    Column {
                        y: 4
                        visible: slot.index > 0 && slot.date.getDay() === 1
                        width: 30

                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "KW"
                            font.pixelSize: 12
                            font.weight: Font.Normal
                            color: Theme.fgDim
                        }

                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.week(slot.date).slice(3)
                            font.pixelSize: 14
                            font.weight: Font.Normal
                            color: Theme.fgDim
                        }
                    }

                    Day {
                        width: strip.dayWidth
                        height: 54
                        date: slot.date
                        weekday: root.weekdays[slot.date.getDay()] ?? ""
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            y: 15
            spacing: 4

            Key {
                implicitWidth: 34
                glyph: "\u{F00ED}"
                onClicked: root.wanted("month")
            }

            Key {
                implicitWidth: 34
                glyph: "\u{F0756}"
                onClicked: root.wanted("todo")
            }

            Key {
                implicitWidth: 34
                glyph: "\u{F13AB}"
                onClicked: root.wanted("timer")
            }
        }
    }

    Item {
        id: month

        readonly property real cellWidth: Math.floor(root.g.content / 7)

        x: root.g.pad
        width: root.g.content
        height: 42 + 22 + 6 * 34 + 4
        opacity: root.open ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animNormal }
        }

        Head {
            x: 12
            height: 38
            text: `${root.names.standaloneMonthName(root.shownMonth.getMonth())} ${root.shownMonth.getFullYear()}`
            font.pixelSize: 21
            stretch: 80
            weight: 700

            MouseArea {
                anchors.fill: parent
                onClicked: root.offset = 0
            }
        }

        Row {
            anchors.right: parent.right
            y: 3
            spacing: 4

            Key {
                glyph: "\u{F0141}"
                onClicked: root.offset -= 1
            }

            Key {
                glyph: "\u{F0142}"
                onClicked: root.offset += 1
            }

            Key {
                glyph: "\u{F0143}"
                onClicked: root.folded()
            }
        }

        Repeater {
            model: 7

            delegate: Txt {
                required property int index

                x: index * month.cellWidth
                y: 42
                width: month.cellWidth
                height: 20
                horizontalAlignment: Text.AlignHCenter
                text: root.weekdays[(index + 1) % 7] ?? ""
                font.pixelSize: 13
                font.weight: Font.Normal
                color: Base16.subtext0
            }
        }

        Repeater {
            model: 42

            delegate: Day {
                required property int index

                x: (index % 7) * month.cellWidth + 2
                y: 64 + Math.floor(index / 7) * 34
                width: month.cellWidth - 4
                height: 32
                date: new Date(root.firstCell.getFullYear(), root.firstCell.getMonth(), root.firstCell.getDate() + index)
                faint: date.getMonth() !== root.shownMonth.getMonth()
            }
        }

        // always six weeks, so the keys and the rows below stay put while paging
        Repeater {
            model: 6

            delegate: Txt {
                required property int index

                x: root.g.content
                y: 64 + index * 34
                width: root.g.time - 2
                height: 32
                horizontalAlignment: Text.AlignRight
                text: root.week(new Date(root.firstCell.getFullYear(), root.firstCell.getMonth(), root.firstCell.getDate() + 7 * index))
                font.pixelSize: root.g.label
                font.weight: Font.Normal
                color: Theme.fgDim
            }
        }
    }

    Item {
        id: composer

        y: month.height
        width: root.g.sheet
        height: 54
        visible: root.open

        Ruler {
            anchors.fill: parent
            g: root.g
            node: "add"
            nodeY: parent.height / 2
            dashed: true
            label: root.due === null ? "" : River.dayLabel(root.due, Todos.today, root.weekdays)
            strong: true
            tone: Theme.accClock
        }

        Field {
            id: task

            x: root.g.pad
            y: 9
            width: root.g.content - 104 - add.width - 12
            height: 36
            size: root.g.body
            placeholder: "New to-do"
            maximumLength: 200
            next: dueField.entry
            onAccepted: root.add()
            onEscaped: root.folded()
        }

        Field {
            id: dueField

            x: task.x + task.width + 6
            y: 9
            width: 104
            height: 36
            size: root.g.label
            placeholder: "Due 24.12"
            maximumLength: 10
            invalid: root.due === null
            next: root.next
            onAccepted: root.add()
            onEscaped: root.folded()
        }

        Btn {
            id: add

            x: dueField.x + dueField.width + 6
            y: 9
            implicitHeight: 36
            size: root.g.body
            accent: true
            enabled: root.canAdd
            text: "Add"
            onClicked: root.add()
        }
    }
}
