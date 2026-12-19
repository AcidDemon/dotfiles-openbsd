import QtQuick
import QtQuick.Effects

Outline {
    anchors.topMargin: 4
    anchors.bottomMargin: -4
    fill: Look.shade
    stroke: "transparent"
    layer.enabled: true
    layer.effect: MultiEffect {
        blurEnabled: true
        blurMax: 12
        blur: 0.8
    }
}
