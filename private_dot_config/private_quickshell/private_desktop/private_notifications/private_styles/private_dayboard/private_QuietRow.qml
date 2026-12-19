import QtQuick
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// low urgency: one line
Item {
    id: row

    required property var entry
    required property var look
    property bool selected: false
    property bool sunk: false
    property bool leaving: false
    readonly property real k: look.k
    readonly property real radius: 14 * k
    readonly property var note: entry.newest

    signal hovered(var event, Item area)
    signal run(var action)

    implicitHeight: 46 * k
    opacity: leaving ? 0 : sunk ? 0.22 : 1

    Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: !row.sunk
        hoverEnabled: true
        onPositionChanged: event => row.hovered(event, area)
        onClicked: row.run(null)
    }

    AppIcon {
        id: icon

        x: 14 * row.k
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 24 * row.k
        look: row.look
        note: row.note
    }

    Txt {
        id: title

        anchors {
            left: icon.right
            leftMargin: 12 * row.k
            verticalCenter: parent.verticalCenter
        }
        width: Math.min(implicitWidth, row.width * 0.45)
        text: row.note?.summary || row.entry.name
        textFormat: Text.PlainText
        maximumLineCount: 1
        elide: Text.ElideRight
        font.pixelSize: row.look.px(17)
        font.weight: Font.Normal
        color: Theme.fg
    }

    Txt {
        anchors {
            left: title.right
            leftMargin: 12 * row.k
            right: age.left
            rightMargin: (row.selected ? 90 : 12) * row.k
            baseline: title.baseline
        }
        text: Notify.sanitizeBody(row.note?.body).replace(/<br>/g, " ")
        textFormat: Text.StyledText
        maximumLineCount: 1
        elide: Text.ElideRight
        font.pixelSize: row.look.px(16)
        font.weight: Font.Normal
        color: row.look.soft
    }

    // the selection's keys stand here instead, and need more room
    Txt {
        id: age

        anchors {
            right: parent.right
            rightMargin: 14 * row.k
            verticalCenter: parent.verticalCenter
        }
        opacity: row.selected ? 0 : 1
        text: Notifs.ageOf(row.note)
        font.pixelSize: row.look.px(15)
        font.weight: Font.Normal
        color: row.look.soft
    }
}
