import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// a notification on one line: low urgency in the hub, older drops among the toasts
Item {
    id: root

    required property var notification
    property bool quiet: false
    // the hub's big icons above and below; the small one sits in the middle of their column
    property bool aligned: false
    property bool selected: false
    property bool closable: false
    // older messages of the same sender, as a number
    property int more: 0
    readonly property var action: Notifs.buttonsOf(notification)[0] ?? null

    signal activated(var action)
    signal dismissed

    implicitHeight: 46

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 14
            rightMargin: 14
        }
        spacing: 12

        NoteIcon {
            Layout.leftMargin: root.aligned ? 9 : 0
            Layout.rightMargin: root.aligned ? 13 : 0
            implicitWidth: 26
            opacity: root.quiet ? 0.8 : 1
            notification: root.notification
        }

        Txt {
            Layout.preferredWidth: Math.min(root.width * 0.45, Math.ceil(implicitWidth))
            text: root.notification?.summary ?? ""
            maximumLineCount: 1
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: root.quiet ? 15 : 16
            font.weight: root.quiet ? Font.Medium : Font.DemiBold
            color: root.quiet ? Ink.text : Theme.fg
        }

        Txt {
            Layout.fillWidth: true
            text: Notify.sanitizeBody(root.notification?.body ?? "").replace(/<br>/g, " ")
            textFormat: Text.StyledText
            elide: Text.ElideRight
            font.pixelSize: 15
            font.weight: Font.Normal
            color: Ink.dim
        }

        Blip {
            visible: root.action !== null
            implicitHeight: 28
            label: root.action?.text ?? ""
            fill: root.selected ? Ink.wellHigh : Ink.well
            onClicked: root.activated(root.action)
        }

        Txt {
            text: Notifs.ageOf(root.notification)
            font.pixelSize: 14
            color: Ink.dim
        }

        Blip {
            visible: root.more > 0
            enabled: false
            opacity: 1
            implicitHeight: 26
            implicitWidth: 30
            label: `${root.more + 1}`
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

    HoverHandler {
        id: hover
    }
}
