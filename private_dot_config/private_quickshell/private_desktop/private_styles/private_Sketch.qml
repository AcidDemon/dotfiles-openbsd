import QtQuick
import "Minis.js" as Minis

// The drawing of one style, made the first time it is needed and held while the machine is open. New colours redraw
// it at once only while it is needed; the others are dropped and drawn again when they are.
Image {
    id: root

    required property var host
    required property int part
    required property string style
    property bool needed: true
    property var drawnIn: null
    readonly property var scheme: host.loaded ? host.drawColors : null

    onSchemeChanged: drawnIn = needed ? scheme : null
    onNeededChanged: if (needed && scheme) drawnIn = scheme
    Component.onCompleted: drawnIn = needed ? scheme : null

    source: drawnIn ? Minis.svg(part, style, drawnIn, width / height) : ""
    sourceSize: host.physical(width, height)
    asynchronous: true
    retainWhileLoading: true
}
