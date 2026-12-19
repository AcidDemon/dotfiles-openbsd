import QtQuick
import qs.theme

Text {
    color: Look.dim
    font.family: Theme.fontFamily
    font.pixelSize: 14
    font.hintingPreference: Font.PreferFullHinting
    renderType: Text.NativeRendering
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
