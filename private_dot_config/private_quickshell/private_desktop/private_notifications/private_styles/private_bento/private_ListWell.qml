import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.notifications
import qs.theme

// Count, filter and the entries. The only elastic well: `wanted` is the height its content needs.
Plate {
    id: root

    required property var host
    // the height the well is moving to, so the list does not scroll while it still grows
    property real settledHeight: height
    readonly property bool empty: Notifs.count === 0 && host.query === ""
    readonly property int shownCount: host.entries.reduce((sum, entry) => sum + entry.items.length, 0)
    readonly property real listTop: 61
    readonly property real wanted: empty ? blank.implicitHeight + 24 : listTop + flick.contentHeight + 1

    // y where entry i comes to rest; the items themselves may still be on their way
    function reveal() {
        let y = 0;
        for (let i = 0; i < host.current; i++) y += (rows.itemAt(i)?.height ?? 0) + list.spacing;
        // clear of the fade, unless it is the last one
        const bottom = y + (rows.itemAt(host.current)?.height ?? 0) + (host.current < host.entries.length - 1 ? 40 : 12);
        const view = settledHeight - listTop - 1;
        const last = Math.max(0, flick.contentHeight - view);
        flick.contentY = Math.max(0, Math.min(last, host.current <= 0 ? 0 : y, Math.max(flick.contentY, bottom - view)));
    }

    kind: "well"
    radius: 16

    Connections {
        target: root.host

        function onCurrentChanged() {
            Qt.callLater(root.reveal);
        }
    }

    RowLayout {
        x: 12
        y: 12
        width: parent.width - 24
        height: 36
        visible: !root.empty
        spacing: 12

        Row {
            Layout.minimumWidth: 24
            spacing: 6

            Disp {
                id: count

                size: 44
                text: root.shownCount
            }

            Disp {
                anchors.baseline: count.baseline
                visible: root.host.query !== ""
                size: 20
                weight: 500
                text: `of ${Notifs.count}`
                color: Kit.text2
            }
        }

        Plate {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            kind: "slot"
            radius: 9

            Rectangle {
                anchors.fill: parent
                visible: root.host.query !== ""
                radius: parent.radius
                color: "transparent"
                border.width: 2
                border.color: Kit.accent
            }

            Glyph {
                id: lens

                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0349}"
                size: 16
                color: queryText.color
            }

            Mono {
                id: queryText

                anchors.verticalCenter: parent.verticalCenter
                x: lens.x + lens.width + 9
                // the end stays in view, that is where the typing happens
                width: Math.min(implicitWidth, escCap.x - x - 12)
                elide: Text.ElideLeft
                text: root.host.query || "Type to filter"
                color: root.host.query === "" ? Kit.text2 : Kit.text
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: queryText.x + queryText.width + 1
                visible: root.host.query !== ""
                width: 2
                height: 17
                color: Kit.accent
            }

            Kbd {
                id: escCap

                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                visible: root.host.query !== ""
                text: "Esc"
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.setQuery("")
            }
        }

        Key {
            implicitHeight: 34
            enabled: root.host.entries.length > 0
            label: root.host.query === "" ? "Clear all" : "Clear shown"
            hint: "Shift Del"
            onClicked: root.host.clear()
        }
    }

    Flickable {
        id: flick

        x: 12
        y: root.listTop
        width: parent.width - 24
        height: parent.height - y - 1
        visible: !root.empty
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: (root.host.entries.length > 0 ? list.height : blank.implicitHeight) + 12

        Behavior on contentY {
            enabled: !flick.moving
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        Column {
            id: list

            width: parent.width
            spacing: 8

            move: Transition {
                NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutQuint }
            }

            Repeater {
                id: rows

                model: KeyedModel {
                    items: root.host.entries
                }

                delegate: Loader {
                    id: slot

                    required property var modelData
                    readonly property bool selected: root.host.currentEntry?.key === modelData.key

                    width: list.width
                    sourceComponent: modelData.level === "low" ? quiet : card

                    NumberAnimation on opacity {
                        from: 0
                        to: 1
                        duration: 200
                    }

                    Connections {
                        target: slot.item

                        function onOpened() {
                            Notifs.activate(slot.modelData.newest, null);
                        }

                        function onPicked() {
                            root.host.select(slot.modelData);
                        }

                        function onClosed() {
                            root.host.dismiss(slot.modelData);
                        }

                        function onRan(action) {
                            root.host.run(slot.modelData, action);
                        }
                    }

                    Component {
                        id: card

                        Card {
                            entry: slot.modelData
                            selected: slot.selected
                            enterAction: selected ? root.host.enterAction(entry) : null
                            filtering: root.host.query !== ""
                        }
                    }

                    Component {
                        id: quiet

                        Quiet {
                            entry: slot.modelData
                            selected: slot.selected
                            enterAction: selected ? root.host.enterAction(entry) : null
                            filtering: root.host.query !== ""
                        }
                    }
                }
            }
        }
    }

    // more below: the list sinks into the well
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 1
        }
        height: 44
        bottomLeftRadius: 15
        bottomRightRadius: 15
        opacity: !root.empty && flick.contentY + root.settledHeight - root.listTop < flick.contentHeight - 4 ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Kit.well, 0) }
            GradientStop { position: 0.8; color: Kit.well }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    // nothing here, or nothing that matches
    Item {
        id: blank

        readonly property string sentence: root.host.query !== "" ? "Esc shows everything again."
            : Notifs.dnd ? "Do Not Disturb holds all but critical ones."
            : ""

        x: 12
        // centred, because the well may have to keep the height it had
        y: root.empty ? (parent.height - implicitHeight) / 2 : root.listTop
        width: parent.width - 24
        visible: root.host.entries.length === 0
        implicitHeight: headline.height + (sentence === "" ? 0 : 27) + (root.empty ? 26 : 12)

        Disp {
            id: headline

            y: root.empty ? 13 : 0
            height: 38
            size: 42
            text: root.empty ? "No notifications" : "Nothing matches"
        }

        Mono {
            anchors {
                top: headline.bottom
                topMargin: 7
            }
            height: 20
            text: blank.sentence
        }

        Key {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: root.empty ? 0 : -6
            }
            visible: blank.sentence !== ""
            implicitHeight: 36
            glyph: root.empty ? "\u{F009A}" : ""
            label: root.empty ? "Turn off Do Not Disturb" : "Clear filter"
            hint: root.empty ? "" : "Esc"
            onClicked: root.empty ? Notifs.toggleDnd() : root.host.setQuery("")
        }
    }
}
