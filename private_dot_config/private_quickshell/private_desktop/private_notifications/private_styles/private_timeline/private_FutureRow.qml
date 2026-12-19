import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "River.js" as River

// One row above now: a gap or a to-do at its due date.
Item {
    id: root

    required property var modelData
    required property var g
    property var weekdays: []
    property bool selected: false
    readonly property var todo: modelData.todo ?? null
    readonly property bool done: todo?.done ?? false
    readonly property bool overdue: modelData.overdue ?? false
    readonly property bool today: !done && todo?.due === Todos.today

    signal toggled

    implicitHeight: todo ? 34 : modelData.height

    NumberAnimation on opacity {
        from: 0
        to: 1
        duration: Theme.animNormal
    }

    Ruler {
        anchors.fill: parent
        g: root.g
        node: !root.todo ? "break" : root.overdue ? "overdue" : root.today ? "today" : "todo"
        nodeY: root.height / 2
        dashed: true
        label: root.todo ? River.dayLabel(root.todo.due, Todos.today, root.weekdays) : root.modelData.label
        strong: root.today || root.overdue
        tone: root.overdue ? Theme.stCritical : root.today ? Theme.accClock : root.todo && !root.done ? Base16.subtext0 : Theme.fgDim
    }

    Rectangle {
        x: root.g.pad
        y: 2
        visible: root.todo !== null
        width: root.g.content
        height: 30
        radius: 8
        color: root.selected || hover.hovered ? Qt.tint(Base16.base00, Qt.alpha(Theme.accClock, root.selected ? 0.12 : 0.05)) : "transparent"
        border.width: root.selected ? 2 : 0
        border.color: Theme.accClock

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.toggled()
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 12
                rightMargin: 4
            }
            spacing: 10

            Glyph {
                text: root.done ? "\u{F0135}" : "\u{F0131}"
                size: 20
                color: root.done || root.today ? Theme.accClock : root.overdue ? Theme.stCritical : Base16.subtext0
            }

            Txt {
                Layout.fillWidth: true
                text: root.todo?.text ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.g.body
                font.strikeout: root.done
                color: root.done ? Theme.fgDim : Theme.fg
            }

            Txt {
                visible: root.overdue
                text: "Overdue"
                font.pixelSize: root.g.label
                font.weight: Font.Bold
                color: Theme.stCritical
            }

            Btn {
                implicitHeight: 24
                opacity: root.selected || hover.hovered ? 1 : 0
                size: 12
                primary: true
                glyph: "\u{F0156}"
                onClicked: Todos.remove(root.todo.id)
            }
        }
    }
}
