import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

Plate {
    id: root

    property bool compact: false
    // the day picked as a to-do's due date
    property string picked: ""
    property int offset: 0
    readonly property var german: Qt.locale("de_DE")
    readonly property date today: clock.date
    readonly property int monthIndex: today.getFullYear() * 12 + today.getMonth() + offset
    readonly property int year: Math.floor(monthIndex / 12)
    readonly property int month: monthIndex % 12
    readonly property var cells: Duration.monthCells(year, month)
    readonly property int weeks: cells.length / 7
    readonly property real weekColumn: compact ? 30 : 34
    readonly property real cellWidth: (width - 24 - weekColumn - 14) / 7
    readonly property real gridTop: 12 + 32 + 9
    readonly property real cellHeight: (height - 12 - gridTop - 22 - 2 * weeks) / weeks

    signal dayClicked(string iso)

    function cellX(column) {
        return 12 + weekColumn + 2 + column * (cellWidth + 2);
    }

    function cellY(row) {
        return gridTop + 22 + 2 + row * (cellHeight + 2);
    }

    // a day picked by keyboard can lie in another month
    onPickedChanged: {
        if (picked === "") return;
        const parts = picked.split("-").map(Number);
        offset = parts[0] * 12 + parts[1] - 1 - today.getFullYear() * 12 - today.getMonth();
    }

    kind: "well"
    radius: 16

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    Row {
        x: 12
        y: 12
        height: 32
        spacing: 9

        Disp {
            id: monthName

            anchors.verticalCenter: parent.verticalCenter
            size: root.compact ? 34 : 38
            text: root.german.monthName(root.month)
        }

        Disp {
            anchors {
                baseline: monthName.baseline
                baselineOffset: -1
            }
            size: root.compact ? 20 : 22
            weight: 450
            text: root.year
            color: Kit.text2
        }
    }

    // back to today
    MouseArea {
        x: 12
        y: 12
        width: parent.width - 24 - 72
        height: 32
        onClicked: root.offset = 0
    }

    Row {
        anchors {
            right: parent.right
            rightMargin: 12
        }
        y: 13
        spacing: 6

        Key {
            glyph: "\u{F0141}"
            onClicked: root.offset -= 1
        }

        Key {
            glyph: "\u{F0142}"
            onClicked: root.offset += 1
        }
    }

    Repeater {
        model: [1, 2, 3, 4, 5, 6, 0]

        delegate: Mono {
            required property int modelData
            required property int index

            x: root.cellX(index)
            y: root.gridTop
            width: root.cellWidth
            height: 22
            horizontalAlignment: Text.AlignHCenter
            text: root.german.dayName(modelData, Locale.ShortFormat).replace(".", "")
            font.pixelSize: 12
            color: Kit.text3
        }
    }

    Repeater {
        model: root.weeks

        delegate: Mono {
            required property int index

            x: 12
            y: root.cellY(index)
            width: root.weekColumn
            height: root.cellHeight
            horizontalAlignment: Text.AlignHCenter
            text: Duration.weekNumber(root.year, root.month, root.cells.slice(index * 7, index * 7 + 7).find(day => day !== null) ?? 1)
            font.pixelSize: 12
            color: Kit.text3
        }
    }

    Repeater {
        model: root.cells.length

        delegate: Item {
            id: cell

            required property int index
            readonly property var day: root.cells[index] ?? null
            readonly property string iso: day === null ? "" : Todo.isoDate(root.year, root.month, day)
            readonly property bool today: iso === Todos.today
            readonly property string mark: Todos.marks[iso] ?? ""

            x: root.cellX(index % 7)
            y: root.cellY(Math.floor(index / 7))
            width: root.cellWidth
            height: root.cellHeight
            visible: day !== null

            Plate {
                anchors.centerIn: parent
                width: parent.width
                height: Math.min(parent.height, 50)
                visible: cell.today || mouse.containsMouse
                radius: 9
                kind: cell.today ? "lit" : "key"
                hovered: cell.today && mouse.containsMouse
                pressed: mouse.pressed
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.min(parent.height, 50)
                visible: cell.iso !== "" && cell.iso === root.picked
                radius: 9
                color: "transparent"
                border.width: 2
                border.color: cell.today ? Kit.text : Kit.accent
            }

            Disp {
                readonly property bool past: cell.iso < Todos.today

                anchors.centerIn: parent
                size: root.compact ? 18 : 19
                stretch: 75
                weight: cell.today ? 800 : past ? 450 : 620
                text: cell.day ?? ""
                color: cell.today ? Kit.litInk : past ? Kit.text3 : Kit.text
            }

            Rectangle {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: Math.min(parent.height, 50) / 2 - (root.compact ? 6 : 8)
                }
                visible: cell.mark !== ""
                width: root.compact ? 4 : 5
                height: width
                radius: width / 2
                color: cell.today ? Kit.litInk : cell.mark === "overdue" ? Theme.stCritical : Kit.accent
            }

            MouseArea {
                id: mouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.dayClicked(cell.iso)
            }
        }
    }
}
