import QtQuick
import Quickshell
import qs.bar
import qs.notifications

Item {
    id: root

    required property var host
    readonly property Item maskItem: stack

    Column {
        id: stack

        x: 10
        y: 6
        width: 450
        spacing: 8

        Repeater {
            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: NotificationSlot {
                required property var modelData

                width: stack.width
                notification: modelData
                opacityLevel: 0.92
                timeoutMs: Notifs.timeoutOf(modelData)
                bodyLines: 5
                onActivated: action => Notifs.activate(modelData, action)
            }
        }
    }
}
