import QtQuick
import QtQuick.Effects

// a picture in a cut seat
Item {
    id: picture

    property string source: ""
    property real deep: 10

    Image {
        id: image

        anchors.fill: parent
        source: picture.source
        // fixed, never 0: without a size the icon provider asks QSvgIconEngine for a pixmap far too big to draw
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        // a theme icon loaded off the GUI thread races the IconImage loading the same icon on it, and QIcon is not
        // thread safe: quickshell crashed in QSvgIconEngine when a toast's picture and its sender icon were the same
        asynchronous: !picture.source.startsWith("image://")
        visible: false
    }

    Outline {
        id: mask

        anchors.fill: parent
        deep: picture.deep
        light: 3
        fill: "white"
        stroke: "transparent"
        layer.enabled: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: image
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Outline {
        anchors.fill: parent
        deep: picture.deep
        light: 3
        fill: "transparent"
        stroke: Look.hairline
    }
}
