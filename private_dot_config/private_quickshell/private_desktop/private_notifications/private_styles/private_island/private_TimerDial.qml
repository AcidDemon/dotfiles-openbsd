import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.bar
import qs.theme
import "../../Duration.js" as Duration

Column {
    id: root

    readonly property bool idle: ShellTimer.phase === "idle"
    readonly property bool running: ShellTimer.phase === "running"
    readonly property var presets: [3, 5, 10, 25]

    signal releaseFocus

    function short(milliseconds) {
        return Duration.formatClock(milliseconds).replace(/^0(\d)/, "$1");
    }

    function startOrPause() {
        if (running) ShellTimer.pause();
        else ShellTimer.start();
    }

    function begin(milliseconds) {
        if (milliseconds <= 0) return;
        ShellTimer.select(milliseconds);
        ShellTimer.start();
        custom.text = "";
        releaseFocus();
    }

    spacing: 14

    RowLayout {
        width: root.width
        height: 84
        spacing: 16

        Shape {
            id: ring

            readonly property real part: root.idle || ShellTimer.durationMs === 0 ? 0 : ShellTimer.remainingMs / ShellTimer.durationMs

            Layout.preferredWidth: 80
            Layout.preferredHeight: 80
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 7
                strokeColor: Ink.well
                fillColor: "transparent"

                PathAngleArc {
                    centerX: 40
                    centerY: 40
                    radiusX: 36
                    radiusY: 36
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeWidth: 7
                strokeColor: ring.part > 0 ? Ink.accent : "transparent"
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: 40
                    centerY: 40
                    radiusX: 36
                    radiusY: 36
                    startAngle: -90
                    sweepAngle: 360 * ring.part
                }
            }

            Glyph {
                anchors.centerIn: parent
                text: "\u{F13AB}"
                size: 24
                color: Ink.dim
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: root.short(ShellTimer.remainingMs)
                color: ShellTimer.remainingMs > 0 ? Theme.fg : Ink.dim
                font.family: "Archivo"
                font.variableAxes: ({ wdth: 78, wght: 620 })
                font.features: ({ tnum: 1 })
                font.pixelSize: 46
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 26
                renderType: Text.CurveRendering
                lineHeight: 0.9
            }

            Txt {
                text: root.idle ? (ShellTimer.remainingMs > 0 ? "ready" : "no timer")
                    : root.running ? `ends at ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")}`
                    : `paused, of ${root.short(ShellTimer.durationMs)}`
                font.pixelSize: 14
                color: Ink.dim
            }
        }

        Row {
            spacing: 6

            Blip {
                implicitHeight: 40
                enabled: ShellTimer.remainingMs > 0
                glyph: root.running ? "\u{F03E4}" : "\u{F040A}"
                glyphSize: 20
                onClicked: root.startOrPause()
            }

            Blip {
                visible: !root.idle
                implicitHeight: 40
                implicitWidth: 40
                label: "+1"
                onClicked: ShellTimer.add(60000)
            }

            Blip {
                visible: !root.idle
                implicitHeight: 40
                glyph: "\u{F04DB}"
                glyphSize: 20
                onClicked: ShellTimer.stop()
            }
        }
    }

    Row {
        visible: root.idle
        spacing: 6

        Repeater {
            model: root.presets

            delegate: Blip {
                required property int modelData

                implicitWidth: (root.width - 24 - 94) / 4
                label: `${modelData} min`
                onClicked: root.begin(modelData * 60000)
            }
        }

        Field {
            id: custom

            width: 94
            implicitHeight: 34
            placeholder: "mm:ss"
            validator: RegularExpressionValidator {
                regularExpression: /[0-9:]*/
            }
            onAccepted: root.begin(Duration.parseDuration(text))
            onEscaped: root.releaseFocus()
        }
    }
}
