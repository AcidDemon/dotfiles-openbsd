import QtQuick
import qs.bar
import qs.theme

// Slides a card in from the right and folds it away again.
Item {
    id: root

    required property var notification
    // earlier messages of the same sender, newest first
    property var older: []
    property alias timeoutMs: life.timeoutMs
    property int bodyLines: 10
    property real opacityLevel: 1
    property bool selected: false
    property bool entered: false

    signal activated(var action)

    implicitHeight: entered && !life.leaving ? card.implicitHeight : 0

    Component.onCompleted: entered = true

    Behavior on implicitHeight {
        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
    }

    ToastLife {
        id: life

        notification: root.notification
        items: [root.notification].concat(root.older)
        hovered: card.hovered
    }

    NotificationCard {
        id: card

        width: parent.width
        notification: root.notification
        older: root.older
        bodyLines: root.bodyLines
        selected: root.selected
        remaining: life.timeoutMs > 0 ? life.remaining : -1
        opacity: life.leaving ? 0 : root.opacityLevel
        layer.enabled: root.opacityLevel < 1
        slide: root.entered && !life.leaving ? 0 : width + 20
        onCloseRequested: life.leave(true)
        onActivated: action => root.activated(action)

        Behavior on opacity {
            NumberAnimation { duration: Theme.animNormal }
        }
    }
}
