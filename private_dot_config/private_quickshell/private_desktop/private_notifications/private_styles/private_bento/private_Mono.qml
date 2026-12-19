import QtQuick
import qs.bar

Txt {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    // senders may put line breaks anywhere
    maximumLineCount: 1
    font.pixelSize: 13
    font.weight: Font.Normal
    color: Kit.text2
}
