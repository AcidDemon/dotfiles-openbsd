import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// one row per app, like the launcher's results
Item {
    id: root

    required property var panel
    readonly property var m: panel.m
    readonly property var groups: panel.appGroups
    readonly property point origin: Qt.point(panel.columnX, panel.belowY)
    readonly property list<Region> glass: [sheet.region, empty.region]
    readonly property real rowHeight: m.icon + 30

    implicitHeight: groups.length > 0 ? sheet.height : empty.height

    GlassPiece {
        id: sheet

        width: parent.width
        height: list.height + foot.height + 20
        visible: root.groups.length > 0
        radius: root.m.sheet
        origin: root.origin
        clipped: true

        ListView {
            id: list

            function follow() {
                currentIndex = Qt.binding(() => root.panel.appIndex);
            }

            x: 10
            y: 10
            width: parent.width - 20
            height: Math.min(root.groups.length * root.rowHeight, root.panel.room - foot.height - 20)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: root.panel.appIndex
            // the list shifts it on its own when rows come and go, then another app than the chosen one is lit
            onCurrentIndexChanged: Qt.callLater(follow)
            highlightMoveDuration: 180
            highlightMoveVelocity: -1
            highlightResizeDuration: 0
            model: ScriptModel {
                values: root.groups.map(group => group.key)
            }

            highlight: Rectangle {
                radius: height / 2
                color: Theme.accClock
            }

            displaced: Transition {
                NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
            }

            delegate: Item {
                id: row

                // the group's key
                required property string modelData
                readonly property var group: root.groups.find(g => g.key === modelData) ?? ({ key: "", name: "", items: [] })
                readonly property bool selected: ListView.isCurrentItem
                readonly property var newest: group.items[0] ?? null

                width: ListView.view.width
                height: root.rowHeight

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: root.panel.appKey = row.modelData
                    onClicked: root.panel.showApp(row.group)
                }

                SenderIcon {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.m.icon
                    height: width
                    notification: row.newest
                    count: row.group.items.length
                    onAccent: row.selected
                }

                Column {
                    x: 14 + root.m.icon + 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: keys.x - x - 14
                    spacing: 1

                    Label {
                        width: parent.width
                        text: row.group.name || "Unnamed app"
                        elide: Text.ElideRight
                        font.pixelSize: root.m.name + 2
                        font.weight: row.selected ? Font.DemiBold : Font.Normal
                        color: row.selected ? Theme.onAccent : Theme.fg
                    }

                    Label {
                        width: parent.width
                        // a summary is plain text, so its markup is shown as it came
                        text: [(row.newest?.summary ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;"), Notify.sanitizeBody(row.newest?.body ?? "")].filter(Boolean).join(": ").replace(/<br>/g, " ")
                        textFormat: Text.StyledText
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        font.pixelSize: root.m.body
                        color: row.selected ? Qt.alpha(Theme.onAccent, 0.8) : Base16.subtext0
                    }
                }

                Row {
                    id: keys

                    anchors {
                        right: parent.right
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 12

                    ActionPill {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.selected
                        primary: true
                        onAccent: true
                        label: "Show"
                        textSize: root.m.mono
                        onClicked: root.panel.showApp(row.group)
                    }

                    RoundKey {
                        size: 44
                        glyph: "\u{F05E9}"
                        glyphSize: 20
                        onAccent: row.selected
                        onClicked: root.panel.clearApp(row.group)
                    }
                }
            }
        }

        SheetFoot {
            id: foot

            anchors.bottom: parent.bottom
            width: parent.width

            Row {
                spacing: 20

                KeyHint { key: "Del"; label: "clear app"; size: root.m.mono }
                KeyHint { key: "Shift Del"; label: "clear all"; size: root.m.mono }
            }

            Mono {
                anchors.right: parent.right
                text: `${root.groups.length} app${root.groups.length === 1 ? "" : "s"}`
                font.pixelSize: root.m.mono
                color: Base16.subtext0
            }
        }
    }

    EmptySheet {
        id: empty

        width: parent.width
        panel: root.panel
        visible: root.groups.length === 0
        origin: root.origin
    }
}
