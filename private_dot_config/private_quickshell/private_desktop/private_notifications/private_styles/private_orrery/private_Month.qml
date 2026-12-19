import QtQuick
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

Column {
    id: root

    // months since year 0
    required property int at
    property string selected
    property bool roomy: true
    readonly property var german: Qt.locale("de_DE")
    readonly property int year: Math.floor(at / 12)
    readonly property int month: at % 12
    readonly property var cells: Duration.monthCells(year, month)
    // six weeks share the space of five, so the card never changes its height
    readonly property real weeksH: roomy ? 180 : 160
    readonly property real cellH: weeksH / Math.max(5, cells.length / 7)

    signal picked(string iso)
    signal turned(int months)
    signal home

    Item {
        width: parent.width
        height: 30

        Name {
            anchors.verticalCenter: parent.verticalCenter
            text: `${root.german.monthName(root.month)} ${root.year}`
            color: title.containsMouse ? Look.accent : Look.strong
            font.pixelSize: 20

            MouseArea {
                id: title

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.home()
            }
        }

        Row {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 8

            Round {
                glyph: "\u{F0141}"
                onClicked: root.turned(-1)
            }

            Round {
                glyph: "\u{F0142}"
                onClicked: root.turned(1)
            }
        }
    }

    Item {
        width: parent.width
        height: 34 + root.weeksH

        Row {
            y: 8

            Repeater {
                model: ["KW"].concat([1, 2, 3, 4, 5, 6, 0].map(day => root.german.dayName(day, Locale.ShortFormat).replace(".", "")))

                delegate: Mono {
                    required property string modelData
                    required property int index

                    width: index === 0 ? 40 : 50
                    height: 26
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData
                    font.pixelSize: 13
                }
            }
        }

        Repeater {
            model: root.cells.length / 7

            delegate: Mono {
                required property int index

                y: 34 + index * root.cellH
                width: 40
                height: root.cellH
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: Duration.weekNumber(root.year, root.month, root.cells.slice(index * 7, index * 7 + 7).find(day => day !== null) ?? 1)
                font.pixelSize: 13
            }
        }

        Repeater {
            model: root.cells.length

            delegate: Item {
                id: cell

                required property int index
                readonly property var day: root.cells[index] ?? null
                readonly property string iso: day === null ? "" : Todo.isoDate(root.year, root.month, day)
                readonly property bool today: iso !== "" && iso === Todos.today
                readonly property string mark: Todos.marks[iso] ?? ""

                x: 40 + index % 7 * 50
                y: 34 + Math.floor(index / 7) * root.cellH
                width: 50
                height: root.cellH
                visible: day !== null

                Rectangle {
                    anchors.centerIn: parent
                    width: 42
                    height: Math.min(34, root.cellH)
                    radius: height / 2
                    color: cell.today ? Look.accent : area.containsMouse ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : "transparent"
                    border.width: cell.iso !== "" && cell.iso === root.selected ? 2 : 0
                    border.color: cell.today ? Look.strong : Look.accent
                }

                Mono {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: cell.mark !== "" ? -2 : 0
                    text: cell.day ?? ""
                    color: cell.today ? Theme.onAccent : cell.index % 7 > 4 ? Look.dim : Base16.base05
                    font.pixelSize: 15
                    font.weight: cell.today || cell.iso === root.selected ? Font.Bold : Font.Normal
                }

                // open to-dos; an overdue day gets a bar, so it also reads without colour
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 + 8
                    visible: cell.mark !== ""
                    width: cell.mark === "overdue" ? 12 : 5
                    height: cell.mark === "overdue" ? 3 : 5
                    radius: height / 2
                    color: cell.today ? Theme.onAccent : cell.mark === "overdue" ? Theme.stCritical : Look.accent
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cell.iso)
                }
            }
        }

        Mono {
            x: 416
            y: 42
            width: parent.width - x
            visible: root.roomy
            text: "Click a day to set the due date. Dots mark days with open to-dos."
            wrapMode: Text.Wrap
            lineHeight: 1.25
            font.pixelSize: 13
        }
    }
}
