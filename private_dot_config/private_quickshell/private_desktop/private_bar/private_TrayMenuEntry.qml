import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.theme

ColumnLayout {
    id: root

    required property var modelData
    property bool expanded: false
    // its children open in a box beside the menu instead of under it
    property bool sideways: false
    readonly property bool roomy: QsWindow.window?.roomy ?? false
    readonly property real pad: roomy ? 18 : 8
    readonly property bool lit: (hover.hovered || QsWindow.window?.submenuRow === root) && modelData.enabled
    readonly property color ink: roomy && lit ? Theme.onAccent : modelData.enabled ? Theme.fg : Theme.fgDim

    signal activated
    signal toggled(var entry, Item row)

    spacing: 1

    Rectangle {
        visible: root.modelData.isSeparator
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.margins: 3
        color: Theme.cardBorder
    }

    Rectangle {
        visible: !root.modelData.isSeparator
        Layout.fillWidth: true
        implicitWidth: row.implicitWidth + 2 * root.pad
        implicitHeight: root.roomy ? 42 : row.implicitHeight + 8
        radius: root.QsWindow.window?.joined ? 13 : root.roomy ? 21 : 8
        color: !root.lit ? "transparent" : root.roomy ? Theme.accClock : Theme.pillHover

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        RowLayout {
            id: row

            x: root.pad
            width: parent.width - 2 * root.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Glyph {
                visible: root.modelData.buttonType !== QsMenuButtonType.None
                size: 14
                text: root.modelData.checkState === Qt.Checked ? "󰄲" : "󰄱"
                color: root.roomy ? root.ink : Theme.fg
            }

            IconImage {
                visible: root.modelData.icon !== ""
                implicitSize: 16
                source: root.modelData.icon
            }

            Txt {
                Layout.fillWidth: true
                text: root.modelData.text.replace(/_(?=\S)/, "")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: root.roomy ? 16 : 14
                color: root.ink
            }

            Glyph {
                visible: root.modelData.hasChildren
                size: 14
                text: root.expanded ? "󰅀" : "󰅂"
                color: root.roomy ? root.ink : Theme.fg
            }
        }

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.modelData.enabled
            onClicked: {
                if (root.modelData.hasChildren) {
                    if (root.sideways) root.toggled(root.modelData, root);
                    else root.expanded = !root.expanded;
                } else {
                    root.modelData.triggered();
                    root.activated();
                }
            }
        }
    }

    Loader {
        Layout.fillWidth: true
        Layout.leftMargin: 10
        active: root.expanded
        source: "TrayMenuList.qml"
        onLoaded: {
            item.menu = root.modelData;
            item.activated.connect(root.activated);
        }
    }
}
