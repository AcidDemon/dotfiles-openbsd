import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

// the sender's picture, else the app's icon, else a bell
Item {
    id: root

    property var notification: null
    property int count: 0
    property bool onAccent: false
    readonly property color tone: onAccent ? Theme.onAccent : Theme.accClock
    readonly property string sent: notification?.image ?? ""
    // an icon's name or a file's path; only pixels come without the prefix
    readonly property string named: sent.startsWith("image://icon/") ? sent.slice(13) : ""
    readonly property string image: named === "" ? sent : Notify.iconUrl(named)
    readonly property string icon: (named !== "" && image === "" ? Quickshell.iconPath(named, true) : "") || Notifs.iconOf(notification)
    readonly property bool hasPicture: image !== "" && picture.status !== Image.Error
    readonly property bool hasIcon: icon !== "" && appIcon.status !== Image.Error

    ClippingRectangle {
        anchors.fill: parent
        visible: root.hasPicture
        radius: width / 2
        color: "transparent"

        Image {
            id: picture

            anchors.fill: parent
            source: root.image
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(128, 128)
            asynchronous: !String(source).startsWith("image://")
        }
    }

    IconImage {
        id: appIcon

        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: root.hasPicture ? -4 : 0
        }
        visible: root.hasIcon
        implicitSize: Math.round(root.width * (root.hasPicture ? 0.45 : 1))
        source: root.icon
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.hasPicture && !root.hasIcon
        radius: width / 2
        color: Qt.alpha(root.tone, 0.16)

        Sym {
            anchors.centerIn: parent
            text: "\u{F009A}"
            font.pixelSize: Math.round(root.width * 0.5)
            color: root.tone
        }
    }

    CountBadge {
        text: root.count > 1 ? root.count : ""
    }
}
