import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.notifications
import "../../Todo.js" as Todo

// The add field is the header; a day clicked in the calendar becomes the due date in it.
Plate {
    id: root

    property bool compact: false
    property string due: ""
    readonly property real rowHeight: compact ? 28 : 32

    signal releaseFocus

    function focusInput() {
        field.forceActiveFocus();
    }

    function pick(iso) {
        due = due === iso ? "" : iso;
        focusInput();
    }

    function add() {
        const text = field.text.trim();
        if (text === "") return;
        Todos.add(text, due);
        field.clear();
        due = "";
        releaseFocus();
    }

    function dueLabel(iso) {
        if (iso === Todos.today) return "Today";
        if (iso === Todo.addDays(Todos.today, 1)) return "Tomorrow";
        const parts = iso.split("-").map(Number);
        const format = iso.slice(0, 4) === Todos.today.slice(0, 4) ? "ddd d. MMM" : "d. MMM yyyy";
        // "Mi. 9. Dez." has two dots too many
        return Qt.locale("de_DE").toString(new Date(parts[0], parts[1] - 1, parts[2]), format).replace(/([a-zä])\./gi, "$1");
    }

    kind: "well"
    radius: 16

    Plate {
        id: slot

        x: 12
        y: 12
        width: parent.width - 24
        height: root.compact ? 30 : 32
        kind: "slot"
        radius: 9

        Glyph {
            id: plus

            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F0415}"
            size: 16
            color: field.activeFocus ? Kit.text : Kit.text2
        }

        TextInput {
            id: field

            anchors {
                left: plus.right
                leftMargin: 9
                right: dueKey.visible ? dueKey.left : parent.right
                rightMargin: 9
                verticalCenter: parent.verticalCenter
            }
            clip: true
            maximumLength: 200
            color: Kit.text
            font.family: placeholder.font.family
            font.pixelSize: 13
            renderType: TextInput.NativeRendering
            selectByMouse: true
            selectionColor: Kit.accent
            selectedTextColor: Kit.litInk
            cursorDelegate: Rectangle {
                visible: field.activeFocus
                width: 2
                color: Kit.accent
            }
            Keys.onReturnPressed: root.add()
            Keys.onEnterPressed: root.add()
            Keys.onEscapePressed: {
                clear();
                root.due = "";
                root.releaseFocus();
            }
            Keys.onUpPressed: if (root.due !== "") root.due = root.due > Todos.today ? Todo.addDays(root.due, -1) : ""
            Keys.onDownPressed: root.due = root.due === "" ? Todos.today : Todo.addDays(root.due, 1)
            Keys.onTabPressed: root.releaseFocus()
            Keys.onBacktabPressed: root.releaseFocus()
        }

        Mono {
            id: placeholder

            anchors {
                left: field.left
                right: field.right
                verticalCenter: parent.verticalCenter
            }
            visible: field.text === ""
            text: !field.activeFocus ? "Add a to-do" : root.due === "" ? "A day or Down sets a date" : "Enter adds it"
        }

        Rectangle {
            anchors.fill: parent
            visible: field.activeFocus
            radius: parent.radius
            color: "transparent"
            border.width: 2
            border.color: Kit.accent
        }

        MouseArea {
            anchors.fill: parent
            enabled: !field.activeFocus
            cursorShape: Qt.IBeamCursor
            onClicked: root.focusInput()
        }

        Chip {
            id: dueKey

            anchors {
                right: parent.right
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            visible: root.due !== ""
            kind: "lit"
            label: visible ? `${root.dueLabel(root.due)} ×` : ""
            hovered: dueMouse.containsMouse

            MouseArea {
                id: dueMouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.pick(root.due)
            }
        }
    }

    ListView {
        id: list

        x: 12
        y: slot.y + slot.height + 6
        width: parent.width - 24
        // three rows
        height: 3 * root.rowHeight + 2 * spacing
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        snapMode: ListView.SnapToItem
        model: KeyedModel {
            items: Todos.sorted
            objectProp: "id"
        }

        displaced: Transition {
            NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutQuint }
        }

        delegate: Item {
            id: item

            required property var modelData
            readonly property bool done: modelData.done
            readonly property bool late: !done && !!modelData.due && modelData.due < Todos.today

            width: list.width
            height: root.rowHeight

            Plate {
                anchors.fill: parent
                visible: hover.hovered
                kind: "card"
            }

            HoverHandler {
                id: hover
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Todos.toggle(item.modelData.id)
            }

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 9
                    rightMargin: 4
                }
                spacing: 10

                Glyph {
                    text: item.done ? "\u{F0132}" : "\u{F0131}"
                    size: 18
                    color: item.done ? Kit.accent : Kit.text2
                }

                Mono {
                    Layout.fillWidth: true
                    text: item.modelData.text
                    font.pixelSize: root.compact ? 13 : 14
                    font.strikeout: item.done
                    color: item.done ? Kit.text3 : Kit.text
                }

                Chip {
                    visible: !!item.modelData.due && !item.done
                    kind: item.modelData.due === Todos.today ? "lit" : "key"
                    glyph: item.late ? "\u{F0026}" : ""
                    tint: item.late ? Kit.tag : "transparent"
                    label: visible ? root.dueLabel(item.modelData.due) : ""
                }

                CloseKey {
                    visible: hover.hovered
                    onClicked: Todos.remove(item.modelData.id)
                }
            }
        }

        footer: Item {
            width: list.width
            height: visible ? root.rowHeight + 2 : 0
            visible: Todos.items.some(item => item.done)

            Key {
                anchors.bottom: parent.bottom
                width: parent.width
                height: root.rowHeight - 2
                label: "Clear done"
                onClicked: Todos.clearDone()
            }
        }
    }

    Mono {
        x: 21
        y: list.y + list.count * (root.rowHeight + 2)
        visible: list.count < 3 && (list.count === 0 || field.activeFocus)
        height: root.rowHeight
        text: field.activeFocus ? "Enter adds it" : "Nothing to do"
        color: Kit.text3
    }

    // more than three: the thumb sits in the well's own margin
    Rectangle {
        x: parent.width - 8
        y: list.y + (list.height - height) * list.visibleArea.yPosition / Math.max(0.01, 1 - list.visibleArea.heightRatio)
        visible: list.visibleArea.heightRatio < 1
        width: 3
        height: Math.max(18, list.height * list.visibleArea.heightRatio)
        radius: 1.5
        color: Kit.text3
        opacity: list.moving || listHover.hovered ? 0.7 : 0.3

        HoverHandler {
            id: listHover

            parent: list
        }
    }
}
