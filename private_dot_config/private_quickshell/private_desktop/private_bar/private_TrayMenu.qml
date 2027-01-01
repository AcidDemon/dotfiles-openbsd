import QtQuick
import Quickshell
import qs.theme
import "TrayMenuPlace.js" as TrayMenuPlace

// The window keeps its size while the menus in it grow: entries can come late, submenus open in a second box beside
// the menu and unfold in that one, and resizing a mapped popup stalls it or even ends the Wayland connection.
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
    // the entry whose children show in the box beside the menu, and its row. Both go when one of them goes, as when
    // the app rebuilt its menu, or when the entry has no children left
    property QtObject submenu: null
    property Item submenuRow: null
    readonly property bool submenuOpen: submenu !== null && submenuRow !== null && submenu.hasChildren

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
    implicitWidth: Math.min(1240, bar.width - 2 * side)
    implicitHeight: bar.screen.height - Theme.railMarginTop - foot.y - 10
    mask: Region {
        item: box

        Region {
            item: root.submenuOpen ? subBox : null
        }
    }

    onVisibleChanged: if (!visible) dismissed()
    onSubmenuOpenChanged: if (!submenuOpen) {
        submenu = null;
        submenuRow = null;
    }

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
            sideways: true
            onActivated: root.visible = false
            onToggled: (entry, row) => {
                const again = root.submenuRow === row;
                root.submenu = again ? null : entry;
                root.submenuRow = again ? null : row;
            }
        }
    }

    // the sheet's shadow: in the joined look the box beside the menu hangs from nothing, so it is round all round
    HangingSheet {
        visible: root.joined && subBox.visible
        x: subBox.x
        y: subBox.y
        width: subBox.width
        height: subBox.height
        opacity: subBox.opacity
        color: "transparent"
    }

    Rectangle {
        id: subBox

        readonly property var spot: TrayMenuPlace.place(parent.width, parent.height, box.x, box.y, box.width, subList.implicitWidth + 2 * root.pad, height, box.y + (root.submenuRow?.y ?? 0), 6)

        visible: root.submenuOpen
        x: spot.x
        y: spot.y
        width: spot.width
        height: subList.implicitHeight + 2 * root.pad
        opacity: subList.implicitHeight > 0 ? 1 : 0
        color: root.joined ? root.bar.card.fill : Theme.menuBg
        radius: root.joined ? 26 : root.roomy ? 29 : 12
        border {
            width: root.joined ? 0 : 1
            color: Theme.cardBorder
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        TrayMenuList {
            id: subList

            x: root.pad
            y: root.pad
            width: parent.width - 2 * root.pad
            menu: root.submenu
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
