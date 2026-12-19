import QtQuick
import Quickshell.Widgets
import qs.bar

// the notification's picture with the app's icon on its corner, or the icon alone
Item {
    id: root

    required property var notification
    property real size: 38
    readonly property string sent: Notifs.imageOf(notification)
    // many senders put their icon's name there
    readonly property bool named: sent.startsWith("image://icon/")
    readonly property string image: named ? "" : sent
    readonly property string icon: Notifs.iconOf(notification) || (named ? sent : "")

    implicitWidth: size
    implicitHeight: size

    ClippingRectangle {
        anchors.fill: parent
        visible: root.image !== ""
        radius: 9
        color: "transparent"

        Image {
            anchors.fill: parent
            source: root.image
            sourceSize: Qt.size(2 * root.size, 2 * root.size)
            fillMode: Image.PreserveAspectCrop
            asynchronous: !String(source).startsWith("image://")
        }
    }

    IconImage {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: root.image === "" ? 0 : -4
        }
        visible: root.icon !== ""
        implicitSize: root.image === "" ? root.size : Math.round(root.size / 2)
        source: root.icon
    }

    Glyph {
        anchors.centerIn: parent
        visible: root.image === "" && root.icon === ""
        text: "\u{F009A}"
        size: Math.round(root.size * 0.7)
        color: Kit.text2
    }
}
