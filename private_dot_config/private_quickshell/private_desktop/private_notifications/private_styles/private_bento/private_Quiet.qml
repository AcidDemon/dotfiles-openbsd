import QtQuick
import QtQuick.Layouts
import qs.bar
import "../../Notify.js" as Notify

// low urgency: one line without a plate
Item {
    id: root

    required property var entry
    property bool selected: false
    property bool toast: false
    property var enterAction: null
    property bool filtering: false
    readonly property var buttons: Notifs.buttonsOf(entry.newest)
    readonly property string line: [Notify.escapeText(entry.newest?.summary ?? ""), Notify.sanitizeBody(entry.newest?.body)].filter(Boolean).join(": ")

    signal opened
    signal picked
    signal closed
    signal ran(var action)

    implicitHeight: 26

    Plate {
        anchors.fill: parent
        visible: root.selected || mouse.containsMouse
        radius: 8
        kind: root.selected ? "selected" : "card"
    }

    Rectangle {
        anchors.fill: parent
        visible: root.selected
        radius: 8
        color: "transparent"
        border.width: 2
        border.color: Kit.accent
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: !root.toast
        onClicked: event => event.button === Qt.RightButton ? root.picked() : root.opened()
    }

    AppIcon {
        x: root.toast ? 27 : 24
        anchors.verticalCenter: parent.verticalCenter
        notification: root.entry.newest
        size: 18
        opacity: 0.8
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: root.toast ? 70 : 65
            rightMargin: root.toast ? 14 : 12
        }
        spacing: 9

        Mono {
            // the keys give way before the message does
            Layout.fillWidth: true
            Layout.minimumWidth: 160
            Layout.preferredWidth: 160
            text: root.line.replace(/<br>/g, " ")
            textFormat: Text.StyledText
            maximumLineCount: 1
            color: root.selected ? Kit.text : Kit.text2
        }

        Repeater {
            model: root.buttons

            delegate: Key {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.maximumWidth: implicitWidth
                implicitHeight: 22
                radius: 6
                labelSize: 12
                label: modelData?.text ?? ""
                // no room for caps on several keys
                hint: !root.selected || root.buttons.length > 1 ? "" : modelData === root.enterAction ? "Enter" : root.filtering ? "Alt 1" : "1"
                onClicked: root.ran(modelData)
            }
        }

        Mono {
            visible: !root.toast
            text: (root.entry.items.length > 1 ? `${root.entry.items.length} times, ` : "") + Notifs.ageOf(root.entry.newest)
            font.pixelSize: 12
            color: Kit.text3
        }

        Kbd {
            visible: root.selected
            text: "Del"
            ink: Kit.text2
        }

        CloseKey {
            onClicked: root.closed()
        }
    }
}
