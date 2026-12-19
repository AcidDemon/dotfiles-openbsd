import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// One sender: the newest message with its actions, the earlier ones as indented lines below.
Item {
    id: root

    required property var notification
    property var older: []
    property bool critical: false
    property bool selected: false
    // always offer the dismiss button, not only under the pointer
    property bool closable: false
    // the action Enter runs, and whether plain digits run the others
    property var enterAction: null
    property bool digits: true
    property color ground: Ink.body
    property int bodyLines: 4
    property bool expanded: false
    readonly property var buttons: Notifs.buttonsOf(notification)
    readonly property int fold: 2

    signal activated(var action)
    signal dismissed

    implicitHeight: column.implicitHeight + 24

    ColumnLayout {
        id: column

        x: 14
        y: 12
        width: root.width - 28
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            NoteIcon {
                Layout.alignment: Qt.AlignTop
                notification: root.notification
                critical: root.critical
                ground: root.ground
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 1

                RowLayout {
                    Layout.fillWidth: true
                    // the dismiss button's height, so nothing moves down when it shows up
                    Layout.preferredHeight: 28
                    spacing: 10

                    Txt {
                        Layout.fillWidth: true
                        Layout.maximumWidth: Math.ceil(implicitWidth)
                        text: root.notification?.summary ?? ""
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }

                    Txt {
                        Layout.maximumWidth: 160
                        text: root.notification?.appName ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        color: Ink.dim
                    }

                    Txt {
                        visible: root.critical
                        text: "\u{F0026} Critical"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: Theme.light ? Theme.stCritical : Qt.tint(Theme.stCritical, Qt.alpha(Theme.fg, 0.25))
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Txt {
                        text: Notifs.ageOf(root.notification)
                        font.pixelSize: 14
                        color: Ink.dim
                    }

                    // how many messages are stacked here; folds the ones past the first few
                    Blip {
                        visible: root.older.length > 0
                        enabled: root.older.length > root.fold
                        opacity: 1
                        implicitHeight: 26
                        implicitWidth: enabled ? 46 : 30
                        fill: root.selected ? Ink.wellHigh : Ink.well
                        label: enabled ? `${root.older.length + 1} ${root.expanded ? "\u{F0143}" : "\u{F0140}"}` : `${root.older.length + 1}`
                        onClicked: root.expanded = !root.expanded
                    }

                    Blip {
                        implicitHeight: 28
                        visible: root.closable || root.selected || hover.hovered
                        fill: Ink.wellHigh
                        glyph: "\u{F0156}"
                        glyphSize: 14
                        onClicked: root.dismissed()
                    }
                }

                Txt {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: Notify.sanitizeBody(root.notification?.body ?? "")
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: root.bodyLines
                    elide: Text.ElideRight
                    font.weight: Font.Normal
                    color: Ink.text
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 60
            Layout.topMargin: 6
            Layout.bottomMargin: 4
            visible: root.buttons.length > 0
            spacing: 8

            Repeater {
                model: root.buttons

                delegate: Blip {
                    required property var modelData
                    required property int index
                    readonly property bool first: root.selected && modelData === root.enterAction

                    label: modelData.text
                    labelSize: 15
                    fill: root.selected ? Ink.wellHigh : Ink.well
                    primary: first
                    key: !root.selected ? "" : first ? "↵" : root.digits ? `${index + 1}` : `Alt ${index + 1}`
                    onClicked: root.activated(modelData)
                }
            }
        }

        Repeater {
            model: root.expanded ? root.older : root.older.slice(0, root.fold)

            delegate: RowLayout {
                id: earlier

                required property var modelData

                Layout.fillWidth: true
                Layout.leftMargin: 60
                Layout.topMargin: 4
                spacing: 12

                Txt {
                    Layout.fillWidth: true
                    text: Notify.sanitizeBody(earlier.modelData?.body ?? "")
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: 15
                    font.weight: Font.Normal
                    color: Ink.dim
                }

                Txt {
                    Layout.alignment: Qt.AlignTop
                    text: Notifs.ageOf(earlier.modelData)
                    font.pixelSize: 14
                    color: Ink.dim
                }
            }
        }
    }

    HoverHandler {
        id: hover
    }
}
