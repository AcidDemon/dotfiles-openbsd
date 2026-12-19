import QtQuick
import qs.theme

// a small level meter that dances while music plays
Item {
    id: root

    property bool playing: false
    property color color: Theme.accMedia

    implicitWidth: 28
    implicitHeight: 19

    Repeater {
        model: [9, 17, 12, 19, 8, 15]

        delegate: Rectangle {
            id: bar

            required property int modelData
            required property int index

            anchors.verticalCenter: parent.verticalCenter
            x: index * 5
            width: 3
            height: root.playing ? modelData : 4
            radius: 1.5
            color: root.playing ? root.color : Theme.fgDim

            SequentialAnimation on height {
                running: root.playing && root.visible
                loops: Animation.Infinite

                NumberAnimation { to: 4 + (bar.modelData * 7 % 13); duration: 260 + bar.index * 47; easing.type: Easing.InOutSine }
                NumberAnimation { to: bar.modelData; duration: 240 + bar.index * 31; easing.type: Easing.InOutSine }
            }
        }
    }
}
