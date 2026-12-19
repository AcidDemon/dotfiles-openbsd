import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.theme

Item {
    id: root

    property int mode: 0
    property int offset: 0
    required property date today
    // a larger month with a disc on today; the year stays small to fit the screen
    property bool roomy: false
    // without its own heading and margins, the weeks first
    property bool bare: false
    readonly property bool quiet: roomy || Theme.light || Base16.muted
    readonly property bool big: roomy && mode === 0

    readonly property var deLocale: Qt.locale("de_DE")
    readonly property int cellWidth: big ? 46 : 28
    readonly property int cellHeight: big ? 40 : 22
    readonly property int padX: bare ? 0 : roomy ? 22 : 10
    readonly property int padY: bare ? 0 : roomy ? 16 : 8
    readonly property int monthIndex: today.getFullYear() * 12 + today.getMonth() + offset
    readonly property int shownYear: mode === 1 ? today.getFullYear() + offset : Math.floor(monthIndex / 12)

    component Label: Txt {
        font.pixelSize: root.big ? 16 : 14
        renderType: root.bare ? Text.QtRendering : Text.NativeRendering
        horizontalAlignment: Text.AlignHCenter
    }

    component MonthBlock: ColumnLayout {
        id: block

        required property int year
        required property int month
        property bool withYear: false
        // the grid starts with the week before when the 1st is a Monday
        readonly property int lead: new Date(year, month, 1).getDay() === 1 ? 1 : 0
        readonly property int weeks: Math.ceil((((new Date(year, month, 1).getDay() + 6) % 7) + new Date(year, month + 1, 0).getDate()) / 7)

        spacing: 2

        Label {
            Layout.fillWidth: true
            visible: !root.bare || !block.withYear
            text: root.deLocale.monthName(block.month) + (block.withYear ? ` ${block.year}` : "")
            color: Base16.muted ? Theme.accClock : Base16.base07
            font.bold: true
        }

        RowLayout {
            spacing: 8
            layoutDirection: root.bare ? Qt.RightToLeft : Qt.LeftToRight

            ColumnLayout {
                spacing: 0

                DayOfWeekRow {
                    Layout.preferredWidth: 7 * root.cellWidth
                    Layout.preferredHeight: root.cellHeight
                    locale: root.deLocale
                    spacing: 0
                    padding: 0

                    delegate: Label {
                        required property var model

                        text: model.shortName.replace(".", "")
                        color: root.quiet ? Theme.fgDim : Base16.base0A
                        font.bold: true
                    }
                }

                MonthGrid {
                    id: grid

                    Layout.preferredWidth: 7 * root.cellWidth
                    Layout.preferredHeight: 6 * root.cellHeight
                    month: block.month
                    year: block.year
                    locale: root.deLocale
                    spacing: 0
                    padding: 0

                    delegate: Label {
                        required property var model

                        readonly property bool isToday: model.year === root.today.getFullYear()
                            && model.month === root.today.getMonth()
                            && model.day === root.today.getDate()

                        opacity: model.month === grid.month ? 1 : 0
                        text: model.day
                        color: !isToday ? Theme.fg : root.big ? Theme.onAccent : Base16.base0D
                        font.bold: isToday
                        font.underline: isToday && !root.big

                        Rectangle {
                            visible: root.big && parent.isToday
                            z: -1
                            anchors.centerIn: parent
                            width: 38
                            height: 38
                            radius: root.bare ? 11 : 19
                            color: Theme.accClock
                        }
                    }
                }
            }

            WeekNumberColumn {
                Layout.alignment: Qt.AlignBottom
                Layout.preferredWidth: root.big ? 52 : 44
                Layout.preferredHeight: 6 * root.cellHeight
                month: block.month
                year: block.year
                locale: root.deLocale
                spacing: 0
                padding: 0

                delegate: Label {
                    required property var model
                    required property int index

                    opacity: index >= block.lead && index < block.lead + block.weeks ? 1 : 0
                    text: "KW" + model.weekNumber
                    color: root.quiet ? Theme.fgDim : Base16.base0C
                    font.bold: true
                }
            }
        }
    }

    implicitWidth: (mode === 1 ? yearView.implicitWidth : monthView.implicitWidth) + 2 * padX
    implicitHeight: (mode === 1 ? yearView.implicitHeight : monthView.implicitHeight) + 2 * padY

    MonthBlock {
        id: monthView

        x: root.padX
        y: root.padY
        visible: root.mode === 0
        year: Math.floor(root.monthIndex / 12)
        month: ((root.monthIndex % 12) + 12) % 12
        withYear: true
    }

    ColumnLayout {
        id: yearView

        x: root.padX
        y: root.padY
        visible: root.mode === 1
        spacing: 6

        Label {
            Layout.fillWidth: true
            visible: !root.bare
            text: root.shownYear
            color: Base16.muted ? Theme.accClock : Base16.base07
            font.bold: true
        }

        GridLayout {
            columns: 3
            columnSpacing: 16
            rowSpacing: 8

            Repeater {
                model: root.mode === 1 ? 12 : 0

                delegate: MonthBlock {
                    required property int index

                    year: root.shownYear
                    month: index
                }
            }
        }
    }
}
