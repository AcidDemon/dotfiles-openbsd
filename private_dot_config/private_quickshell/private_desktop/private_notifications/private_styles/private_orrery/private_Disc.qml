import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme

// a sender in its socket: its picture if it sent one, else the app icon
Rectangle {
    id: root

    property var notification
    property bool critical: false
    property bool badge: true
    property real size: 50
    // image-path often only names a themed icon again
    readonly property string sent: Notifs.imageOf(notification)
    readonly property bool named: sent.startsWith("image://icon/")
    readonly property string picture: named ? "" : sent
    readonly property string icon: named ? sent : Notifs.iconOf(notification)

    width: size
    height: size
    radius: size / 2
    color: Base16.base02
    border.width: critical ? 2 : 1
    border.color: critical ? Theme.stCritical : Look.line

    ClippingRectangle {
        anchors {
            fill: parent
            margins: 4
        }
        visible: root.picture !== ""
        radius: width / 2
        color: "transparent"

        Image {
            anchors.fill: parent
            source: root.picture
            sourceSize: Qt.size(192, 192)
            fillMode: Image.PreserveAspectCrop
            mipmap: true
            asynchronous: !String(source).startsWith("image://")
        }
    }

    Image {
        anchors.centerIn: parent
        visible: root.picture === ""
        width: root.size * 0.6
        height: width
        source: root.icon
        // decoded larger than the reticle shows it, so growing never upscales
        sourceSize: Qt.size(128, 128)
        mipmap: true
    }

    Text {
        anchors.centerIn: parent
        visible: root.picture === "" && root.icon === ""
        text: "\u{F009A}"
        color: Base16.base05
        font.family: Theme.iconFamily
        font.pixelSize: Math.round(root.size * 0.42)
    }

    Rectangle {
        x: -5
        y: -5
        visible: root.critical && root.badge
        width: 20
        height: 20
        radius: 10
        color: Theme.stCritical

        Text {
            anchors.centerIn: parent
            text: "\u{F0026}"
            color: Theme.onAccent
            font.family: Theme.iconFamily
            font.pixelSize: 12
        }
    }
}
