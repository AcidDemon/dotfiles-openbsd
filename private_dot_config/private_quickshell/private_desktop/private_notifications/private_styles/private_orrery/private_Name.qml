import QtQuick
import qs.theme

Text {
    // the wide cut of the launcher's mode and shelf labels
    property bool wide: false

    color: Base16.base05
    font.family: "Archivo"
    font.pixelSize: 18
    font.weight: 600
    font.variableAxes: ({ wdth: wide ? 112 : 100 })
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
