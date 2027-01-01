import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root

    property var menu: null
    property bool sideways: false

    signal activated
    signal toggled(var entry, Item row)

    spacing: 1

    QsMenuOpener {
        id: opener

        menu: root.menu
    }

    Repeater {
        model: opener.children

        delegate: TrayMenuEntry {
            Layout.fillWidth: true
            sideways: root.sideways
            onActivated: root.activated()
            onToggled: (entry, row) => root.toggled(entry, row)
        }
    }
}
