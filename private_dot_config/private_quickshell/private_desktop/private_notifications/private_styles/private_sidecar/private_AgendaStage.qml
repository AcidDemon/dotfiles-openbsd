import QtQuick
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

// the month with the days that have to-dos, and the chosen day under it
Column {
    id: root

    required property var sc
    readonly property var g: sc.g
    readonly property int year: Math.floor(sc.month / 12)
    readonly property int month: sc.month % 12
    // days since the Monday the first week starts on
    readonly property int leading: (new Date(year, month, 1).getDay() + 6) % 7
    readonly property var deLocale: Qt.locale("de_DE")
    readonly property real gap: g.compact ? 4 : 8
    readonly property real weekWidth: g.compact ? 26 : 40
    readonly property real cellWidth: Math.floor((width - weekWidth) / 7 - gap)
    // the selected one first, then the rest of its day
    readonly property var due: {
        const id = sc.row?.check;
        return Todos.sorted.filter(item => item.id === id).concat(Todos.sorted.filter(item => item.due === sc.day && item.id !== id));
    }

    width: sc.contentWidth

    Item {
        width: parent.width
        height: name.implicitHeight + (root.g.compact ? 16 : 24)

        Title {
            id: name

            text: root.deLocale.standaloneMonthName(root.month)
            font.pixelSize: root.g.compact ? 50 : 112
        }

        Txt {
            anchors {
                left: name.right
                leftMargin: root.g.compact ? 12 : 20
                baseline: name.baseline
            }
            text: root.year
            font.pixelSize: root.g.compact ? 18 : 34
            font.weight: Font.Normal
            color: root.sc.dim
        }

        Row {
            anchors {
                right: parent.right
                bottom: name.bottom
                bottomMargin: root.g.compact ? 8 : 18
            }
            spacing: 8

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 10
                visible: !root.g.compact
                text: "PgUp PgDn Home"
                font.pixelSize: 12
                font.weight: Font.Normal
                color: root.sc.dim
            }

            IconKey {
                size: root.g.compact ? 30 : 34
                glyph: "\u{F0141}"
                onClicked: root.sc.month -= 1
            }

            IconKey {
                size: root.g.compact ? 30 : 34
                glyph: "\u{F00F6}"
                onClicked: root.sc.chooseDay(Todos.today)
            }

            IconKey {
                size: root.g.compact ? 30 : 34
                glyph: "\u{F0142}"
                onClicked: root.sc.month += 1
            }
        }
    }

    Row {
        x: root.weekWidth + root.gap
        spacing: root.gap
        bottomPadding: 6

        Repeater {
            model: [1, 2, 3, 4, 5, 6, 0]

            delegate: Txt {
                required property int modelData

                width: root.cellWidth
                leftPadding: root.g.compact ? 0 : 14
                horizontalAlignment: root.g.compact ? Text.AlignHCenter : Text.AlignLeft
                text: root.deLocale.dayName(modelData, Locale.ShortFormat).replace(".", "")
                font.pixelSize: 13
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }
    }

    Repeater {
        model: 6

        delegate: Row {
            id: week

            required property int index

            spacing: root.gap
            bottomPadding: root.gap

            Txt {
                width: root.weekWidth
                height: root.g.cellH
                verticalAlignment: root.g.compact ? Text.AlignVCenter : Text.AlignTop
                topPadding: root.g.compact ? 0 : 14
                text: Duration.weekNumber(root.year, root.month, week.index * 7 + 1 - root.leading)
                font.pixelSize: 13
                font.weight: Font.Normal
                color: root.sc.dim
            }

            Repeater {
                model: 7

                delegate: Rectangle {
                    id: cell

                    required property int index
                    readonly property date date: new Date(root.year, root.month, week.index * 7 + index + 1 - root.leading)
                    readonly property string iso: Todo.toIso(date)
                    readonly property bool inside: date.getMonth() === root.month
                    readonly property bool today: iso === Todos.today
                    readonly property bool chosen: iso === root.sc.day
                    readonly property string mark: Todos.marks[iso] ?? ""
                    readonly property color fill: chosen ? root.sc.accent : inside ? root.sc.card : root.sc.stageBg
                    readonly property color ink: chosen ? Theme.onAccent : !inside ? Base16.overlay0 : index > 4 && !today ? root.sc.dim : Theme.fg

                    width: root.cellWidth
                    height: root.g.cellH
                    radius: root.g.compact ? 10 : 14
                    color: dayMouse.containsMouse && !chosen ? Qt.tint(fill, Qt.alpha(Theme.fg, 0.08)) : fill
                    border.width: today && !chosen ? 2 : 0
                    border.color: root.sc.accent

                    Txt {
                        x: root.g.compact ? (parent.width - width) / 2 : 14
                        y: root.g.compact ? (parent.height - height) / 2 - 3 : 9
                        text: cell.date.getDate()
                        font.pixelSize: root.g.compact ? 16 : 20
                        font.weight: cell.today || cell.chosen ? Font.Bold : Font.Normal
                        color: cell.ink
                    }

                    // overdue days carry a longer mark, not only another colour
                    Rectangle {
                        x: root.g.compact ? (parent.width - width) / 2 : parent.width - width - 13
                        y: root.g.compact ? parent.height - 11 : 17
                        visible: cell.mark !== ""
                        width: cell.mark === "overdue" ? 18 : 8
                        height: root.g.compact ? 5 : 8
                        radius: 4
                        color: cell.chosen ? Theme.onAccent : cell.mark === "overdue" ? Theme.stCritical : root.sc.accent
                    }

                    Txt {
                        x: 14
                        y: parent.height - height - 8
                        width: parent.width - 22
                        visible: !root.g.compact
                        text: cell.mark !== "" ? Todos.sorted.find(item => !item.done && item.due === cell.iso)?.text ?? "" : cell.today ? "today" : ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 12
                        color: cell.chosen ? Theme.onAccent : cell.mark !== "" ? Theme.fg : root.sc.accent
                    }

                    MouseArea {
                        id: dayMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        // a second click takes the date off again
                        onClicked: root.sc.chooseDay(cell.chosen ? "" : cell.iso)
                    }
                }
            }
        }
    }

    Row {
        topPadding: root.g.compact ? 18 : 26
        bottomPadding: 10
        spacing: 10

        Glyph {
            anchors.verticalCenter: dayLine.verticalCenter
            text: "\u{F00ED}"
            size: 16
            color: root.sc.dim
        }

        Txt {
            id: dayLine

            readonly property date date: root.sc.dateOf(root.sc.day || Todos.today)

            text: root.sc.day ? `${root.sc.longDate(date)}, KW ${Duration.weekNumber(date.getFullYear(), date.getMonth(), date.getDate())}, ${root.sc.relative(root.sc.day)}` : "No date"
            font.pixelSize: 14
            font.weight: Font.Normal
            color: root.sc.dim
        }
    }

    Repeater {
        model: root.due.length > 0 ? root.due.slice(0, 3) : [{ text: "Nothing to do" }]

        delegate: Txt {
            required property var modelData

            width: root.width
            text: modelData.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            bottomPadding: 4
            font.pixelSize: root.g.compact ? 18 : 24
            font.weight: Font.Normal
            font.strikeout: modelData.done ?? false
            color: root.due.length > 0 && !modelData.done && modelData.id === root.sc.row?.check ? Theme.fg : root.sc.dim
        }
    }
}
