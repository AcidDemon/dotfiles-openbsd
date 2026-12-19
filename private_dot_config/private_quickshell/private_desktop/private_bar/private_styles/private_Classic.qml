import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../charts"

// One frosted rail across the screen with molded pills on it.
Item {
    id: root

    required property var host
    readonly property Cards cards: Cards {
        host: root.host.card
        look: ({ card: Base16.base00, strong: Theme.fg })
    }
    readonly property Region mask: Region {
        item: rail
    }
    // niri and Hyprland blur behind the frame only, not the shadow below it
    readonly property Region blurRegion: Region {
        item: rail
        radius: Theme.railRadius
    }

    Item {
        id: rail

        width: parent.width
        height: Theme.railHeight

        RectangularShadow {
            anchors.fill: parent
            radius: Theme.railRadius
            blur: 12
            offset.y: 3
            color: Qt.alpha("black", 0.4)
        }

        // frosted: a light tint over the blurred wallpaper
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Base16.base00, 0.75)
            radius: Theme.railRadius
        }

        // rim lit from the top like the launcher, the notification panel and the OSD
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillRule: ShapePath.OddEvenFill
                fillGradient: LinearGradient {
                    y2: rail.height
                    GradientStop { position: 0; color: Qt.alpha("white", 0.6) }
                    GradientStop { position: 0.15; color: Qt.alpha("white", 0.22) }
                    GradientStop { position: 0.6; color: Qt.alpha("white", 0.07) }
                    GradientStop { position: 1; color: Qt.alpha("white", 0.05) }
                }

                PathRectangle {
                    width: rail.width
                    height: rail.height
                    radius: Theme.railRadius
                }
                PathRectangle {
                    x: 2
                    y: 2
                    width: rail.width - 4
                    height: rail.height - 4
                    radius: Theme.railRadius - 2
                }
            }
        }

        RowLayout {
            id: leftRow

            anchors {
                left: parent.left
                leftMargin: 4
                verticalCenter: parent.verticalCenter
            }
            spacing: 0

            Pill {
                pad: 0
                rightInset: 14
                hoverFill: Qt.tint(Theme.pillBg, Qt.alpha(Theme.accPower, 0.22))

                Cell {
                    padLeft: 9
                    padRight: 9
                    hoverable: false
                    onClicked: Power.open = !Power.open

                    Glyph {
                        text: "󰐥"
                        size: 19
                        color: Theme.accPower
                    }
                }
            }

            Workspaces {
                screen: root.host.screen
            }

            MediaGroup { cards: root.cards }
        }

        // truly centred, and never wider than the room on its narrower side
        Island {
            x: (rail.width - width) / 2
            cards: root.cards
            anchors.verticalCenter: parent.verticalCenter
            screenName: root.host.screen?.name ?? ""
            maxWidth: 2 * Math.min(rail.width / 2 - (leftRow.x + leftRow.width), rightRow.x - rail.width / 2) - 24
        }

        RowLayout {
            id: rightRow

            anchors {
                right: parent.right
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            spacing: 0

            SystemGroup { cards: root.cards }
            NetGroup { cards: root.cards; compact: root.host.compact }
            AudioDrawer { cards: root.cards }
            Battery { cards: root.cards }
            UtilGroup { compact: root.host.compact }
            ClockDrawer {}
        }
    }
}
