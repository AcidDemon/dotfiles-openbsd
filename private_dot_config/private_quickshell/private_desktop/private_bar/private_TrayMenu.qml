import QtQuick
import Quickshell
import qs.theme

// The window keeps its size while the menu in it grows: entries can come late and submenus unfold,
// and resizing a mapped popup stalls it or even ends the Wayland connection.
PopupWindow {
    id: root

    required property var trayItem
    required property Item anchorItem
    readonly property bool opened: list.implicitHeight > 0
    // larger, with pills for entries
    property bool roomy: false
    property bool stemmed: false
    readonly property var bar: anchorItem.QsWindow.window
    // flows out of the bar like its cards
    readonly property bool joined: bar.card.joined
    readonly property real gap: joined ? 0 : stemmed ? 22 : roomy ? 14 : 6
    readonly property real pad: joined ? 14 : roomy ? 8 : 5
    // as far from the screen's edge as every other menu
    readonly property real side: joined ? 0 : Theme.railMarginSide - bar.margins.left
    // bottom centre of the icon, in the bar
    readonly property point foot: anchorItem.mapToItem(null, anchorItem.width / 2, anchorItem.height)

    signal dismissed

    anchor {
        window: root.bar
        rect.x: Math.max(root.side, Math.min(root.foot.x - root.implicitWidth / 2, root.bar.width - root.side - root.implicitWidth))
        rect.y: root.foot.y
        edges: Edges.Top | Edges.Left
        gravity: Edges.Bottom | Edges.Right
    }
    grabFocus: true
    color: "transparent"
    visible: true
    implicitWidth: 700
    implicitHeight: bar.screen.height - Theme.railMarginTop - foot.y - 10
    mask: Region {
        item: box
    }

    onVisibleChanged: if (!visible) dismissed()

    HangingSheet {
        id: sheet

        visible: root.joined
        x: box.x
        y: box.y
        width: box.width
        height: box.height
        opacity: box.opacity
        color: root.bar.card.fill
        sheets: root.bar.card.sheets ?? []
        foot: root.foot.x
        room: root.bar.width
    }

    Rectangle {
        id: box

        x: root.joined ? sheet.place - root.anchor.rect.x : Math.max(0, Math.min(root.foot.x - root.anchor.rect.x - width / 2, parent.width - width))
        y: root.opened ? root.gap : 0
        width: Math.min(list.implicitWidth + 2 * root.pad, parent.width)
        height: list.implicitHeight + 2 * root.pad
        opacity: root.opened ? 1 : 0
        color: root.joined ? "transparent" : Theme.menuBg
        radius: root.roomy ? 29 : 12
        border {
            width: root.joined ? 0 : 1
            color: Theme.cardBorder
        }

        Behavior on y {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        TrayMenuList {
            id: list

            x: root.pad
            y: root.pad
            width: parent.width - 2 * root.pad
            menu: root.trayItem.menu
            onActivated: root.visible = false
        }
    }
    Stem {
        visible: root.stemmed
        x: root.foot.x - root.anchor.rect.x - width / 2
        height: box.y
        opacity: box.opacity
    }
}
