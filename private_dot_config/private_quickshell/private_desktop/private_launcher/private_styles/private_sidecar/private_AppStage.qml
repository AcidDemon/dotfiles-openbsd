import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme

// an app: hero, its open windows (the first one cropped from the screen when niri shows it) and its .desktop facts
Item {
    id: root

    required property var sc
    required property var item
    readonly property var g: sc.g
    readonly property var entry: item.entry
    // the style pictures stay on the disk, so no titles in them
    readonly property var windows: Quickshell.env("QS_PICTURES_STATE") ? [] : ToplevelManager.toplevels.values.filter(t => t.appId === entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === entry.id)
    readonly property var shown: windows.find(t => sc.windowInfo(t).rect) ?? null
    readonly property real thumbW: Math.min(g.thumbW, width)
    readonly property real splitGap: g.compact ? 28 : 56
    readonly property var facts: [
        ["Command", entry.execString, true],
        ["Entry", `${entry.id}.desktop`],
        ["Categories", entry.categories.join(", ")],
        ["Keywords", entry.keywords.join(", ")],
        ["Launched", item.usage === 1 ? "once" : item.usage > 1 ? `${item.usage} times` : "never"],
        ["Windows", windows.length > 0 ? `${windows.length} open` : "none open"],
        ["Terminal", entry.runInTerminal ? "runs in a terminal" : ""]
    ].filter(fact => fact[1])

    Column {
        width: parent.width

        Row {
            spacing: root.g.compact ? 28 : 40

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: root.g.heroI
                source: Quickshell.iconPath(root.entry.icon, true)
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: root.width - root.g.heroI - parent.spacing

                Title {
                    width: parent.width
                    text: root.entry.name
                    font.pixelSize: root.g.titleS
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Math.round(root.g.titleS * 0.5)
                }

                Txt {
                    width: parent.width
                    topPadding: root.g.compact ? 12 : 16
                    visible: text !== ""
                    text: root.entry.genericName
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.g.compact ? 18 : 21
                    font.weight: Font.Normal
                    color: root.sc.dim
                }

                Txt {
                    width: parent.width
                    topPadding: 8
                    visible: text !== ""
                    text: root.entry.comment
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.g.compact ? 16 : 18
                    font.weight: Font.Normal
                }
            }
        }

        Item {
            width: 1
            height: root.g.compact ? 36 : 56
        }

        Flow {
            width: root.width
            spacing: root.splitGap

            Column {
                width: root.thumbW
                visible: root.windows.length > 0 || root.entry.actions.length > 0
                spacing: 14

                Row {
                    visible: root.windows.length > 0
                    spacing: 10

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F05AF}"
                        size: 16
                        color: root.sc.dim
                    }

                    Txt {
                        text: root.windows.length === 1 ? "1 open window" : `${root.windows.length} open windows`
                        textFormat: Text.PlainText
                        font.pixelSize: 14
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }

                Shot {
                    visible: rect !== null
                    sc: root.sc
                    toplevel: root.shown
                    boxWidth: root.thumbW
                    boxHeight: root.g.thumbH
                    radius: 14
                }

                Row {
                    visible: root.shown !== null
                    spacing: 14

                    Txt {
                        id: shownTitle

                        text: root.shown?.title ?? ""
                        textFormat: Text.PlainText
                        font.weight: Font.DemiBold
                    }

                    Txt {
                        anchors.baseline: shownTitle.baseline
                        text: root.shown ? root.sc.windowFacts(root.shown).filter(f => f[0] !== "App").map(f => `${f[0].toLowerCase()} ${f[1]}`).join("   ") : ""
                        textFormat: Text.PlainText
                        font.pixelSize: 14
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }

                // the rest of the app's windows, or all of them when none is on screen
                Repeater {
                    model: root.windows.filter(t => t !== root.shown).slice(0, 5)

                    delegate: Item {
                        id: other

                        required property var modelData

                        width: root.thumbW
                        height: 40

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: Base16.base02
                        }

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - wsText.implicitWidth - 20
                            text: other.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 15
                            font.weight: Font.Normal
                        }

                        Txt {
                            id: wsText

                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            text: {
                                const ws = root.sc.windowInfo(other.modelData).workspace;
                                return ws ? `workspace ${ws.name ?? ws.idx}` : "";
                            }
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            color: root.sc.dim
                        }
                    }
                }

                // the .desktop actions, also in the action bar with their Alt keys
                Row {
                    visible: root.entry.actions.length > 0
                    topPadding: root.windows.length > 0 ? 26 : 0
                    spacing: 10

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0E8E}"
                        size: 16
                        color: root.sc.dim
                    }

                    Txt {
                        text: "Actions"
                        textFormat: Text.PlainText
                        font.pixelSize: 14
                        font.weight: Font.Normal
                        color: root.sc.dim
                    }
                }

                Repeater {
                    model: root.entry.actions.slice(0, 9)

                    delegate: Item {
                        id: action

                        required property var modelData
                        required property int index

                        width: root.thumbW
                        height: 44

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: Base16.base02
                        }

                        Kbd {
                            anchors.verticalCenter: parent.verticalCenter
                            text: `Alt ${action.index + 1}`
                        }

                        Txt {
                            x: 74
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x
                            text: action.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 15
                            font.weight: Font.Normal
                            color: actionMouse.containsMouse ? root.sc.accent : Theme.fg
                        }

                        MouseArea {
                            id: actionMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.sc.runAction(root.entry, action.modelData)
                        }
                    }
                }
            }

            Facts {
                sc: root.sc
                boxWidth: root.g.compact || (root.windows.length === 0 && root.entry.actions.length === 0) ? root.width : root.width - root.thumbW - root.splitGap
                columns: root.g.compact ? 2 : 1
                facts: root.facts
            }
        }
    }
}
