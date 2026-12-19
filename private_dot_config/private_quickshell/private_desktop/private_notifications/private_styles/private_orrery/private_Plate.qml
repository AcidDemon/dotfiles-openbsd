import QtQuick
import QtQuick.Effects
import qs.theme

// the backing of everything that rides the orbit, round end toward the orbit
Rectangle {
    id: root

    property real nose: height / 2
    property real tail: 12
    property bool hot: false

    topLeftRadius: tail
    bottomLeftRadius: tail
    topRightRadius: nose
    bottomRightRadius: nose
    color: Qt.alpha(hot ? Qt.tint(Base16.base01, Qt.alpha(Look.accent, 0.14)) : Base16.base01, 0.95)
    border.color: hot ? Look.accent : Look.hairline

    RectangularShadow {
        z: -1
        anchors.fill: parent
        offset.y: 8
        radius: Math.min(root.nose, root.height / 2)
        blur: 24
        color: Qt.alpha(Base16.crust, 0.3)
    }
}
