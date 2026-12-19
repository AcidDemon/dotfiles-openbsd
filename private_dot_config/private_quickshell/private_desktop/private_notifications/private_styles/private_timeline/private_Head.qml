import QtQuick
import qs.theme

// the narrow display face: summaries, dates, clocks and tile names
Text {
    property real stretch: 84
    property real weight: 620

    color: Theme.fg
    font.family: "Archivo"
    font.variableAxes: ({ "wdth": stretch, "wght": weight })
    font.features: ({ "tnum": 1 })
    // the narrow widths swallow the spaces
    font.wordSpacing: 2
    font.hintingPreference: Font.PreferFullHinting
    renderType: Text.NativeRendering
    textFormat: Text.PlainText
    elide: Text.ElideRight
    maximumLineCount: 1
    verticalAlignment: Text.AlignVCenter
}
