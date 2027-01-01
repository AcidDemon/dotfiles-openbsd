import QtQuick

// The desktop in small: the bar, and the launcher or the notifications, in the styles their rings show and where they
// are on the screen; the lock screen or the power menu while that is chosen. Nothing in here toggles visible: it sits in
// a hidden layer, which would not pick the change up.
Item {
    id: root

    required property var host
    readonly property real opened: (1 - host.lockShown) * (1 - host.powerShown)

    component Layer: Repeater {
        id: rep

        required property int part
        property real shown: 1
        // the desktop is about to show this part
        property bool wanted: true
        readonly property var wheel: root.host.wheels[part]

        model: wheel.list

        Sketch {
            required property string modelData
            required property int index

            width: root.width
            height: rep.part === 0 ? root.host.barHeight * root.width / root.host.width : root.height
            opacity: rep.shown * rep.wheel.weight(index)
            host: root.host
            part: rep.part
            style: modelData
            whole: true
            needed: (rep.wanted || rep.shown > 0) && (root.host.reading > 1 || rep.wheel.weight(index) > 0)
        }
    }

    Layer {
        part: 0
    }

    Layer {
        part: 2
        shown: root.host.notificationsShown * root.opened
        wanted: root.host.selected === 2
    }

    Layer {
        part: 1
        shown: (1 - root.host.notificationsShown) * root.opened
        wanted: root.host.selected !== 2
    }

    Layer {
        part: 3
        shown: root.host.lockShown
        wanted: root.host.selected === 3
    }

    Layer {
        part: 4
        shown: root.host.powerShown
        wanted: root.host.selected === 4
    }
}
