import QtQuick
import qs.bar
import qs.notifications
import qs.theme
import "../../Todo.js" as Todo

// the to-dos and a line to add one; a day picked in the month, or a date typed at the end, is when it is due
Column {
    id: root

    required property var look
    property bool active: false
    property string picked: ""
    property real maxHeight: 400
    readonly property real k: look.k
    readonly property bool editing: field.activeFocus
    readonly property var typed: /^(.*\S)\s+(\d{1,2}\.\d{1,2}\.(?:\d{4}|\d{2})?)$/.exec(field.text.trim())
    readonly property string typedDue: (typed && Todo.parseDue(typed[2], Todos.today)) || ""
    readonly property string due: picked || typedDue
    readonly property int done: Todos.items.filter(item => item.done).length
    readonly property int open: Todos.items.length - done
    // -1 is the line to add one
    property int cursor: -1

    // the cursor went into the list
    signal released
    // done here: typing filters again
    signal quit
    signal tab(int direction)

    function focusField() {
        cursor = -1;
        field.forceActiveFocus();
    }

    function add() {
        const text = !picked && typedDue ? typed[1] : field.text.trim();
        if (text === "") return;
        Todos.add(text, due);
        field.clear();
        picked = "";
    }

    function moveCursor(delta) {
        const next = cursor < 0 ? (delta < 0 ? list.count - 1 : -1) : cursor + delta;
        if (next < 0 && cursor >= 0 && delta < 0) return;
        if (next < 0 || next >= list.count) {
            focusField();
        } else {
            cursor = next;
            list.positionViewAtIndex(next, ListView.Contain);
            released();
        }
    }

    // while the line to add one has no focus
    function key(event) {
        const item = Todos.sorted[cursor];
        if (event.key === Qt.Key_Up) moveCursor(-1);
        else if (event.key === Qt.Key_Down) moveCursor(1);
        else if (item && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) Todos.toggle(item.id);
        else if (item && event.key === Qt.Key_Delete) {
            Todos.remove(item.id);
            if (cursor >= Todos.items.length) focusField();
        } else if (/^[^\x00-\x20\x7f]/.test(event.text)) {
            focusField();
            field.insert(field.length, event.text);
        } else return false;
        return true;
    }

    spacing: 14 * k

    Tag {
        look: root.look
        title: "To do"
        note: `${root.open} open${root.done > 0 ? `, ${root.done} done` : ""}`
        action: root.done > 0 ? "Clear done" : ""
        onActed: Todos.clearDone()
    }

    Glass {
        look: root.look
        width: parent.width
        height: list.height + entry.height + 14 * root.k
        onClicked: root.focusField()

        ListView {
            id: list

            readonly property real rowH: 46 * root.k

            x: 7 * root.k
            y: 7 * root.k
            width: parent.width - 2 * x
            // whole rows only
            height: Math.min(count, Math.max(2, Math.floor((root.maxHeight - 130 * root.k) / rowH))) * rowH
            clip: contentHeight > height
            interactive: clip
            boundsBehavior: Flickable.StopAtBounds
            model: KeyedModel {
                items: Todos.sorted
                objectProp: "id"
            }

            displaced: Transition {
                NumberAnimation { property: "y"; duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index
                readonly property var item: Todos.items.find(t => t.id === modelData.id) ?? modelData
                readonly property bool overdue: !item.done && !!item.due && item.due < Todos.today
                readonly property bool today: !item.done && item.due === Todos.today
                readonly property bool current: root.active && root.cursor === index

                width: list.width
                height: list.rowH
                radius: 15 * root.k
                color: current ? Qt.alpha(Theme.accClock, 0.2) : hover.hovered ? Qt.alpha(Theme.fg, 0.08) : "transparent"
                border.width: current ? 3 : 0
                border.color: Theme.accClock

                HoverHandler {
                    id: hover
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: Todos.toggle(row.item.id)
                }

                Glyph {
                    id: check

                    x: 12 * root.k
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.item.done ? "\u{F05E0}" : "\u{F0130}"
                    size: 24 * root.k
                    color: row.item.done ? Theme.accClock : root.look.soft
                }

                Txt {
                    anchors {
                        left: check.right
                        leftMargin: 14 * root.k
                        right: due.left
                        rightMargin: 12 * root.k
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.item.text
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.look.px(18)
                    font.weight: Font.Normal
                    font.strikeout: row.item.done
                    color: row.item.done ? root.look.soft : root.look.ink
                }

                Txt {
                    id: due

                    anchors {
                        right: parent.right
                        rightMargin: (hover.hovered ? 46 : 14) * root.k
                        verticalCenter: parent.verticalCenter
                    }
                    text: Todo.dueLabel(row.item.due, Todos.today)
                    font.pixelSize: root.look.px(15)
                    font.weight: row.overdue || row.today ? Font.Bold : Font.Normal
                    color: row.overdue ? Theme.matchOnDark : row.today ? Theme.fg : root.look.soft
                }

                Rectangle {
                    anchors {
                        right: parent.right
                        rightMargin: 9 * root.k
                        verticalCenter: parent.verticalCenter
                    }
                    visible: hover.hovered
                    width: 30 * root.k
                    height: width
                    radius: 10 * root.k
                    color: Qt.alpha(Theme.fg, remove.containsMouse ? 0.2 : 0.08)

                    Glyph {
                        anchors.centerIn: parent
                        text: "\u{F0156}"
                        size: 16 * root.k
                    }

                    MouseArea {
                        id: remove

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Todos.remove(row.item.id)
                    }
                }
            }
        }

        Rectangle {
            id: entry

            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 7 * root.k
            }
            height: 50 * root.k
            radius: 15 * root.k
            color: Qt.alpha(Theme.fg, root.editing ? 0.1 : 0)
            border.width: root.editing ? 1 : 0
            border.color: Qt.alpha(Theme.fg, 0.2)

            Glyph {
                id: plus

                x: 13 * root.k
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0415}"
                size: 22 * root.k
                color: root.editing ? Theme.accClock : root.look.soft
            }

            TextInput {
                id: field

                anchors {
                    left: plus.right
                    leftMargin: 15 * root.k
                    right: chip.visible ? chip.left : parent.right
                    rightMargin: 12 * root.k
                    verticalCenter: parent.verticalCenter
                }
                clip: true
                maximumLength: 200
                color: root.look.ink
                selectionColor: Theme.accClock
                selectedTextColor: Theme.onAccent
                font.family: Theme.fontFamily
                font.pixelSize: root.look.px(18)
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
                cursorDelegate: Rectangle {
                    width: 3
                    radius: 1.5
                    color: Theme.accClock
                    visible: field.activeFocus
                }
                onAccepted: root.add()
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        if (text === "" && root.picked === "") root.quit();
                        text = "";
                        root.picked = "";
                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        root.tab(event.key === Qt.Key_Tab ? 1 : -1);
                    } else if (event.key === Qt.Key_Up) {
                        root.moveCursor(-1);
                    } else {
                        return;
                    }
                    event.accepted = true;
                }

                Txt {
                    visible: field.text === ""
                    text: "Add a to-do"
                    font.pixelSize: root.look.px(18)
                    font.weight: Font.Normal
                    color: root.look.soft
                }
            }

            Rectangle {
                id: chip

                anchors {
                    right: parent.right
                    rightMargin: 8 * root.k
                    verticalCenter: parent.verticalCenter
                }
                visible: root.due !== ""
                width: label.implicitWidth + 26 * root.k
                height: 34 * root.k
                radius: 12 * root.k
                color: Theme.accClock

                Txt {
                    id: label

                    anchors.centerIn: parent
                    text: root.due ? new Date(`${root.due}T12:00`).toLocaleDateString(Qt.locale("de_DE"), "ddd d. MMM").replace(/\.(?= \d)/, "") + (root.picked ? "  ✕" : "") : ""
                    font.pixelSize: root.look.px(15)
                    font.weight: Font.Bold
                    color: Theme.onAccent
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.picked = ""
                }
            }
        }
    }
}
