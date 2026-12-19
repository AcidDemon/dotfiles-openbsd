import QtQuick
import QtQuick.Shapes
import qs.bar
import qs.theme
import "HistoryMath.js" as M

// A machine gauge's card, laid out like a dashboard tile: the gauge again with its name and the value now, a span
// switch, a legend that reads each part now or under the pointer, the chart, then min / avg / max and whatever the
// metric adds below (default slot).
Column {
    id: card

    // the family's tones, see Cards
    required property var look
    property string glyph: ""
    property string label: ""
    property string sub: ""
    property color family: card.look.accent
    // the work themes take every family's colour away; the chart keeps the system accent
    readonly property color accent: Base16.muted ? card.look.accent : family
    // 0-100, for the ring round the glyph
    property real ring: 0
    property string value: ""
    property string unit: ""
    property real span: 900000
    // false: a fixed range, named by `spanName`
    property bool spans: true
    property string spanName: ""
    // right of the span switch
    property string range: ""
    // [{ name, value, tone | color, kind: fill | hatch | line | zone | none }]
    property var legend: []
    // [[label, value]]; the last column takes what the others leave
    property var stats: []
    property alias chart: plot
    readonly property real inner: 600
    default property alias extra: more.data

    signal pick(real ms)

    component Mono: Text {
        color: card.look.dim
        font.family: card.look.mono
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Name: Text {
        color: card.look.strong
        font.family: card.look.display
        font.variableAxes: ({ wdth: card.look.stretch })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Arc: ShapePath {
        property real part: 1

        strokeWidth: 3.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: 20
            centerY: 20
            radiusX: 17.5
            radiusY: 17.5
            startAngle: 135
            sweepAngle: 270 * part
        }
    }

    leftPadding: 24
    rightPadding: 24
    topPadding: 20
    bottomPadding: 22
    spacing: 14

    Item {
        width: card.inner
        height: 46

        Item {
            id: seat

            y: 3
            width: 40
            height: 40

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: card.look.seat
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                Arc {
                    strokeColor: Qt.alpha(card.look.line, 0.75)
                }

                Arc {
                    part: Math.max(0, Math.min(1, card.ring / 100))
                    strokeColor: part > 0 ? card.accent : "transparent"
                }
            }

            Glyph {
                anchors.centerIn: parent
                text: card.glyph
                size: 18
                color: card.accent
                renderType: Text.QtRendering
            }
        }

        Name {
            id: title

            x: 54
            y: 1
            text: card.label
            color: card.look.strong
            font.pixelSize: 20
            font.weight: 640
        }

        Mono {
            x: 54
            y: 27
            width: card.inner - x - reading.width - 16
            text: card.sub
            color: card.look.soft
        }

        Row {
            id: reading

            anchors.right: parent.right
            y: -2
            spacing: 5

            Name {
                id: big

                text: card.value
                color: card.look.strong
                font.pixelSize: 38
                font.weight: card.look.weight
                font.features: ({ tnum: 1 })
            }

            Name {
                anchors.baseline: big.baseline
                text: card.unit
                color: card.look.soft
                font.pixelSize: 19
                font.weight: 520
            }
        }
    }

    Item {
        width: card.inner
        height: 32

        Rectangle {
            id: switcher

            readonly property var spans: card.spans ? History.spans : [{ label: card.spanName, ms: card.span }]
            readonly property real cell: card.spans ? 56 : fixedName.advanceWidth + 36

            width: spans.length * cell + 4
            height: 32
            radius: Math.min(height / 2, card.look.radius)
            color: card.look.raised
            border.color: card.look.line

            Rectangle {
                readonly property int at: Math.max(0, switcher.spans.findIndex(s => s.ms === card.span))

                x: 2 + at * switcher.cell
                y: 2
                width: switcher.cell
                height: 28
                radius: Math.max(0, switcher.radius - 2)
                color: Qt.tint(card.look.card, Qt.alpha(card.look.accent, 0.22))
                border.color: card.look.accent

                Behavior on x {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }
            }

            TextMetrics {
                id: fixedName

                font.family: card.look.display
                font.pixelSize: 15
                font.weight: 580
                text: card.spanName
            }

            Row {
                id: names

                x: 2

                Repeater {
                    model: switcher.spans

                    delegate: Item {
                        id: chip

                        required property var modelData

                        width: switcher.cell
                        height: 32

                        Name {
                            anchors.centerIn: parent
                            text: chip.modelData.label
                            color: chip.modelData.ms === card.span ? card.look.strong : area.containsMouse ? Base16.base05 : card.look.soft
                            font.pixelSize: 15
                            font.weight: 580
                        }

                        MouseArea {
                            id: area

                            anchors.fill: parent
                            enabled: card.spans
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.pick(chip.modelData.ms)
                        }
                    }
                }
            }
        }

        Mono {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            text: card.range
            color: card.look.dim
        }
    }

    // the readout: "now", or how long before now the pointer is, then every part's value there
    Row {
        width: card.inner
        height: 20
        spacing: 16

        Mono {
            width: 62
            anchors.verticalCenter: parent.verticalCenter
            text: plot.hit ? M.ago(plot.hit.t - plot.end, !plot.fixed) : "now"
            color: plot.hit ? card.look.accent : card.look.dim
        }

        Repeater {
            // by count, so the entries stay while their values follow the pointer
            model: card.legend.length

            delegate: Row {
                id: entry

                required property int index
                readonly property var part: card.legend[index] ?? ({})
                readonly property color color: part.color ?? plot.tone(part.tone ?? 1)

                anchors.verticalCenter: parent?.verticalCenter
                spacing: 7

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14

                    Rectangle {
                        visible: entry.part.kind === "fill" || entry.part.kind === "zone"
                        anchors.fill: parent
                        radius: 4
                        color: entry.color
                        border.color: entry.part.kind === "zone" ? Qt.alpha(entry.color, 1) : "transparent"
                    }

                    Shape {
                        visible: entry.part.kind === "hatch"
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: Qt.alpha(entry.color, 1)
                            strokeWidth: 1
                            fillGradient: LinearGradient {
                                x1: 0
                                y1: 0
                                x2: 4
                                y2: 4
                                spread: ShapeGradient.RepeatSpread
                                GradientStop { position: 0; color: entry.color }
                                GradientStop { position: 0.45; color: entry.color }
                                GradientStop { position: 0.5; color: Qt.alpha(entry.color, 0.1) }
                                GradientStop { position: 0.95; color: Qt.alpha(entry.color, 0.1) }
                                GradientStop { position: 1; color: entry.color }
                            }

                            PathSvg {
                                path: "M4 0.5 H10 A3.5 3.5 0 0 1 13.5 4 V10 A3.5 3.5 0 0 1 10 13.5 H4 A3.5 3.5 0 0 1 0.5 10 V4 A3.5 3.5 0 0 1 4 0.5 Z"
                            }
                        }
                    }

                    Rectangle {
                        visible: entry.part.kind === "line"
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 2.5
                        radius: 1.25
                        color: entry.color
                    }
                }

                Mono {
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.part.name
                    color: card.look.soft
                }

                Mono {
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.part.value
                    color: card.look.strong
                    font.features: ({ tnum: 1 })
                }
            }
        }
    }

    HistoryChart {
        id: plot

        look: card.look
        width: card.inner
        accent: card.accent
        span: card.span
    }

    Rectangle {
        width: card.inner
        height: 1
        color: Qt.alpha(card.look.line, 0.55)
    }

    Row {
        visible: card.stats.length > 0

        Repeater {
            model: card.stats

            delegate: Column {
                required property var modelData
                required property int index

                readonly property real each: Math.min(128, card.inner / card.stats.length)

                width: index === card.stats.length - 1 ? card.inner - each * index : each
                spacing: 2

                Mono {
                    width: parent.width
                    text: modelData[0]
                    color: card.look.dim
                }

                // smaller rather than past the card's edge, as a monospaced display face would run
                Name {
                    width: parent.width
                    text: modelData[1]
                    color: card.look.strong
                    font.pixelSize: 18
                    font.weight: 620
                    font.features: ({ tnum: 1 })
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 13
                }
            }
        }
    }

    Column {
        id: more

        width: card.inner
        spacing: 8
    }
}
