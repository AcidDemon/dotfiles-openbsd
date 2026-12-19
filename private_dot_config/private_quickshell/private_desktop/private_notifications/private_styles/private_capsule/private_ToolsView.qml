import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

// calendar, timer and to-dos; what is typed in the control capsule becomes a new to-do
Item {
    id: root

    required property var panel
    readonly property var host: panel.host
    readonly property var m: panel.m
    readonly property point origin: Qt.point(panel.columnX, panel.belowY)
    readonly property list<Region> glass: [calendar.region, timer.region, presets.region, todos.region]

    implicitHeight: pieces.implicitHeight

    Column {
        id: pieces

        width: parent.width
        spacing: root.m.gap

        move: Transition {
            enabled: root.panel.reveal === 1
            NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
        }

        GlassPiece {
            id: calendar

            property int offset: 0
            readonly property int monthIndex: root.panel.today.getFullYear() * 12 + root.panel.today.getMonth() + offset
            readonly property int year: Math.floor(monthIndex / 12)
            readonly property int month: monthIndex % 12
            readonly property int leading: Duration.monthCells(year, month).indexOf(1)
            readonly property int weeks: Duration.monthCells(year, month).length / 7
            readonly property real weekWidth: 56
            readonly property real dayWidth: (root.m.column - 40 - weekWidth) / 7

            width: parent.width
            height: grid.y + grid.implicitHeight + 14
            radius: root.m.sheet
            origin: root.origin
            onClicked: root.host.focusKeys()

            Label {
                x: 26
                y: 16
                height: 42
                text: `${root.panel.locale.monthName(calendar.month)} ${calendar.year}`
                font.pixelSize: 26
                font.weight: Font.Light

                MouseArea {
                    anchors.fill: parent
                    enabled: calendar.offset !== 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calendar.offset = 0
                }
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: 20
                }
                y: 16
                spacing: 10

                RoundKey {
                    size: 42
                    glyph: "\u{F0141}"
                    glyphSize: 22
                    onClicked: calendar.offset -= 1
                }

                RoundKey {
                    size: 42
                    glyph: "\u{F0142}"
                    glyphSize: 22
                    onClicked: calendar.offset += 1
                }
            }

            Grid {
                id: grid

                x: 20
                y: 66
                columns: 8

                Repeater {
                    model: 8 * (calendar.weeks + 1)

                    delegate: Item {
                        id: cell

                        required property int index
                        readonly property int row: Math.floor(index / 8) - 1
                        readonly property int column: index % 8 - 1
                        readonly property bool heading: row < 0
                        readonly property bool isDay: !heading && column >= 0
                        // days of the months around it fill the first and last week
                        readonly property date date: new Date(calendar.year, calendar.month, row * 7 + Math.max(0, column) - calendar.leading + 1)
                        readonly property string iso: isDay ? Todo.toIso(date) : ""
                        readonly property bool today: iso !== "" && iso === Todos.today
                        readonly property bool picked: iso !== "" && iso === root.panel.due
                        readonly property string mark: Todos.marks[iso] ?? ""

                        width: column < 0 ? calendar.weekWidth : calendar.dayWidth
                        height: heading ? 30 : root.m.cell + 4

                        Rectangle {
                            anchors.centerIn: parent
                            visible: cell.isDay
                            width: root.m.cell
                            height: width
                            radius: width / 2
                            color: cell.picked ? Theme.accClock : Qt.alpha(Base16.base05, dayMouse.containsMouse ? 0.12 : 0)
                            border.width: cell.today && !cell.picked ? 1.5 : 0
                            border.color: Qt.alpha(Theme.accClock, 0.6)

                            Rectangle {
                                anchors {
                                    fill: parent
                                    margins: -4
                                }
                                visible: cell.today
                                radius: width / 2
                                color: "transparent"
                                border.width: 4
                                border.color: Qt.alpha(Theme.accClock, 0.14)
                            }

                            Rectangle {
                                anchors {
                                    horizontalCenter: parent.horizontalCenter
                                    bottom: parent.bottom
                                    bottomMargin: 6
                                }
                                visible: cell.mark !== ""
                                width: 6
                                height: 6
                                radius: 3
                                color: cell.picked ? Theme.onAccent : cell.mark === "overdue" ? Theme.matchOnDark : Theme.accClock
                            }
                        }

                        Label {
                            anchors.fill: parent
                            visible: cell.column >= 0
                            horizontalAlignment: Text.AlignHCenter
                            text: cell.heading ? root.panel.weekday((cell.column + 1) % 7) : cell.date.getDate()
                            font.pixelSize: cell.heading ? 14 : root.m.name - 1
                            font.weight: cell.picked || cell.today ? Font.Bold : Font.Normal
                            color: cell.picked ? Theme.onAccent
                                : cell.today ? Theme.accClock
                                : cell.heading || cell.date.getMonth() !== calendar.month ? Base16.subtext0
                                : Theme.fg
                            opacity: cell.isDay && !cell.picked && cell.date.getMonth() !== calendar.month ? 0.55 : 1
                        }

                        Mono {
                            x: 6
                            height: parent.height
                            visible: !cell.heading && cell.column < 0
                            text: `KW${Duration.weekNumber(cell.date.getFullYear(), cell.date.getMonth(), cell.date.getDate())}`
                            font.pixelSize: 12
                            color: Base16.subtext0
                        }

                        MouseArea {
                            id: dayMouse

                            anchors.fill: parent
                            enabled: cell.isDay
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.panel.due = cell.picked ? "" : cell.iso;
                                root.host.focusKeys();
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: timing

            readonly property bool idle: ShellTimer.phase === "idle"

            function clock(milliseconds) {
                return Duration.formatClock(milliseconds).replace(/^0/, "");
            }

            function begin(milliseconds) {
                ShellTimer.select(milliseconds);
                ShellTimer.start();
                root.host.focusKeys();
            }

            width: parent.width
            height: root.m.capsule + 8 + presets.height

            GlassPiece {
                id: timer

                width: parent.width
                height: root.m.capsule
                origin: Qt.point(root.origin.x, root.origin.y + timing.y)
                onClicked: root.host.focusKeys()

                Item {
                    x: 12
                    y: 12
                    width: root.m.lens
                    height: root.m.lens

                    ProgressRing {
                        anchors.fill: parent
                        thickness: 4
                        progress: !timing.idle && ShellTimer.durationMs > 0 ? ShellTimer.remainingMs / ShellTimer.durationMs : 0
                    }

                    Sym {
                        anchors.centerIn: parent
                        text: "\u{F051B}"
                        font.pixelSize: Math.round(root.m.lens * 0.38)
                        color: Theme.accClock
                    }
                }

                Label {
                    id: digits

                    x: 12 + root.m.lens + 20
                    height: parent.height
                    text: timing.clock(ShellTimer.remainingMs)
                    font.pixelSize: Math.round(root.m.display * 1.3)
                    font.weight: Font.Light
                    font.letterSpacing: -1
                    font.features: ({ tnum: 1 })
                }

                Mono {
                    anchors {
                        left: digits.right
                        right: timerKeys.left
                        leftMargin: 14
                        rightMargin: 10
                        baseline: digits.baseline
                    }
                    text: {
                        if (timing.idle) return ShellTimer.remainingMs > 0 ? "ready" : "pick a time";
                        const total = `of ${timing.clock(ShellTimer.durationMs)}`;
                        return ShellTimer.phase === "paused" ? `${total}, paused` : `${total}, ends ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")}`;
                    }
                    elide: Text.ElideRight
                    font.pixelSize: root.m.mono
                    color: Base16.subtext0
                }

                Row {
                    id: timerKeys

                    anchors {
                        right: parent.right
                        rightMargin: 18
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 8

                    RoundKey {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !timing.idle
                        glyph: "\u{F04DB}"
                        glyphSize: 22
                        onClicked: ShellTimer.stop()
                    }

                    RoundKey {
                        size: 60
                        enabled: field.text === "" ? ShellTimer.remainingMs > 0 : custom.milliseconds > 0
                        glyph: ShellTimer.phase === "running" ? "\u{F03E4}" : "\u{F040A}"
                        glyphSize: 30
                        on: true
                        onClicked: {
                            if (custom.milliseconds > 0) timing.begin(custom.milliseconds);
                            else if (ShellTimer.phase === "running") ShellTimer.pause();
                            else ShellTimer.start();
                        }
                    }
                }
            }

            GlassPiece {
                id: presets

                anchors.right: parent.right
                anchors.rightMargin: root.m.inset
                y: root.m.capsule + 8
                width: presetRow.implicitWidth + 16
                height: root.m.chip + 10
                origin: timer.origin
                onClicked: root.host.focusKeys()

                Row {
                    id: presetRow

                    anchors.centerIn: parent
                    spacing: 10

                    Repeater {
                        model: [1, 3, 4, 10, 25]

                        delegate: RoundKey {
                            id: preset

                            required property int modelData

                            size: root.m.chip - 6
                            enabled: timing.idle
                            onClicked: timing.begin(modelData * 60000)

                            Column {
                                anchors.centerIn: parent

                                Mono {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: preset.modelData
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }

                                Mono {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "min"
                                    font.pixelSize: 11
                                    color: Base16.subtext0
                                }
                            }
                        }
                    }

                    // a plus that opens into a field for any other time
                    Rectangle {
                        id: custom

                        readonly property int milliseconds: Duration.parseDuration(field.text)

                        width: field.activeFocus ? 156 : height
                        height: root.m.chip - 6
                        radius: height / 2
                        opacity: timing.idle ? 1 : 0.45
                        color: Qt.alpha(Base16.base02, customMouse.containsMouse || field.activeFocus ? 1 : 0.7)
                        border.width: field.activeFocus ? 1.5 : 1
                        border.color: field.activeFocus ? Theme.accClock : Qt.alpha(Base16.base05, customMouse.containsMouse ? 0.35 : 0.1)

                        Behavior on width {
                            NumberAnimation { duration: 260; easing.type: Easing.OutQuint }
                        }

                        Sym {
                            anchors.centerIn: parent
                            visible: !field.activeFocus
                            text: "\u{F0415}"
                            font.pixelSize: 22
                        }

                        MouseArea {
                            id: customMouse

                            anchors.fill: parent
                            enabled: timing.idle
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: field.forceActiveFocus()
                        }

                        TextInput {
                            id: field

                            anchors {
                                fill: parent
                                leftMargin: 18
                                rightMargin: 14
                            }
                            visible: activeFocus
                            enabled: timing.idle
                            clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            selectionColor: Theme.accClock
                            selectedTextColor: Theme.onAccent
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            validator: RegularExpressionValidator { regularExpression: /[0-9:]{0,8}/ }
                            // also when the timer starts and disables the field
                            onActiveFocusChanged: {
                                if (activeFocus) return;
                                clear();
                                root.host.focusKeys();
                            }
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) root.host.focusKeys();
                                else if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                                else if (custom.milliseconds > 0) timing.begin(custom.milliseconds);
                                event.accepted = true;
                            }

                            Mono {
                                height: parent.height
                                visible: field.text === ""
                                x: 5
                                text: "45 or 1:30"
                                font.pixelSize: 13
                                color: Base16.subtext0
                            }
                        }
                    }
                }
            }
        }

        GlassPiece {
            id: todos

            readonly property string draft: root.host.query.trim()
            readonly property int open: Todos.items.filter(item => !item.done).length
            readonly property int done: Todos.items.length - open
            readonly property real listRoom: root.panel.room - calendar.height - timing.height - 2 * root.m.gap - foot.height - 20
                - (pending.visible ? pending.height : 0)

            width: parent.width
            height: rows.implicitHeight + foot.height + 20
            radius: root.m.sheet
            origin: root.origin
            onClicked: root.host.focusKeys()

            Column {
                id: rows

                x: 10
                y: 10
                width: parent.width - 20

                // the to-do being typed
                TodoLine {
                    id: pending

                    visible: todos.draft !== ""
                    selected: true
                    glyph: "\u{F0415}"
                    text: todos.draft
                    due: root.panel.due
                    onClicked: root.panel.addTodo()

                    ActionPill {
                        primary: true
                        onAccent: true
                        label: "Add"
                        textSize: root.m.mono
                        onClicked: root.panel.addTodo()
                    }
                }

                ListView {
                    id: list

                    width: parent.width
                    height: Math.min(count * root.m.row, todos.listRoom)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: root.panel.todoIndex
                    highlightMoveDuration: 180
                    highlightMoveVelocity: -1
                    model: ScriptModel {
                        values: Todos.sorted.map(item => item.id)
                    }

                    displaced: Transition {
                        NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
                    }

                    move: Transition {
                        NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
                    }

                    delegate: TodoLine {
                        id: item

                        // the to-do's id
                        required property int modelData
                        readonly property var todo: Todos.items.find(t => t.id === modelData) ?? ({ text: "", due: "", done: false })

                        width: ListView.view.width
                        selected: modelData === root.panel.todoId && todos.draft === ""
                        glyph: todo.done ? "\u{F012C}" : ""
                        done: todo.done
                        text: todo.text
                        due: todo.due
                        onClicked: Todos.toggle(modelData)

                        RoundKey {
                            size: 34
                            visible: item.hovered || item.selected
                            glyph: "\u{F0156}"
                            glyphSize: 17
                            onAccent: item.selected
                            onClicked: root.panel.removeTodo(item.modelData)
                        }
                    }
                }

                Label {
                    width: parent.width
                    height: root.m.row
                    visible: list.count === 0 && todos.draft === ""
                    leftPadding: 14
                    text: "Nothing to do. Type to add something."
                    font.pixelSize: root.m.body
                    color: Base16.subtext0
                }
            }

            SheetFoot {
                id: foot

                anchors.bottom: parent.bottom
                width: parent.width

                Row {
                    spacing: 20

                    KeyHint { key: "Enter"; label: todos.draft !== "" ? "adds it" : "checks off"; size: root.m.mono }
                    KeyHint { key: "Del"; label: "removes"; size: root.m.mono; visible: todos.draft === "" }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 16

                    Mono {
                        visible: todos.done > 0
                        text: `clear ${todos.done} done`
                        font.pixelSize: root.m.mono
                        font.underline: true
                        color: clearMouse.containsMouse ? Theme.accClock : Theme.fg

                        MouseArea {
                            id: clearMouse

                            anchors {
                                fill: parent
                                margins: -8
                            }
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Todos.clearDone()
                        }
                    }

                    Mono {
                        text: `${todos.open} open`
                        font.pixelSize: root.m.mono
                        color: Base16.subtext0
                    }
                }
            }
        }
    }

    component TodoLine: Rectangle {
        id: line

        property bool selected: false
        property bool done: false
        property string glyph: ""
        property string text: ""
        property string due: ""
        readonly property bool overdue: !done && due !== "" && due < Todos.today
        readonly property bool hovered: hover.hovered
        readonly property color ink: selected ? Theme.onAccent : done ? Base16.subtext0 : Theme.fg
        default property alias tail: tail.data

        signal clicked

        width: parent?.width ?? 0
        height: root.m.row
        radius: height / 2
        color: selected ? Theme.accClock : Qt.alpha(Base16.base05, hovered ? 0.06 : 0)

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: line.clicked()
        }

        Rectangle {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: line.done ? (line.selected ? Qt.alpha(Theme.onAccent, 0.2) : Theme.accClock) : "transparent"
            border.width: line.done ? 0 : 2
            border.color: line.selected ? Qt.alpha(Theme.onAccent, 0.55) : Qt.alpha(Base16.base05, 0.4)

            Sym {
                anchors.centerIn: parent
                text: line.glyph
                font.pixelSize: 18
                color: Theme.onAccent
            }
        }

        Label {
            x: 60
            width: end.x - x - 12
            height: parent.height
            text: line.text
            elide: Text.ElideRight
            font.pixelSize: root.m.name
            font.weight: line.selected ? Font.DemiBold : Font.Normal
            font.strikeout: line.done
            color: line.ink
        }

        Row {
            id: end

            anchors {
                right: parent.right
                rightMargin: 14
            }
            height: parent.height
            spacing: 14

            Mono {
                height: parent.height
                text: line.done ? "done" : root.panel.dueText(line.due)
                font.pixelSize: root.m.mono
                font.weight: line.overdue || line.due === Todos.today ? Font.Bold : Font.Normal
                color: line.selected ? Qt.alpha(Theme.onAccent, 0.8)
                    : line.overdue ? Theme.matchOnDark
                    : line.due === Todos.today && !line.done ? Theme.fg
                    : Base16.subtext0
            }

            Row {
                id: tail

                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
