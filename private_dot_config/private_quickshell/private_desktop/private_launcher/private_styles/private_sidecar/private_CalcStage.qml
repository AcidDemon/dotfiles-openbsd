import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.theme
import "../../Match.js" as Match

// a calculation: the expression, the result set huge, and other bases for whole numbers
Item {
    id: root

    required property var sc
    required property var item
    readonly property var g: sc.g
    readonly property real value: Number(item.title.replace(/[\s,]/g, ""))
    readonly property bool whole: Number.isSafeInteger(value)
    readonly property var forms: {
        if (!Number.isFinite(value)) return [];
        const sign = value < 0 ? "-" : "";
        const abs = Math.abs(value);
        const sci = [["Scientific", scientific(value)]];
        if (!whole) return sci;
        return [["Hex", `${sign}0x${abs.toString(16).toUpperCase()}`], ["Binary", sign + groups(abs.toString(2))], ["Octal", `${sign}0o${abs.toString(8)}`]].concat(sci);
    }

    function groups(digits) {
        return digits.replace(/\B(?=(\d{4})+(?!\d))/g, " ");
    }

    function scientific(number) {
        const [mantissa, exponent] = number.toExponential().split("e");
        const sup = { "-": "⁻", "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹" };
        return `${Number(Number(mantissa).toFixed(6))} × 10${exponent.replace("+", "").split("").map(c => sup[c]).join("")}`;
    }

    // operators in the accent; the expression is escaped first
    function pretty(expression) {
        const spaced = expression.replace(/\s*([*\/+×÷])\s*/g, " $1 ").replace(/\*/g, "×").replace(/\//g, "÷");
        return Match.highlight(spaced, "", "").replace(/([×÷+\-^%])/g, `<font color="${root.sc.accent}">$1</font>`);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Txt {
            Layout.fillWidth: true
            text: root.pretty(root.sc.host.query.trim())
            textFormat: Text.StyledText
            elide: Text.ElideRight
            font.pixelSize: root.g.compact ? 30 : 38
            font.weight: Font.Normal
        }

        Item {
            Layout.fillHeight: true
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: result.height

            // HorizontalFit misjudges the variable axes, so a hidden copy measures at 100 px
            Title {
                id: probe

                visible: false
                text: root.item.title
                stretch: 62
                weight: 800
                elide: Text.ElideNone
                font.pixelSize: 100
            }

            Title {
                id: result

                width: parent.width - kind.implicitWidth - 40
                x: root.g.compact ? -8 : -14
                text: root.item.title
                stretch: 62
                weight: 800
                lineHeight: 0.78
                font.pixelSize: Math.max(48, Math.min(root.g.compact ? 320 : 560, Math.floor(100 * width / Math.max(1, probe.implicitWidth))))
            }

            Txt {
                id: kind

                x: result.x + result.contentWidth + 36
                anchors.baseline: result.baseline
                text: root.whole ? "integer" : Number.isFinite(root.value) ? "decimal" : ""
                textFormat: Text.PlainText
                font.pixelSize: root.g.compact ? 18 : 22
                font.weight: Font.Normal
                color: root.sc.dim
            }
        }

        Item {
            Layout.fillHeight: true
        }

        Flow {
            Layout.fillWidth: true
            spacing: 24

            Repeater {
                model: root.forms

                delegate: Rectangle {
                    id: form

                    required property var modelData

                    width: Math.max(root.g.compact ? 160 : 200, formValue.implicitWidth + 40)
                    height: formColumn.implicitHeight + 32
                    radius: 12
                    color: root.sc.card

                    Column {
                        id: formColumn

                        x: 20
                        y: 16
                        spacing: 8

                        Txt {
                            text: form.modelData[0]
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: Font.Normal
                            color: root.sc.dim
                        }

                        Txt {
                            id: formValue

                            text: form.modelData[1]
                            textFormat: Text.PlainText
                            font.pixelSize: root.g.compact ? 18 : 22
                        }
                    }
                }
            }
        }
    }
}
