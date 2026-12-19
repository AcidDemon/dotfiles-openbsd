import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme

// a window: cropped from the screen captured at open when niri shows it there, otherwise a card
Item {
    id: root

    required property var sc
    required property var item
    readonly property var g: sc.g
    readonly property var toplevel: item.toplevel
    readonly property var info: sc.windowInfo(toplevel)
    readonly property real boxHeight: Math.min(Math.round(width * 0.56), height - (g.compact ? 220 : 280))

    Column {
        width: parent.width
        spacing: root.g.compact ? 28 : 40

        Item {
            width: root.width
            height: shot.visible ? shot.height : root.boxHeight

            Shot {
                id: shot

                anchors.horizontalCenter: parent.horizontalCenter
                visible: rect !== null
                sc: root.sc
                toplevel: root.toplevel
                boxWidth: root.width
                boxHeight: root.boxHeight
                radius: 16
            }

            Rectangle {
                anchors.fill: parent
                visible: !shot.visible
                radius: 16
                color: root.sc.card

                Column {
                    anchors.centerIn: parent
                    spacing: 28

                    IconImage {
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitSize: root.g.compact ? 128 : 176
                        source: Quickshell.iconPath(root.item.icon, true)
                    }

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.sc.windowReason(root.toplevel)
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.compact ? 16 : 18
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }
            }

            Rectangle {
                x: (shot.visible ? shot.x : 0) + 14
                y: (shot.visible ? shot.y + shot.height : root.boxHeight) - height - 12
                visible: root.info.workspace !== null
                width: chip.implicitWidth + 36
                height: 26
                radius: 8
                color: Qt.alpha(Theme.crust, 0.8)

                Rectangle {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: shot.visible ? Base16.base0B : root.sc.dim
                }

                Txt {
                    id: chip

                    x: 26
                    anchors.verticalCenter: parent.verticalCenter
                    text: `workspace ${root.info.workspace?.name ?? root.info.workspace?.idx ?? ""}`
                    textFormat: Text.PlainText
                    font.pixelSize: 12
                }
            }
        }

        Row {
            spacing: 48

            Column {
                width: root.width - (map.visible ? map.width + parent.spacing : 0)
                spacing: root.g.compact ? 12 : 18

                Title {
                    width: parent.width
                    text: root.toplevel.title || root.sc.appName(root.toplevel.appId)
                    font.pixelSize: root.g.compact ? 64 : 84
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: root.g.compact ? 40 : 52
                }

                Txt {
                    width: parent.width
                    text: root.sc.appName(root.toplevel.appId) === root.toplevel.appId ? root.toplevel.appId : `${root.sc.appName(root.toplevel.appId)}, ${root.toplevel.appId}`
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.g.compact ? 16 : 18
                    font.weight: Font.Normal
                    color: root.sc.dim
                }

                Item {
                    width: 1
                    height: root.g.compact ? 12 : 18
                }

                Stats {
                    sc: root.sc
                    facts: root.sc.windowFacts(root.toplevel)
                }
            }

            // niri's workspaces on this output as rows of columns, the window's column lit
            Column {
                id: map

                readonly property var niri: root.info.niri
                readonly property real unit: (root.g.compact ? 240 : 320) / root.sc.sw
                readonly property var rows: {
                    if (!niri || !root.info.workspace) return [];
                    return Niri.workspaces.filter(w => w.output === root.info.workspace.output).sort((a, b) => a.idx - b.idx).slice(0, 8).map(w => {
                        const widths = {};
                        for (const win of Niri.windows) {
                            const pos = win.workspace_id === w.id ? win.layout?.pos_in_scrolling_layout : null;
                            if (pos) widths[pos[0]] = Math.max(widths[pos[0]] ?? 0, win.layout.tile_size[0]);
                        }
                        return { workspace: w, columns: Object.keys(widths).map(Number).sort((a, b) => a - b).map(index => ({ index, width: widths[index] })) };
                    });
                }

                width: root.g.compact ? 280 : 360
                visible: rows.length > 0
                spacing: 10

                Row {
                    spacing: 10
                    bottomPadding: 4

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0570}"
                        size: 16
                        color: root.sc.dim
                    }

                    Txt {
                        text: {
                            const pos = map.niri?.layout?.pos_in_scrolling_layout;
                            const ws = root.info.workspace;
                            return pos ? `Column ${pos[0]} on workspace ${ws?.name ?? ws?.idx}` : `Floating on workspace ${ws?.name ?? ws?.idx}`;
                        }
                        textFormat: Text.PlainText
                        font.pixelSize: 14
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }

                Repeater {
                    model: map.rows

                    delegate: Row {
                        id: wsRow

                        required property var modelData
                        readonly property bool mine: modelData.workspace.id === map.niri.workspace_id

                        spacing: 12

                        Txt {
                            width: 28
                            anchors.verticalCenter: parent.verticalCenter
                            text: wsRow.modelData.workspace.name ?? wsRow.modelData.workspace.idx
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: wsRow.mine ? Font.DemiBold : Font.Normal
                            color: wsRow.mine ? Theme.fg : root.sc.dim
                        }

                        Row {
                            spacing: 6

                            Repeater {
                                model: wsRow.modelData.columns

                                delegate: Rectangle {
                                    required property var modelData

                                    width: Math.max(12, modelData.width * map.unit)
                                    height: 30
                                    radius: 5
                                    color: wsRow.mine && modelData.index === map.niri.layout?.pos_in_scrolling_layout?.[0] ? root.sc.accent : Base16.base02
                                    border.width: wsRow.mine ? 1 : 0
                                    border.color: Base16.base03
                                }
                            }

                            Txt {
                                visible: wsRow.modelData.columns.length === 0
                                height: 30
                                text: "empty"
                                textFormat: Text.PlainText
                                font.pixelSize: 13
                                font.weight: Font.Normal
                                color: Base16.overlay0
                            }
                        }
                    }
                }
            }
        }
    }
}
