import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.theme

Cell {
    id: root

    required property var modelData
    property bool menuOpen: false
    property real iconSize: 14
    property bool roomyMenu: false
    property bool stemmedMenu: false
    property Item menuAnchor: root
    // light themes draw every tray icon in the text colour: app pixmaps are made for dark bars.
    // colorful leaves the icon theme's own icons as they are
    property bool colorful: false
    readonly property bool symbolic: String(modelData.icon).includes("-symbolic")
    readonly property bool named: String(modelData.icon).startsWith("image://icon/")

    padLeft: 0
    padRight: 0
    spacing: 0
    hoverable: false
    tip: modelData.tooltipTitle || modelData.title

    readonly property bool opensMenuOnLeft: modelData.onlyMenu && modelData.hasMenu

    onPressed: button => {
        if (modelData.hasMenu && (button === Qt.RightButton || (button === Qt.LeftButton && opensMenuOnLeft))) menuOpen = true;
    }
    onClicked: button => {
        if (button === Qt.LeftButton && !opensMenuOnLeft) {
            modelData.activate();
        } else if (button === Qt.MiddleButton) {
            modelData.secondaryActivate();
        }
    }
    onScrolled: steps => modelData.scroll(steps, false)

    IconImage {
        implicitSize: root.iconSize
        source: root.modelData.icon
        scale: root.hovered ? 1.2 : 1
        layer.enabled: root.symbolic || Theme.light && !(root.colorful && root.named)
        layer.effect: MultiEffect {
            brightness: Theme.light ? -1 : 1
            colorization: 1
            colorizationColor: Theme.fg
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
        }
    }

    LazyLoader {
        active: root.menuOpen

        TrayMenu {
            trayItem: root.modelData
            anchorItem: root.menuAnchor
            roomy: root.roomyMenu
            stemmed: root.stemmedMenu
            onDismissed: root.menuOpen = false
        }
    }
}
