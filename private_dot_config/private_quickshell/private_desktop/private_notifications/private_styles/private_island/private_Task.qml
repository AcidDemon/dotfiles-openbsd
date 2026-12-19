import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Todo.js" as Todo

// one to-do: the ring checks it off
Item {
    id: root

    required property var modelData
    readonly property bool done: modelData?.done ?? false
    readonly property string due: modelData?.due ?? ""
    readonly property bool late: !done && due !== "" && due < Todos.today

    implicitHeight: 38

    HoverHandler {
        id: hover
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 4
            rightMargin: 4
        }
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            radius: 11
            color: root.done ? Ink.accent : check.containsMouse ? Ink.wellHigh : "transparent"
            border.width: root.done ? 0 : 2
            border.color: check.containsMouse ? Ink.accent : Theme.overlay0

            Glyph {
                anchors.centerIn: parent
                visible: root.done
                text: "\u{F012C}"
                size: 14
                color: Theme.onAccent
            }

            MouseArea {
                id: check

                anchors {
                    fill: parent
                    margins: -8
                }
                hoverEnabled: true
                onClicked: Todos.toggle(root.modelData.id)
            }
        }

        Txt {
            Layout.fillWidth: true
            text: root.modelData?.text ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 15
            font.strikeout: root.done
            color: root.done ? Ink.dim : Theme.fg
        }

        Txt {
            visible: root.due !== "" && !hover.hovered
            text: (root.late ? "\u{F0026} " : "") + Todo.dueLabel(root.due, Todos.today)
            font.pixelSize: 14
            font.weight: root.due <= Todos.today && !root.done ? Font.DemiBold : Font.Medium
            color: root.done ? Ink.dim : root.late ? Theme.stCritical : root.due === Todos.today ? Ink.accent : Ink.dim
        }

        Blip {
            visible: hover.hovered
            implicitHeight: 26
            fill: Ink.wellHigh
            glyph: "\u{F0156}"
            glyphSize: 13
            onClicked: Todos.remove(root.modelData.id)
        }
    }
}
