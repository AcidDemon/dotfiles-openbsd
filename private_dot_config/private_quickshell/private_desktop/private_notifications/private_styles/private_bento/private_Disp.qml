import QtQuick

// the condensed display face for numbers and names; the line box is tighter than the font's own
Text {
    property int size: 29
    property real stretch: 62
    property real weight: 720

    height: Math.round(size * 0.8)
    color: Kit.text
    font.family: "Archivo"
    font.pixelSize: size
    font.variableAxes: ({ "wdth": stretch, "wght": weight })
    font.features: ({ "tnum": 1, "lnum": 1 })
    font.letterSpacing: -0.01 * size
    font.wordSpacing: 0.12 * size
    font.hintingPreference: Font.PreferNoHinting
    // curves for the large sizes, where distance fields wobble; they are rough on small figures
    renderType: size < 30 ? Text.NativeRendering : Text.CurveRendering
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
