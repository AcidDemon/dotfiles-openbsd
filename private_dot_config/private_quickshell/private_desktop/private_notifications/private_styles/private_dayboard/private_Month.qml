import QtQuick
import qs.bar
import qs.theme
import "../../Duration.js" as Duration
import "../../Todo.js" as Todo

// the month on a card; a day can be picked for a to-do
Column {
    id: root

    required property var look
    property bool active: false
    property string picked: ""
    readonly property real k: look.k
    readonly property var german: Qt.locale("de_DE")
    readonly property var now: Todos.today.split("-").map(Number)
    property int offset: 0
    readonly property int monthIndex: now[0] * 12 + now[1] - 1 + offset
    readonly property int year: Math.floor(monthIndex / 12)
    readonly property int month: monthIndex % 12
    // days of the week before the first
    readonly property int lead: (new Date(year, month, 1).getDay() + 6) % 7

    signal dayPicked(string iso)

    function step(days) {
        const iso = Todo.addDays(picked || Todos.today, days);
        const to = iso.split("-").map(Number);
        offset = to[0] * 12 + to[1] - now[0] * 12 - now[1];
        picked = iso;
    }

    function key(event) {
        const days = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -7, [Qt.Key_Down]: 7 }[event.key];
        if (days) step(days);
        else if (event.key === Qt.Key_PageUp) offset -= 1;
        else if (event.key === Qt.Key_PageDown) offset += 1;
        else if (event.key === Qt.Key_Home) offset = 0;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) dayPicked(picked || Todos.today);
        else return false;
        return true;
    }

    spacing: 14 * k

    Item {
        width: parent.width
        height: title.height

        // a near miss between the keys must not close the board
        MouseArea {
            anchors.fill: parent
            onClicked: root.look.bare()
        }

        Tag {
            id: title

            look: root.look
            title: `${root.german.standaloneMonthName(root.month)} ${root.year}`
            note: root.offset === 0 ? `KW ${Duration.weekNumber(root.now[0], root.now[1] - 1, root.now[2])}` : ""
            action: root.offset === 0 ? "" : "Today"
            onActed: root.offset = 0
        }

        Row {
            anchors.right: parent.right
            spacing: 8 * root.k

            Repeater {
                model: [["\u{F0141}", -1], ["\u{F0142}", 1]]

                delegate: Glass {
                    id: turn

                    required property var modelData

                    look: root.look
                    width: 44 * root.k
                    height: width
                    radius: width / 2
                    onClicked: root.offset += modelData[1]

                    Glyph {
                        anchors.centerIn: parent
                        text: turn.modelData[0]
                        size: 24 * root.k
                    }
                }
            }
        }
    }

    Glass {
        look: root.look
        width: parent.width
        height: grid.implicitHeight + 28 * root.k

        MouseArea {
            property int wheelRest: 0

            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: event => {
                wheelRest += event.angleDelta.y;
                const steps = Math.trunc(wheelRest / 120);
                wheelRest -= steps * 120;
                root.offset -= steps;
            }
        }

        Grid {
            id: grid

            readonly property real weekW: 58 * root.k
            readonly property real dayW: (root.width - 28 * root.k - weekW) / 7

            x: 14 * root.k
            y: 14 * root.k
            columns: 8

            Repeater {
                model: ["", 1, 2, 3, 4, 5, 6, 0]

                delegate: Txt {
                    required property var modelData

                    width: modelData === "" ? grid.weekW : grid.dayW
                    height: 34 * root.k
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData === "" ? "" : root.german.dayName(modelData, Locale.ShortFormat).replace(".", "")
                    font.pixelSize: root.look.px(15)
                    color: root.look.soft
                }
            }

            Repeater {
                model: 48

                delegate: Item {
                    id: cell

                    required property int index
                    readonly property bool week: index % 8 === 0
                    readonly property int day: Math.floor(index / 8) * 7 + (week ? 1 : index % 8) - root.lead
                    readonly property date date: new Date(root.year, root.month, day)
                    readonly property string iso: week ? "" : Todo.toIso(date)
                    readonly property bool today: iso === Todos.today
                    readonly property bool picked: !week && (root.picked ? iso === root.picked : root.active && today)
                    readonly property bool outside: date.getMonth() !== root.month
                    readonly property string mark: Todos.marks[iso] ?? ""

                    width: week ? grid.weekW : grid.dayW
                    height: 54 * root.k

                    Rectangle {
                        anchors {
                            fill: parent
                            margins: 2 * root.k
                        }
                        visible: !cell.week
                        radius: 17 * root.k
                        color: cell.today ? Theme.accClock : cell.picked ? Qt.alpha(Theme.accClock, 0.2) : mouse.containsMouse ? Qt.alpha(Theme.fg, 0.1) : "transparent"

                        Rectangle {
                            anchors {
                                fill: parent
                                // on today's own accent the ring needs a gap to show
                                margins: cell.today ? 3 : 0
                            }
                            visible: cell.picked
                            radius: parent.radius - anchors.margins
                            color: "transparent"
                            border.width: cell.today ? 2 : 3
                            border.color: cell.today ? Theme.onAccent : Theme.accClock
                        }
                    }

                    Txt {
                        anchors.centerIn: parent
                        text: cell.week ? `KW${Duration.weekNumber(root.year, root.month, cell.day)}` : cell.date.getDate()
                        font.pixelSize: cell.week ? root.look.px(14) : root.look.px(21)
                        font.weight: cell.today ? Font.ExtraBold : Font.Normal
                        color: cell.today ? Theme.onAccent : cell.week || cell.index % 8 > 5 ? root.look.soft : root.look.ink
                        opacity: cell.outside && !cell.week ? 0.45 : 1
                    }

                    Rectangle {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            bottom: parent.bottom
                            bottomMargin: 7 * root.k
                        }
                        visible: cell.mark !== ""
                        width: 6 * root.k
                        height: width
                        radius: width / 2
                        color: cell.today ? Theme.onAccent : cell.mark === "overdue" ? Theme.matchOnDark : Theme.fg
                    }

                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        enabled: !cell.week
                        hoverEnabled: true
                        onClicked: root.dayPicked(cell.iso)
                    }
                }
            }
        }
    }
}
