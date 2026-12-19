import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../../launcher/styles/sidecar"

// one row of the list column, whatever the page lists, with its section heading when it starts one.
// Fields: key, title and, where they apply, section, icon or glyph, lines, side, critical, quiet,
// check, done, meter, on, hint, locked, alert, now, closable
Item {
    id: row

    required property var modelData
    required property int index
    required property var sc
    readonly property var g: sc.g
    readonly property bool selected: sc.row?.key === modelData.key
    readonly property var lines: modelData.lines ?? []
    readonly property real heading: modelData.section ? g.sectH : 0
    readonly property real body: modelData.quiet ? g.quietH
        : lines.length === 0 ? g.lineH
        : g.rowH + (lines.length - 1) * g.stackH
    readonly property color ink: selected ? Theme.onAccent : Theme.fg
    readonly property color soft: selected ? Qt.tint(Theme.onAccent, Qt.alpha(sc.accent, 0.22)) : sc.dim
    property real drift: 8
    property real slide: 0
    property bool leaving: false

    // into the rail; what it stands for goes once it is there
    function leave(done) {
        leaving = true;
        leaveAnim.done = done;
        leaveAnim.start();
    }

    width: g.list
    height: heading + body
    opacity: 0

    // rows fade in place, staggered, instead of a view transition that can strand them at 0
    SequentialAnimation {
        running: true

        PauseAnimation { duration: Math.max(0, Math.min(row.index, 12)) * 12 }

        ParallelAnimation {
            NumberAnimation { target: row; property: "opacity"; to: 1; duration: 180 }
            NumberAnimation { target: row; property: "drift"; to: 0; duration: 240; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: leaveAnim

        property var done

        NumberAnimation { target: row; property: "slide"; to: row.g.list; duration: 160; easing.type: Easing.InCubic }
        ScriptAction {
            script: {
                leaveAnim.done();
                // a message that came in meanwhile keeps the row
                row.slide = 0;
                row.leaving = false;
            }
        }
    }

    Row {
        x: row.g.lpad
        y: row.g.sectH - height - 8
        visible: row.heading > 0
        spacing: 10

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: row.modelData.section?.glyph ?? ""
            size: 15
            color: row.modelData.section?.critical ? Theme.stCritical : row.sc.dim
        }

        Txt {
            text: row.modelData.section?.label ?? ""
            textFormat: Text.PlainText
            font.pixelSize: 13
            font.weight: row.modelData.section?.critical ? Font.DemiBold : Font.Normal
            color: row.modelData.section?.critical ? Theme.stCritical : row.sc.dim
        }

        Txt {
            text: row.modelData.section?.count ?? ""
            textFormat: Text.PlainText
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }

    Item {
        id: content

        x: row.slide
        y: row.heading
        width: row.g.list
        height: row.body
        opacity: row.modelData.locked ? 0.45 : 1

        Rectangle {
            anchors {
                fill: parent
                leftMargin: 8
                rightMargin: 14
            }
            radius: 14
            color: Qt.tint(row.sc.listBg, Qt.alpha(Theme.fg, 0.05))
            visible: hover.hovered && !row.selected
        }

        // a critical one is also marked on the rail's edge
        Rectangle {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            visible: row.modelData.critical ?? false
            width: 5
            height: 30
            topLeftRadius: 4
            bottomLeftRadius: 4
            color: Theme.stCritical
        }

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => row.sc.clickRow(row.modelData, event.button === Qt.RightButton)
            onDoubleClicked: row.sc.runRow(row.modelData)
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: row.g.lpad
                rightMargin: 30
            }
            spacing: row.g.compact ? 14 : 18
            transform: Translate { y: row.drift }

            Item {
                Layout.preferredWidth: row.g.rowI
                Layout.preferredHeight: row.g.rowI
                visible: row.modelData.icon !== undefined || row.modelData.glyph !== undefined

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: row.modelData.quiet ? Math.round(row.g.rowI * 0.7) : row.g.rowI
                    source: row.modelData.icon ?? ""
                }

                Glyph {
                    anchors.centerIn: parent
                    visible: !row.modelData.icon
                    text: row.modelData.glyph ?? ""
                    size: row.g.compact ? 22 : 26
                    color: row.modelData.done && !row.selected ? row.sc.accent : row.soft
                }

                MouseArea {
                    anchors {
                        fill: parent
                        margins: -8
                    }
                    enabled: row.modelData.check !== undefined
                    onClicked: Todos.toggle(row.modelData.check)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: row.g.compact ? 3 : 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Txt {
                        Layout.fillWidth: !row.modelData.quiet
                        Layout.maximumWidth: row.modelData.quiet ? row.g.list * 0.5 : Number.POSITIVE_INFINITY
                        text: row.modelData.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: row.modelData.quiet ? 14 : row.g.compact ? 15 : 17
                        font.weight: row.selected ? Font.DemiBold : Font.Normal
                        font.strikeout: row.modelData.done ?? false
                        color: (row.modelData.quiet || row.modelData.done) && !row.selected ? row.sc.dim : row.ink
                    }

                    // low urgency stays on one line
                    Txt {
                        Layout.fillWidth: true
                        visible: row.modelData.quiet ?? false
                        text: row.lines[0] ?? ""
                        textFormat: Text.StyledText
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: 14
                        font.weight: Font.Normal
                        color: row.soft
                    }

                    Glyph {
                        Layout.rightMargin: -6
                        visible: row.modelData.alert ?? false
                        text: "\u{F0026}"
                        size: 15
                        color: row.selected ? Theme.onAccent : Theme.stCritical
                    }

                    Item {
                        implicitWidth: Math.max(side.implicitWidth, close.visible ? 26 : 0)
                        implicitHeight: side.implicitHeight
                        visible: side.text !== "" || close.visible

                        Txt {
                            id: side

                            anchors.right: parent.right
                            text: row.modelData.side ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: row.modelData.now ? Font.DemiBold : Font.Normal
                            opacity: close.visible ? 0 : 1
                            color: row.selected ? row.soft : row.modelData.now ? row.sc.accent : row.sc.dim
                        }

                        // taller than the line, so it must not count for the row's height
                        IconKey {
                            id: close

                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            visible: hover.hovered && (row.modelData.closable ?? false)
                            size: 26
                            radius: 8
                            glyph: "\u{F0156}"
                            fill: row.selected ? Qt.tint(row.sc.accent, Qt.alpha(Theme.onAccent, 0.16)) : row.sc.raised
                            ink: row.ink
                            onClicked: row.sc.removeRow(row.modelData)
                        }
                    }
                }

                Repeater {
                    model: row.modelData.quiet ? [] : row.lines

                    delegate: Txt {
                        required property string modelData
                        required property int index

                        Layout.fillWidth: true
                        text: modelData
                        textFormat: Text.StyledText
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: row.g.compact ? 14 : 15
                        font.weight: Font.Normal
                        color: index === 0 && !row.selected && row.lines.length > 1 ? Theme.fg : row.soft
                    }
                }

                Rectangle {
                    Layout.topMargin: 4
                    Layout.fillWidth: true
                    Layout.maximumWidth: 220
                    implicitHeight: 6
                    visible: row.modelData.meter !== undefined
                    radius: 3
                    color: row.selected ? Qt.tint(row.sc.accent, Qt.alpha(Theme.onAccent, 0.22)) : Base16.base02

                    Rectangle {
                        visible: width >= 1
                        width: parent.width * Math.max(0, Math.min(1, row.modelData.meter ?? 0))
                        height: parent.height
                        radius: 3
                        color: row.selected ? Theme.onAccent : row.sc.accent
                    }
                }
            }

            Kbd {
                visible: row.modelData.hint !== undefined
                text: row.modelData.hint ?? ""
                lip: !row.selected
                fill: row.selected ? Qt.tint(row.sc.accent, Qt.alpha(Theme.onAccent, 0.18)) : Base16.base02
                ink: row.ink
            }

            Rectangle {
                id: knob

                readonly property bool on: row.modelData.on ?? false

                Layout.preferredWidth: 46
                Layout.preferredHeight: 26
                visible: row.modelData.on !== undefined
                radius: 13
                color: row.selected ? (on ? Theme.onAccent : Qt.tint(row.sc.accent, Qt.alpha(Theme.onAccent, 0.22))) : on ? row.sc.accent : Base16.base02

                Rectangle {
                    x: knob.on ? 24 : 4
                    y: 4
                    width: 18
                    height: 18
                    radius: 9
                    color: knob.on ? (row.selected ? row.sc.accent : Theme.onAccent) : row.soft

                    Behavior on x {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
