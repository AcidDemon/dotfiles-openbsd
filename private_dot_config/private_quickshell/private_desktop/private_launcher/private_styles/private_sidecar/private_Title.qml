import QtQuick
import qs.theme

// the condensed display face for preview titles and the calc result
Text {
    property real stretch: 68
    property real weight: 760

    color: Theme.fg
    font.family: "Archivo"
    font.variableAxes: ({ "wdth": stretch, "wght": weight })
    lineHeight: 0.9
    // distance fields wobble at display sizes
    renderType: Text.CurveRendering
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
