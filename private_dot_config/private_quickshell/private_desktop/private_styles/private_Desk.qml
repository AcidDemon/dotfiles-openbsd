import QtQuick

// The desktop in small under the bar ring, with the launcher or the notifications open in the styles their rings show;
// while the lock screen or the power menu is chosen it shows that over everything. Nothing in here toggles visible:
// it sits in a hidden layer, which would not pick the change up.
Item {
    id: root

    required property var host
    // the bar ring's front picture lies over the top
    property real cover: 0

    component Layer: Repeater {
        id: rep

        required property int part
        property rect area
        property real shown: 1
        // the desktop is about to show this part
        property bool wanted: true
        readonly property var wheel: root.host.wheels[part]

        model: wheel.list

        Sketch {
            required property string modelData
            required property int index
            readonly property real weight: rep.shown * rep.wheel.weight(index)

            x: rep.area.x
            y: rep.area.y
            width: rep.area.width
            height: rep.area.height
            opacity: weight
            host: root.host
            part: rep.part
            style: modelData
            needed: (rep.wanted || rep.shown > 0) && (root.host.warm || Math.abs(rep.wheel.wrap(index - rep.wheel.pos)) < 1.5)
        }
    }

    Layer {
        part: 2
        area: Qt.rect(0, root.cover, root.width, root.height * 0.62)
        shown: root.host.notificationsShown
        wanted: root.host.selected === 2
    }

    Layer {
        part: 1
        area: Qt.rect(0, root.height * 0.36, root.width, root.height * 0.6)
        shown: 1 - root.host.notificationsShown
        wanted: root.host.selected !== 2
    }

    // the lock screen hides the desktop
    Image {
        anchors.fill: parent
        opacity: root.host.lockShown
        source: root.host.loaded && root.host.wallpaper !== "" && (root.host.selected === 3 || root.host.lockShown > 0) ? "file://" + root.host.wallpaper : ""
        sourceSize.width: 2048
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        opacity: root.host.powerShown * 0.55
        color: root.host.colors.crust
    }

    Layer {
        part: 3
        area: Qt.rect(0, 0, root.width, root.height)
        shown: root.host.lockShown
        wanted: root.host.selected === 3
    }

    Layer {
        part: 4
        area: Qt.rect(0, root.height * 0.18, root.width, root.height * 0.64)
        shown: root.host.powerShown
        wanted: root.host.selected === 4
    }
}
