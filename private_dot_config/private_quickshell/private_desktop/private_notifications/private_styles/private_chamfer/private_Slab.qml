import QtQuick
import QtQuick.Shapes
import qs.theme

// a thick plate on two cables, swinging `angle` degrees round the axle at (px, py, pz) and seen from `eye`;
// children go on its front face. The edge faces turned toward the eye are drawn, shaded by the light; put a
// SlabCast under it for its shadow.
Item {
    id: slab

    required property SlabEye eye
    property real plateW: 200
    property real plateH: 100
    property real cableLen: 100
    property real cableIn: 28 * eye.u
    property bool lit: false
    property color wireColor: lit ? Look.accent : Look.line
    property real angle: 0
    property real px: 0
    property real py: 0
    property real pz: 0
    readonly property real cutDeep: 22 * eye.u
    readonly property real cutLight: 7 * eye.u
    readonly property real c: Math.cos(angle * Math.PI / 180)
    readonly property real s: Math.sin(angle * Math.PI / 180)
    readonly property alias face: face
    default property alias content: face.data

    // the front outline's corners, clockwise from the top left (light cut there, deep cut top right)
    function cornerX(i) {
        const w = plateW, a = cutLight, b = cutDeep;
        return [a, w - b, w, w, w - a, b, 0, 0][i];
    }

    function cornerY(i) {
        const o = cableLen, h = plateH, a = cutLight, b = cutDeep;
        return [o, o, o + b, o + h - a, o + h, o + h, o + h - b, o + a][i];
    }

    // the plate's edge faces, one per side of the outline; only those turned toward the eye are drawn
    Repeater {
        model: 8

        delegate: SlabPlane {
            id: side

            required property int index
            readonly property real bx: slab.cornerX((index + 1) % 8)
            readonly property real by: slab.cornerY((index + 1) % 8)
            readonly property real len: Math.hypot(bx - ax, by - ay)
            // the outward normal, turned with the swing: toward the eye or not, toward the light or not
            readonly property real facing: uy * (eye.x - wx) - ux * (c * (eye.y - wy) + s * (d - wz))
            readonly property real lit: uy * eye.lightX - ux * (c * eye.lightY + s * eye.lightZ)

            hang: slab
            ax: slab.cornerX(index)
            ay: slab.cornerY(index)
            ux: (bx - ax) / len
            uy: (by - ay) / len
            vy: 0
            vz: -1
            width: len
            height: eye.thick
            visible: facing > 0

            Rectangle {
                anchors.fill: parent
                antialiasing: true
                color: Theme.light ? Base16.base02 : Base16.base03
            }

            Rectangle {
                anchors.fill: parent
                antialiasing: true
                color: "black"
                opacity: (Theme.light ? 0.04 : 0.1) + (Theme.light ? 0.24 : 0.4) * (0.5 - 0.5 * side.lit)
            }

            // the bevel where the edge meets the face: catches the light, carries the accent when lit
            Rectangle {
                width: parent.width
                height: Math.max(1.5, 2 * side.eye.u)
                antialiasing: true
                color: slab.lit ? Look.accent : Theme.light ? "white" : Base16.base04
                opacity: slab.lit ? 0.85 : 0.25 + 0.6 * Math.max(0, side.lit)
            }

            // the back rim, so the edge stands off the wallpaper
            Rectangle {
                y: parent.height - height
                width: parent.width
                height: 1
                antialiasing: true
                color: "black"
                opacity: Theme.light ? 0.18 : 0.4
            }
        }
    }

    SlabPlane {
        hang: slab
        width: slab.plateW
        height: slab.cableLen + slab.plateH

        Repeater {
            model: 2

            delegate: Rectangle {
                required property int index

                x: (index ? slab.plateW - slab.cableIn : slab.cableIn) - 1
                width: 2
                height: slab.cableLen + 4
                antialiasing: true
                color: slab.wireColor

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }
        }

        Item {
            id: face

            y: slab.cableLen
            width: slab.plateW
            height: slab.plateH

            Outline {
                id: plate

                anchors.fill: parent
                deep: slab.cutDeep
                light: slab.cutLight
                fill: slab.lit ? Qt.tint(Look.plateFill, Qt.alpha(Look.accent, Theme.light ? 0.1 : 0.06)) : Look.plateFill
                stroke: slab.lit ? Qt.alpha(Look.accent, 0.7) : Look.hairline
            }

            // soft gloss from above; it brightens as the face tips toward the light
            Shape {
                anchors.fill: parent
                opacity: Math.max(0, Math.min(1, 0.55 - slab.angle * 0.05))
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0
                        y1: 0
                        x2: 0
                        y2: slab.plateH * 0.6
                        GradientStop { position: 0; color: Qt.alpha("white", Theme.light ? 0.5 : 0.07) }
                        GradientStop { position: 1; color: Qt.alpha("white", 0) }
                    }

                    PathSvg { path: plate.path }
                }
            }

            Edges {
                anchors.fill: parent
                shape: plate
                lit: slab.lit
                color: slab.lit ? Look.accent : Look.line
            }

            // the lit top edge, as on the bar's clock
            Rectangle {
                x: plate.tl + 6 * slab.eye.u
                y: 4
                width: slab.plateW - plate.tl - plate.tr - 12 * slab.eye.u
                height: 2
                color: slab.lit ? Look.accent : Qt.alpha(Look.line, 0.5)
            }

            Repeater {
                model: 2

                delegate: Rectangle {
                    required property int index

                    x: (index ? slab.plateW - slab.cableIn : slab.cableIn) - 4
                    y: 8
                    width: 8
                    height: 8
                    color: Look.seatFill
                    border.color: slab.wireColor
                    border.width: 2
                }
            }

            Brackets {
                anchors.fill: parent
                anchors.margins: -7
                deep: slab.cutDeep + 4
                arm: 14
                shown: slab.lit
            }
        }
    }
}
