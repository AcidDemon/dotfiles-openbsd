import QtQuick
import QtQuick.Effects
import qs.theme

// One line of text that scrolls when it doesn't fit: a pause, then a slow loop
// with a second copy following, so the start comes back round without a jump.
Item {
    id: root

    property string text: ""
    // smaller and dimmer behind the text, left out when both together are wider than `room`
    property string detail: ""
    property real room: Infinity
    property string family: Theme.fontFamily
    property var axes: ({})
    property color color: Theme.fg
    property real pixelSize: Theme.fontSize
    property int weight: Font.Medium
    // native glyphs blur in a scaled item
    property int renderType: Text.NativeRendering
    property bool fade: false
    // soft instead of cut at the end
    property bool fadeOut: false
    property bool rolling: true
    // pixels per second
    property real speed: 30
    readonly property real gap: 48
    readonly property bool overflows: first.implicitWidth > width + 1

    implicitWidth: first.implicitWidth
    implicitHeight: first.implicitHeight
    clip: true
    layer.enabled: fadeOut && overflows
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: softEnd
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    // a new track starts from the beginning, with the pause first
    onTextChanged: {
        strip.x = 0;
        if (roll.running) roll.restart();
        if (fade) fadeIn.restart();
    }

    component Line: Row {
        spacing: 10

        Txt {
            id: main

            text: root.text.replace(/\s+/g, " ")
            textFormat: Text.PlainText
            color: root.color
            font.family: root.family
            font.variableAxes: root.axes
            font.pixelSize: root.pixelSize
            font.weight: root.weight
            renderType: root.renderType
        }

        Txt {
            visible: root.detail !== "" && main.implicitWidth + parent.spacing + implicitWidth <= root.room
            anchors.baseline: main.baseline
            text: root.detail.replace(/\s+/g, " ")
            textFormat: Text.PlainText
            color: Base16.subtext0
            font.family: root.family
            font.variableAxes: root.axes
            font.pixelSize: root.pixelSize - 3
            font.weight: root.weight
            renderType: root.renderType
        }
    }

    Row {
        id: strip

        anchors.verticalCenter: parent.verticalCenter
        spacing: root.gap

        Line {
            id: first
        }

        Line {
            visible: root.overflows
        }

        SequentialAnimation on x {
            id: roll

            running: root.overflows && root.visible && root.rolling
            loops: Animation.Infinite
            onStopped: strip.x = 0

            PauseAnimation { duration: 1800 }
            NumberAnimation {
                from: 0
                to: -(first.implicitWidth + root.gap)
                duration: 1000 * (first.implicitWidth + root.gap) / root.speed
            }
        }
    }

    Rectangle {
        id: softEnd

        visible: false
        anchors.fill: parent
        layer.enabled: root.layer.enabled
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.8; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    NumberAnimation on opacity {
        id: fadeIn

        running: false
        from: 0.2
        to: 1
        duration: Theme.animNormal
        easing.type: Easing.OutCubic
    }
}
