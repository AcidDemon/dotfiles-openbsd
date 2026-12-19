import QtQuick
import qs.bar

// the six switches as 3 x 2 keys
Plate {
    id: root

    required property var controls
    property bool compact: false
    readonly property real keyWidth: (width - 24 - 16) / 3
    readonly property real keyHeight: (height - 24 - 8) / 2
    readonly property real discSize: compact ? 34 : 38

    kind: "well"
    radius: 16

    Repeater {
        model: root.controls.ids

        delegate: Key {
            id: key

            required property string modelData
            required property int index

            x: 12 + index % 3 * (root.keyWidth + 8)
            y: 12 + Math.floor(index / 3) * (root.keyHeight + 8)
            width: root.keyWidth
            height: root.keyHeight
            radius: 10
            enabled: root.controls.available(modelData)
            lit: root.controls.on(modelData)
            onClicked: root.controls.toggle(modelData)
            onRightClicked: root.controls.configure(modelData)

            Rectangle {
                id: disc

                x: root.compact ? 10 : 13
                anchors.verticalCenter: parent.verticalCenter
                width: root.discSize
                height: root.discSize
                radius: root.discSize / 2
                color: key.lit ? Kit.mix(Kit.litInk, 0.17, Kit.accent) : Kit.well

                Glyph {
                    anchors.centerIn: parent
                    text: root.controls.glyph(key.modelData)
                    size: root.compact ? 18 : 20
                    color: key.ink
                }
            }

            Column {
                anchors {
                    left: disc.right
                    leftMargin: root.compact ? 10 : 12
                    right: parent.right
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }

                Mono {
                    width: parent.width
                    height: 19
                    text: root.controls.title(key.modelData)
                    font.pixelSize: root.compact ? 13 : 14
                    font.weight: Font.Bold
                    color: key.ink
                }

                Mono {
                    width: parent.width
                    height: 17
                    text: root.controls.status(key.modelData)
                    font.pixelSize: root.compact ? 12 : 13
                    color: key.lit ? Kit.mix(Kit.litInk, 0.85, Kit.accent) : Kit.text2
                }
            }
        }
    }
}
