import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Notify.js" as Notify

Item {
    id: root

    required property var notification
    property bool critical: false
    property color ground: Ink.body
    readonly property string sent: notification?.image ?? ""
    // an icon name sent as the picture is still an icon, a path is a picture
    readonly property string named: sent.startsWith("image://icon/") ? sent.slice(13) : ""
    readonly property string image: named === "" ? sent : Notify.iconUrl(named)
    readonly property string appIcon: (named !== "" && image === "" ? Quickshell.iconPath(named, true) : "") || Notifs.iconOf(notification)
    readonly property bool pictured: image !== "" && picture.status !== Image.Error

    implicitWidth: 44
    implicitHeight: width

    ClippingRectangle {
        anchors.fill: parent
        visible: root.pictured
        radius: width * 0.32
        color: "transparent"

        Image {
            id: picture

            anchors.fill: parent
            source: root.image
            sourceSize: Qt.size(88, 88)
            fillMode: Image.PreserveAspectCrop
            asynchronous: !String(source).startsWith("image://")
        }
    }

    IconImage {
        anchors.fill: parent
        visible: !root.pictured && root.appIcon !== ""
        source: root.appIcon
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.pictured && root.appIcon === ""
        radius: width / 2
        color: Ink.wellHigh

        Glyph {
            anchors.centerIn: parent
            text: "\u{F009A}"
            size: root.width * 0.5
            color: Ink.dim
        }
    }

    IconImage {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: -5
        }
        visible: !root.critical && root.width > 30 && root.pictured && root.appIcon !== ""
        implicitSize: 22
        source: root.appIcon
    }

    Rectangle {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: -9
        }
        visible: root.critical
        width: 26
        height: 26
        radius: 13
        color: root.ground

        Rectangle {
            anchors {
                fill: parent
                margins: 3
            }
            radius: 10
            color: Ink.alarm

            Glyph {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -1
                text: "\u{F0026}"
                size: 13
                color: Theme.onAccent
            }
        }
    }
}
