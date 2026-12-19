import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme

// the sender's picture, else its icon, else a bell
ClippingRectangle {
    id: root

    required property var notification
    property real size: 32
    readonly property string source: Notifs.imageOf(notification) || Notifs.iconOf(notification)

    implicitWidth: size
    implicitHeight: size
    radius: size / 4
    color: "transparent"

    Image {
        id: picture

        anchors.fill: parent
        source: root.source
        fillMode: Image.PreserveAspectCrop
        mipmap: true
        asynchronous: !String(source).startsWith("image://")
    }

    Glyph {
        anchors.centerIn: parent
        visible: root.source === "" || picture.status === Image.Error
        text: "\u{F009A}"
        size: root.size * 0.75
        color: Theme.fgDim
    }
}
