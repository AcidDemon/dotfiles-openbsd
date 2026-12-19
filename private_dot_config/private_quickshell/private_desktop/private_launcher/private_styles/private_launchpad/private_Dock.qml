import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme

// the shelf as a dock under the page dots: most-used apps or emoji, open apps to filter windows by,
// clipboard type keys or calculator history; it cross-fades its contents when the mode changes
Item {
    id: dock

    required property var host
    required property real size
    readonly property var items: host.sources.shelfItems
    readonly property string mode: host.tabMode
    readonly property real k: size / 68
    readonly property bool filtering: items.some(item => item.kind === "appfilter" && item.active)
    // Sources narrows windows to one workspace on Hyprland only
    readonly property bool scoped: mode === "windows" && (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== ""
    readonly property color ring: Theme.light ? Base16.base00 : Base16.mantle

    implicitWidth: body.width
    implicitHeight: body.height
    opacity: items.length > 0 || scoped ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast }
    }

    function windowsOf(entry) {
        return ToplevelManager.toplevels.values.filter(t => t.appId === entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === entry.id);
    }

    Connections {
        target: dock.host

        function onTabModeChanged() {
            crossfade.restart();
        }
    }

    // cast by the dock's bottom only, so it falls below the glass instead of darkening it
    RectangularShadow {
        x: body.x
        y: body.y + body.height - 2 * body.radius
        width: body.width
        height: 2 * body.radius
        radius: body.radius
        offset.y: 20 * dock.k
        blur: 60 * dock.k
        spread: -10 * dock.k
        color: Qt.alpha(Theme.crust, 0.4)
    }

    Rectangle {
        id: body

        anchors.horizontalCenter: parent.horizontalCenter
        width: row.implicitWidth + dock.size * 0.68
        height: dock.size * 1.42 + 13 * dock.k
        radius: dock.size * 0.44
        color: Theme.light ? Qt.alpha(Base16.base00, 0.7) : Qt.alpha(Base16.mantle, 0.62)
        border.width: 1
        border.color: Qt.alpha(Theme.fg, 0.12)

        Behavior on width {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        // swallows clicks, so only empty space closes
        MouseArea {
            anchors.fill: parent
        }

        Row {
            id: row

            anchors.horizontalCenter: parent.horizontalCenter
            y: dock.size * 0.22
            spacing: dock.size * 0.32

            NumberAnimation on opacity {
                id: crossfade

                from: 0
                to: 1
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }

            Txt {
                visible: dock.mode === "calc"
                height: dock.size
                text: "History"
                font.pixelSize: 14 * dock.k
                font.weight: Font.Normal
                color: Theme.fgDim
            }

            Repeater {
                model: dock.scoped ? [{ id: "windows", glyph: "\u{F05AF}", label: "All workspaces" }, { id: "windows-here", glyph: "\u{F0570}", label: "This workspace" }] : []

                delegate: Key {
                    required property var modelData

                    owner: dock

                    glyph: modelData.glyph
                    label: modelData.label
                    active: dock.host.launcher.mode === modelData.id
                    onClicked: dock.host.setMode(modelData.id)
                }
            }

            Rectangle {
                visible: dock.scoped && dock.items.length > 0
                y: 6 * dock.k
                width: 1
                height: dock.size - 12 * dock.k
                color: Qt.alpha(Theme.fg, 0.16)
            }

            Repeater {
                // keyed, so the shelf does not rebuild its icons while DesktopEntries fills
                model: ScriptModel {
                    values: dock.items
                    objectProp: "key"
                }

                delegate: Item {
                    id: slot

                    required property var modelData
                    required property int index
                    readonly property string kind: modelData.kind
                    readonly property bool icon: kind === "app" || kind === "appfilter" || kind === "emoji"
                    readonly property var windows: kind === "app" ? dock.windowsOf(modelData.entry) : []
                    readonly property int badge: kind === "emoji" ? modelData.usage : kind === "appfilter" ? modelData.count : windows.length
                    readonly property int split: (modelData.title ?? "").lastIndexOf(kind === "calc" ? " = " : " ")

                    width: icon ? dock.size : key.width
                    height: dock.size + 13 * dock.k
                    opacity: dock.filtering && kind === "appfilter" && !modelData.active ? 0.45 : 1

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }

                    Item {
                        id: tile

                        visible: slot.icon
                        width: dock.size
                        height: dock.size
                        transformOrigin: Item.Bottom
                        scale: mouse.containsMouse ? 1.12 : 1

                        Behavior on scale {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }

                        IconImage {
                            anchors.fill: parent
                            visible: slot.kind !== "emoji"
                            asynchronous: true
                            source: visible ? (Quickshell.iconPath(slot.modelData.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)) : ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: slot.kind === "emoji"
                            text: slot.modelData.glyph ?? ""
                            font.family: "Noto Color Emoji"
                            font.pixelSize: dock.size * 0.8
                        }

                        // window or use count, ringed in the dock's colour
                        Rectangle {
                            x: parent.width - width + 8 * dock.k
                            y: -6 * dock.k
                            visible: slot.badge > (slot.kind === "emoji" ? 0 : 1)
                            width: Math.max(height, count.implicitWidth + 12 * dock.k)
                            height: 24 * dock.k + 6
                            radius: height / 2
                            color: Theme.accClock
                            border.width: 3
                            border.color: dock.ring

                            Txt {
                                id: count

                                anchors.centerIn: parent
                                text: slot.badge
                                font.pixelSize: 13 * dock.k
                                font.weight: Font.ExtraBold
                                color: Theme.onAccent
                            }
                        }
                    }

                    // running dot; the app a filter is set to gets a wide accent one
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: dock.size + 7 * dock.k
                        visible: slot.icon && (slot.windows.length > 0 || slot.kind === "appfilter")
                        width: slot.modelData.active ? 18 * dock.k : 6 * dock.k
                        height: 6 * dock.k
                        radius: height / 2
                        color: slot.modelData.active ? Theme.accClock : Theme.fg

                        Behavior on width {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }
                    }

                    Txt {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            bottom: tile.top
                            bottomMargin: 10 * dock.k
                        }
                        visible: slot.icon
                        opacity: mouse.containsMouse ? 1 : 0
                        text: slot.kind === "emoji" ? `${slot.modelData.title} · ${slot.badge}` : slot.modelData.title
                        textFormat: Text.PlainText
                        font.pixelSize: 13 * dock.k
                        color: Theme.fg

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animFast }
                        }
                    }

                    Key {
                        id: key

                        owner: dock

                        visible: !slot.icon
                        glyph: slot.kind === "filter" ? ({ all: "\u{F0C08}", text: "\u{F09ED}", images: "\u{F02E9}", links: "\u{F0337}" })[slot.modelData.key] ?? "" : ""
                        label: slot.kind === "filter" ? slot.modelData.title.slice(0, slot.split) : ""
                        count: slot.kind === "filter" ? slot.modelData.title.slice(slot.split + 1) : ""
                        number: slot.kind === "calc" ? slot.index + 1 : 0
                        expression: slot.kind === "calc" ? slot.modelData.expression : ""
                        result: slot.kind === "calc" ? slot.modelData.title.slice(slot.split + 3) : ""
                        active: slot.modelData.active ?? false
                        onClicked: dock.host.pick(slot.modelData, null)
                    }

                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        visible: slot.icon
                        hoverEnabled: true
                        onClicked: dock.host.pick(slot.modelData, slot.windows[0] ?? null)
                    }
                }
            }
        }
    }

    // a text key: clipboard filters and workspace scope (glyph, label, count) or a history entry (number, expression, result)
    component Key: Rectangle {
        id: key

        property var owner
        property string glyph: ""
        property string label: ""
        property string count: ""
        property int number: 0
        property string expression: ""
        property string result: ""
        property bool active: false

        signal clicked

        width: (number > 0 ? history.implicitWidth : line.implicitWidth) + 2 * 22 * owner.k
        height: owner.size
        radius: 18 * owner.k
        color: active ? Theme.accClock : keyMouse.containsMouse ? Qt.alpha(Theme.fg, 0.12) : Qt.alpha(Theme.fg, 0.06)

        Row {
            id: line

            anchors.centerIn: parent
            visible: key.number === 0
            spacing: 12 * owner.k

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: key.glyph
                size: 22 * owner.k
                color: key.active ? Theme.onAccent : Theme.fgDim
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: key.label
                textFormat: Text.PlainText
                font.pixelSize: 18 * owner.k
                font.weight: key.active ? Font.Bold : Font.Medium
                color: key.active ? Theme.onAccent : Theme.fg
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                visible: key.count !== ""
                text: key.count
                textFormat: Text.PlainText
                font.pixelSize: 15 * owner.k
                font.weight: Font.Normal
                color: key.active ? Theme.onAccent : Theme.fgDim
            }
        }

        Column {
            id: history

            anchors.centerIn: parent
            visible: key.number > 0
            spacing: 2 * owner.k

            Row {
                spacing: 8 * owner.k

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22 * owner.k
                    height: width
                    radius: 6 * owner.k
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Theme.fg, 0.25)

                    Txt {
                        anchors.centerIn: parent
                        text: key.number
                        font.pixelSize: 12 * owner.k
                        font.weight: Font.Bold
                        color: Theme.fgDim
                    }
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: key.expression.length > 22 ? `${key.expression.slice(0, 21)}…` : key.expression
                    textFormat: Text.PlainText
                    font.pixelSize: 15 * owner.k
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }
            }

            Txt {
                text: key.result.length > 16 ? `${key.result.slice(0, 15)}…` : key.result
                textFormat: Text.PlainText
                font.pixelSize: 24 * owner.k
                font.weight: Font.DemiBold
                color: Theme.fg
            }
        }

        MouseArea {
            id: keyMouse

            anchors.fill: parent
            hoverEnabled: true
            onClicked: key.clicked()
        }
    }
}
