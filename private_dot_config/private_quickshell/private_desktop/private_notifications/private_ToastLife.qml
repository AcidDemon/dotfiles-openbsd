import QtQuick
import qs.bar
import qs.theme

// A toast's life without its looks: counts down unless hovered, then leaves. A style calls leave(true)
// to dismiss and animates on `leaving`; the notification goes only after leaveMs, so the exit can finish.
Item {
    id: root

    required property var notification
    // everything the toast shows; all of it leaves together
    property var items: [notification]
    property bool hovered: false
    property int timeoutMs: Notifs.timeoutOf(notification)
    property int leaveMs: Theme.animNormal
    property bool leaving: false
    property bool closes: false
    // 1 to 0 while the countdown runs
    property real remaining: 1

    function leave(close) {
        if (leaving) return;
        closes = close;
        leaving = true;
        leaveTimer.start();
    }

    visible: false

    Timer {
        id: leaveTimer

        interval: root.leaveMs
        onTriggered: {
            for (const n of root.items.slice()) {
                if (root.closes) n?.dismiss();
                else if (n) Notifs.popupExpired(n);
            }
        }
    }

    Timer {
        id: timeout

        interval: Math.max(1, root.timeoutMs)
        running: root.timeoutMs > 0 && !root.leaving && !root.hovered
        onTriggered: root.leave(false)
    }

    NumberAnimation on remaining {
        running: timeout.running
        from: 1
        to: 0
        duration: root.timeoutMs
    }

    Connections {
        target: root.notification

        function onBodyChanged() {
            timeout.restart();
        }

        function onSummaryChanged() {
            timeout.restart();
        }
    }
}
