import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme

// a section header: what stands below, as a small piece of glass so it reads on any wallpaper
Glass {
    id: tag

    property string icon: ""
    property string title: ""
    property string note: ""
    property bool accent: false
    // the text of the key at the end, or a glyph
    property string action: ""
    property string actionGlyph: ""

    signal acted

    width: row.implicitWidth + (button.visible ? 24 : 36) * look.k
    height: 44 * look.k
    radius: height / 2

    Row {
        id: row

        x: 18 * tag.look.k
        height: parent.height
        spacing: 11 * tag.look.k

        IconImage {
            anchors.verticalCenter: parent.verticalCenter
            visible: tag.icon !== ""
            implicitSize: 26 * tag.look.k
            source: tag.icon
            asynchronous: !String(source).startsWith("image://")
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 300 * tag.look.k)
            elide: Text.ElideRight
            text: tag.title
            textFormat: Text.PlainText
            font.pixelSize: tag.look.px(20)
            font.weight: Font.DemiBold
            color: tag.accent ? Theme.accClock : Theme.fg
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: tag.note
            textFormat: Text.PlainText
            font.pixelSize: tag.look.px(16)
            font.weight: Font.Normal
            color: tag.look.soft
        }

        Rectangle {
            id: button

            anchors.verticalCenter: parent.verticalCenter
            visible: tag.action !== "" || tag.actionGlyph !== ""
            width: tag.action !== "" ? label.implicitWidth + 22 * tag.look.k : height
            height: 30 * tag.look.k
            radius: height / 2
            color: Qt.alpha(Theme.fg, mouse.containsMouse ? 0.2 : 0.07)

            Txt {
                id: label

                anchors.centerIn: parent
                visible: tag.action !== ""
                text: tag.action
                font.pixelSize: tag.look.px(15)
            }

            Glyph {
                anchors.centerIn: parent
                text: tag.actionGlyph
                size: 16 * tag.look.k
                color: mouse.containsMouse ? Theme.fg : tag.look.soft
            }

            MouseArea {
                id: mouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: tag.acted()
            }
        }
    }
}
