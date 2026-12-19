import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

Item {
    id: root

    // the ringed day, as an ISO date
    property string selected: ""
    property int offset: 0
    readonly property var names: Qt.locale("de_DE")
    readonly property date today: clock.date
    readonly property int monthIndex: today.getFullYear() * 12 + today.getMonth() + offset
    readonly property int year: Math.floor(monthIndex / 12)
    readonly property int month: ((monthIndex % 12) + 12) % 12
    readonly property var cells: Duration.monthCells(year, month)
    readonly property real weekWidth: 34
    readonly property real dayWidth: (width - weekWidth) / 7
    readonly property real rowHeight: 41
    readonly property real gridTop: 36 + 28

    signal dayClicked(string iso)

    function show(iso) {
        const [y, m] = iso.split("-").map(Number);
        offset = y * 12 + m - 1 - today.getFullYear() * 12 - today.getMonth();
    }

    implicitHeight: gridTop + rowHeight * cells.length / 7

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    RowLayout {
        width: parent.width
        height: 32

        Blip {
            implicitHeight: 32
            glyph: "\u{F0141}"
            onClicked: root.offset -= 1
        }

        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: `${root.names.monthName(root.month)} ${root.year}`
            font.weight: Font.DemiBold

            // back to this month
            TapHandler {
                onTapped: root.offset = 0
            }
        }

        Blip {
            implicitHeight: 32
            glyph: "\u{F0142}"
            onClicked: root.offset += 1
        }
    }

    Repeater {
        model: 7

        delegate: Txt {
            required property int index

            x: root.weekWidth + index * root.dayWidth
            y: 38
            width: root.dayWidth
            height: 24
            horizontalAlignment: Text.AlignHCenter
            text: root.names.dayName((index + 1) % 7, Locale.ShortFormat).replace(".", "")
            font.pixelSize: 14
            color: Ink.dim
        }
    }

    Repeater {
        model: root.cells.length / 7

        delegate: Txt {
            required property int index

            y: root.gridTop + index * root.rowHeight
            width: root.weekWidth - 6
            height: 34
            horizontalAlignment: Text.AlignHCenter
            text: Duration.weekNumber(root.year, root.month, root.cells.slice(index * 7, index * 7 + 7).find(day => day !== null) ?? 1)
            font.pixelSize: 13
            color: Qt.tint(Ink.body, Qt.alpha(Ink.dim, 0.8))
        }
    }

    Repeater {
        model: root.cells.length

        delegate: Item {
            id: cell

            required property int index
            readonly property var day: root.cells[index] ?? null
            readonly property string iso: day !== null ? Todo.isoDate(root.year, root.month, day) : ""
            readonly property bool isToday: iso !== "" && iso === Todo.toIso(root.today)
            readonly property bool ringed: iso !== "" && iso === root.selected
            readonly property string mark: Todos.marks[iso] ?? ""

            x: root.weekWidth + index % 7 * root.dayWidth
            y: root.gridTop + Math.floor(index / 7) * root.rowHeight
            width: root.dayWidth
            height: root.rowHeight
            visible: day !== null

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34
                height: 34
                radius: 17
                color: cell.isToday ? Ink.accent : mouse.containsMouse ? Ink.wellHigh : "transparent"
                border.width: cell.ringed ? 2 : 0
                border.color: cell.isToday ? Theme.fg : Ink.accent

                Txt {
                    anchors.centerIn: parent
                    text: cell.day ?? ""
                    font.pixelSize: 15
                    font.weight: cell.isToday || cell.ringed ? Font.Bold : Font.Medium
                    color: cell.isToday ? Theme.onAccent : cell.index % 7 > 4 ? Ink.dim : Theme.fg
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 35
                visible: cell.mark !== ""
                width: cell.mark === "overdue" ? 12 : 5
                height: 5
                radius: 2.5
                color: cell.mark === "overdue" ? Theme.stCritical : Theme.fg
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
