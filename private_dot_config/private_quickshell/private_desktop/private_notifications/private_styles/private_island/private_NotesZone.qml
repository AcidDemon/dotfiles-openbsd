import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.notifications
import qs.theme

Item {
    id: root

    required property var host
    property real maxHeight: 900
    // how tall the lobe really is; the empty message sits in its middle
    property real available: 0
    // [[keys], what they do]
    property var hints: []
    readonly property bool filtering: host.query !== ""
    readonly property bool empty: host.entries.length === 0
    readonly property bool hasMedia: host.controls.player !== null
    readonly property real mediaHeight: hasMedia ? 92 + 22 : 0
    readonly property real listTop: mediaHeight + head.height
    readonly property real footer: keys.visible ? keys.height + 20 : 0

    implicitHeight: empty ? listTop + message.implicitHeight + 40 + footer
        : listTop + list.height + footer

    Media {
        visible: root.hasMedia
        width: parent.width
        height: 92
        controls: root.host.controls
    }

    Item {
        id: head

        y: root.mediaHeight
        visible: !root.empty || root.filtering
        width: parent.width
        height: visible ? 46 : 0

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 4
                rightMargin: 4
                bottomMargin: 12
            }
            spacing: 12

            // typing turns the heading into the filter
            Glyph {
                visible: root.filtering
                text: "\u{F0349}"
                size: 18
                color: Ink.accent
            }

            Txt {
                Layout.maximumWidth: root.width - 260
                text: root.filtering ? root.host.query : "Notifications"
                textFormat: Text.PlainText
                elide: Text.ElideLeft
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }

            Rectangle {
                Layout.leftMargin: -10
                visible: root.filtering
                implicitWidth: 2
                implicitHeight: 21
                color: Ink.accent
            }

            Txt {
                Layout.fillWidth: true
                text: root.filtering ? `${root.host.entries.reduce((sum, entry) => sum + entry.items.length, 0)} of ${Notifs.count}` : Notifs.count
                font.pixelSize: 15
                color: Ink.dim
            }

            Blip {
                visible: !root.empty
                label: root.filtering ? "Clear found" : "Clear all"
                onClicked: root.host.clear()
            }
        }
    }

    Flickable {
        id: list

        readonly property bool overflows: contentHeight > height + 1

        // clear of the fade at the lower end
        function reveal(item) {
            contentY = Math.max(0, Math.min(item.y, Math.max(contentY, Math.min(contentHeight, item.y + item.height + 40) - height)));
        }

        y: root.listTop
        visible: !root.empty
        width: parent.width
        height: Math.min(rows.implicitHeight, root.maxHeight - root.listTop - root.footer)
        clip: overflows
        interactive: overflows
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: rows.implicitHeight

        Column {
            id: rows

            width: list.width
            spacing: 6

            move: Transition {
                NumberAnimation { property: "y"; duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: KeyedModel {
                    items: root.host.entries
                }

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    readonly property bool critical: modelData?.level === "critical"
                    readonly property bool low: modelData?.level === "low"
                    readonly property bool selected: root.host.currentEntry?.key === modelData?.key
                    readonly property color resting: critical ? (selected ? Qt.tint(Ink.alarmWell, Qt.alpha(Ink.alarm, 0.14)) : Ink.alarmWell)
                        : selected ? Ink.well
                        : Ink.body

                    width: list.width
                    height: content.implicitHeight
                    radius: 24
                    // the light on the shoulders shines through until the row means something
                    color: critical || selected ? resting : "transparent"
                    border.width: critical ? 2 : 0
                    border.color: Qt.tint(Ink.body, Qt.alpha(Ink.alarm, 0.65))
                    onSelectedChanged: if (selected) list.reveal(this)

                    Rectangle {
                        anchors.fill: parent
                        visible: hover.hovered && !row.selected
                        radius: parent.radius
                        color: Qt.alpha(Ink.wellHigh, 0.35)
                    }

                    HoverHandler {
                        id: hover
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: event => {
                            if (event.button === Qt.MiddleButton) root.host.dismiss(row.modelData);
                            else Notifs.activate(row.modelData.newest, null);
                        }
                    }

                    Loader {
                        id: content

                        width: parent.width
                        sourceComponent: row.low ? line : note
                    }

                    Component {
                        id: note

                        Note {
                            notification: row.modelData?.newest ?? null
                            older: row.modelData?.items.slice(1) ?? []
                            critical: row.critical
                            selected: row.selected
                            ground: row.resting
                            enterAction: root.host.enterAction(row.modelData)
                            digits: !root.filtering
                            onActivated: action => Notifs.activate(row.modelData.newest, action)
                            onDismissed: root.host.dismiss(row.modelData)
                        }
                    }

                    Component {
                        id: line

                        NoteLine {
                            quiet: true
                            aligned: true
                            notification: row.modelData?.newest ?? null
                            more: (row.modelData?.items.length ?? 1) - 1
                            selected: row.selected
                            onActivated: action => Notifs.activate(row.modelData.newest, action)
                            onDismissed: root.host.dismiss(row.modelData)
                        }
                    }
                }
            }
        }
    }

    // more below
    Rectangle {
        y: list.y + list.height - height
        width: parent.width
        height: 40
        opacity: list.visible && list.overflows && !list.atYEnd ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Ink.body, 0) }
            GradientStop { position: 1; color: Ink.body }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    Rectangle {
        x: parent.width + 8
        y: list.y + (list.height - height) * (list.contentY / Math.max(1, list.contentHeight - list.height))
        visible: list.visible && list.overflows
        width: 4
        height: Math.max(30, list.height * list.height / Math.max(1, list.contentHeight))
        radius: 2
        color: Ink.wellHigh
    }

    ColumnLayout {
        id: message

        y: Math.max(root.listTop + 10, (root.available + root.listTop - root.footer - implicitHeight) / 2)
        visible: root.empty
        width: parent.width
        spacing: 8

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 6
            implicitWidth: 68
            implicitHeight: 68
            radius: 34
            color: Ink.wellHigh

            Glyph {
                anchors.centerIn: parent
                text: root.filtering ? "\u{F0349}" : Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
                size: 32
                color: Ink.accent
            }
        }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: root.filtering ? "Nothing matches" : "No notifications"
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 460
            horizontalAlignment: Text.AlignHCenter
            visible: root.filtering || Notifs.dnd
            text: root.filtering ? `${Notifs.count} hidden by the filter.`
                : "Do Not Disturb is on. Only critical ones pop up."
            wrapMode: Text.Wrap
            font.pixelSize: 15
            color: Ink.dim
        }

        Blip {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            visible: root.filtering || Notifs.dnd
            fill: Ink.wellHigh
            label: root.filtering ? "Show all" : "Turn off Do Not Disturb"
            labelSize: 15
            key: root.filtering ? "Esc" : ""
            onClicked: {
                if (root.filtering) root.host.setQuery("");
                else Notifs.toggleDnd();
            }
        }
    }

    Row {
        id: keys

        y: Math.max(root.available, root.implicitHeight) - height
        visible: root.hints.length > 0
        x: 4
        spacing: 14

        Repeater {
            model: root.hints

            delegate: Row {
                id: hint

                required property var modelData

                spacing: 5

                Repeater {
                    model: hint.modelData[0]

                    delegate: Kbd {
                        required property string modelData

                        key: modelData
                    }
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 2
                    text: hint.modelData[1]
                    textFormat: Text.PlainText
                    width: Math.min(implicitWidth, 100)
                    elide: Text.ElideRight
                    font.pixelSize: 14
                    color: Ink.dim
                }
            }
        }
    }
}
