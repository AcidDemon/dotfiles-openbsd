import QtQuick
import qs.bar
import qs.theme

// one to-do on the tools ring; the first place adds a new one
Orb {
    id: root

    required property var modelData
    readonly property var todo: panel.tasks.find(task => task.key === modelData.key)?.todo ?? modelData.todo
    readonly property bool adds: modelData.key === "add"
    readonly property bool done: todo?.done ?? false
    readonly property bool overdue: !done && !!todo?.due && todo.due < Todos.today
    readonly property string due: adds ? panel.draftDue : todo?.due ?? ""
    readonly property bool hot: hover.hovered || discArea.containsMouse

    Rectangle {
        x: -width / 2
        y: -height / 2
        width: root.disc - (root.done ? 12 * root.rowFade : 0)
        height: width
        radius: width / 2
        color: root.done ? Look.accent : root.hot ? Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.25)) : root.near > 0.5 ? Base16.base00 : Base16.base02
        border.width: root.hot ? 2 : 1
        border.color: root.hot || root.done ? Look.accent : Look.line

        // the socket is the checkbox
        Text {
            anchors.centerIn: parent
            text: root.adds ? "\u{F0415}" : "\u{F012C}"
            color: root.done ? Theme.onAccent : root.hot ? Base16.base05 : Look.dim
            opacity: root.adds || root.done || root.hot ? 1 : 0.55
            font.family: Theme.iconFamily
            font.pixelSize: Math.round(parent.width * 0.48)
        }

        MouseArea {
            id: discArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.adds ? root.panel.submit() : root.panel.toggleTask(root.modelData.key)
        }
    }

    Plate {
        x: -root.disc / 2 - 10 - width
        y: -height / 2
        width: root.panel.g.row
        height: root.rowHeight
        visible: opacity > 0
        opacity: root.rowFade
        hot: hover.hovered

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.panel.selectTask(root.modelData.key)
        }

        Name {
            x: 20
            y: root.done ? (parent.height - height) / 2 : 8
            width: parent.width - 80
            text: root.adds ? "Add a to-do" : root.todo?.text ?? ""
            color: root.adds || root.done ? Look.dim : Base16.base05
            font.weight: root.adds || root.done ? 500 : 600
            font.pixelSize: root.done ? 16 : 18
            font.strikeout: root.done
        }

        Mono {
            x: 20
            y: 33
            width: parent.width - 80
            visible: !root.done
            text: root.adds ? "Type, and pick a day for its due date"
                : root.overdue ? `\u{F0026} Overdue since ${root.panel.dayName(root.due, "ddd d. MMM")}`
                : root.due === Todos.today ? "Due today"
                : root.due ? `Due ${root.panel.dayName(root.due, "ddd d. MMM")}`
                : "No due date"
            color: root.overdue ? Theme.stCritical : Look.soft
        }

        Round {
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - 18 - width
            visible: hover.hovered && !root.adds
            size: 26
            glyph: "\u{F0156}"
            onClicked: root.panel.removeTask(root.modelData.key)
        }
    }

    Loader {
        x: -80 - root.panel.g.inner
        y: -root.panel.taskH / 2 + 22
        active: root.focused || root.near > 0
        visible: opacity > 0
        opacity: root.near
        sourceComponent: Column {
            id: content

            readonly property int open: Todos.items.filter(item => !item.done).length

            width: root.panel.g.inner

            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Name {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.adds ? "New to-do" : "To do"
                        color: Look.dim
                        font.pixelSize: 15
                        wide: true
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: openText.implicitWidth + 16
                        height: 20
                        radius: 10
                        color: Base16.base02
                        border.color: Look.line

                        Mono {
                            id: openText

                            anchors.centerIn: parent
                            text: `${content.open} open`
                            color: Base16.base05
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }
                }

                Hint {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    key: "Tab"
                    label: "notifications"
                }
            }

            Name {
                width: parent.width
                height: 48
                visible: !root.adds
                text: root.todo?.text ?? ""
                color: root.done ? Look.dim : Look.strong
                font.pixelSize: text.length * 18 > width ? 22 : 34
                font.weight: 620
                font.strikeout: root.done
                wrapMode: Text.Wrap
                maximumLineCount: font.pixelSize === 22 ? 2 : 1
                lineHeight: font.pixelSize === 22 ? 0.9 : 1
                verticalAlignment: Text.AlignVCenter
            }

            Item {
                width: parent.width
                height: 48
                visible: root.adds

                TextInput {
                    id: field

                    readonly property bool wanted: root.adds && root.focused && root.panel.tools

                    function grab() {
                        if (wanted) forceActiveFocus();
                    }

                    y: 6
                    width: parent.width
                    text: root.panel.draft
                    color: Look.strong
                    selectionColor: Look.accent
                    selectedTextColor: Theme.onAccent
                    font.family: "Archivo"
                    font.pixelSize: 34
                    font.weight: 620
                    maximumLength: 200
                    clip: true
                    cursorDelegate: Rectangle {
                        width: 3
                        radius: 1.5
                        color: Look.accent
                        visible: field.activeFocus
                    }

                    Component.onCompleted: grab()
                    onWantedChanged: grab()
                    onTextEdited: root.panel.draft = text
                    Keys.onPressed: event => {
                        event.accepted = true;
                        if (event.key === Qt.Key_Escape && text !== "") root.panel.draft = "";
                        else if (event.key === Qt.Key_Escape) root.panel.host.close();
                        else event.accepted = root.panel.ringKey(event);
                    }

                    Connections {
                        target: root.panel

                        function onRefocus() {
                            field.grab();
                        }
                    }

                    Name {
                        visible: field.text === ""
                        x: 6
                        text: "What needs doing?"
                        color: Look.dim
                        font.pixelSize: 34
                        font.weight: 500
                    }
                }
            }

            Mono {
                width: parent.width
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: root.due ? `Due ${root.panel.dayName(root.due, "dddd, d. MMMM")}, ${root.panel.dueIn(root.due)}` : "No due date"
                color: root.overdue ? Theme.stCritical : Look.soft
                font.pixelSize: 15
            }

            Item {
                width: parent.width
                height: 16 + 38

                Row {
                    y: 16
                    spacing: 10

                    Chip {
                        primary: true
                        key: "↵"
                        text: root.adds ? "Add" : root.done ? "Reopen" : "Done"
                        opacity: root.adds && root.panel.draft.trim() === "" ? 0.5 : 1
                        onClicked: root.adds ? root.panel.submit() : root.panel.toggleTask(root.modelData.key)
                    }

                    Chip {
                        visible: root.due !== ""
                        // in the text field Backspace deletes letters
                        key: root.adds ? "" : "⌫"
                        text: "Clear date"
                        onClicked: root.panel.setDue("")
                    }

                    Chip {
                        visible: root.done
                        text: "Clear done"
                        onClicked: root.panel.clearDone()
                    }
                }

                Hint {
                    anchors.right: parent.right
                    y: 16 + (38 - height) / 2
                    visible: !root.adds
                    key: "Del"
                    label: "delete"

                    TapHandler {
                        onTapped: root.panel.removeTask(root.modelData.key)
                    }
                }
            }

            Item {
                width: parent.width
                height: 34

                Rectangle {
                    y: 19
                    width: parent.width
                    height: 1
                    color: Look.hairline
                }
            }

            Month {
                width: parent.width
                at: root.panel.monthAt
                selected: root.due
                roomy: !root.panel.compact
                onPicked: iso => root.panel.setDue(iso)
                onTurned: months => root.panel.monthAt += months
                onHome: root.panel.showMonth("")
            }
        }
    }
}
