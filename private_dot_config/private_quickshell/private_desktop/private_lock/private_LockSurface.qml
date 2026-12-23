import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.bar
import qs.theme

// Positions follow the old hyprlock config; its font sizes were points, so ×4/3 for pixels.
Item {
    id: root

    required property var ctx
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property var player: Sys.player
    readonly property string subtext0: Base16.subtext0
    readonly property color accent: Base16.muted ? Base16.base0D : Base16.base0E
    readonly property color good: Base16.muted ? Theme.muteTone : Base16.base0B
    property bool shown: false
    // clock and date size against the old hyprlock layout; offsets grow with it
    // laid out on ted's 1440 px high screen; smaller screens shrink everything alike, as the other lock styles do
    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real clockScale: 1.3 * u

    opacity: shown && !root.ctx.unlocking ? 1 : 0

    Component.onCompleted: {
        shown = true;
        input.forceActiveFocus();
    }

    Behavior on opacity {
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Image {
        id: wallpaper

        anchors.fill: parent
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blurMax: 64
        blurMultiplier: 0.6
        blur: 1
        brightness: -0.06
        contrast: -0.18
        saturation: 0.05
    }

    // the photo is dark; light themes wash it out so their dark text stays readable
    Rectangle {
        anchors.fill: parent
        visible: Theme.light
        color: Qt.alpha(Base16.base00, 0.62)
    }

    Text {
        x: root.cx - 23 * root.clockScale - width / 2
        y: root.cy - 186 * root.clockScale - height / 2
        text: Qt.formatTime(clock.date, "HH")
        color: Base16.base05
        font.family: "Archivo Black"
        font.pixelSize: 187 * root.clockScale
        renderType: Text.NativeRendering
    }

    Text {
        x: root.cx + 23 * root.clockScale - width / 2
        y: root.cy - 53 * root.clockScale - height / 2
        text: Qt.formatTime(clock.date, "mm")
        color: root.accent
        font.family: "Archivo Black"
        font.pixelSize: 187 * root.clockScale
        renderType: Text.NativeRendering
    }

    Text {
        x: root.cx + 35 * root.clockScale - width / 2
        y: root.cy + 35 * root.clockScale - height / 2
        text: Qt.locale("en_GB").toString(clock.date, "dd MMMM, ddd.")
        color: root.subtext0
        font.family: "GeistMono Nerd Font"
        font.pixelSize: 24 * root.clockScale
        renderType: Text.NativeRendering
    }

    Rectangle {
        id: avatarRing

        x: root.cx - width / 2
        y: root.height - 250 * root.u - height
        width: 186 * root.u
        height: 186 * root.u
        radius: width / 2
        color: root.accent

        Image {
            anchors.centerIn: parent
            width: 180 * root.u
            height: 180 * root.u
            source: "avatar.png"
            sourceSize: Qt.size(360, 360)
            fillMode: Image.PreserveAspectCrop
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: avatarMask
            }
        }

        Rectangle {
            id: avatarMask

            width: 180 * root.u
            height: 180 * root.u
            radius: 90 * root.u
            visible: false
            layer.enabled: true
        }
    }

    Text {
        x: root.cx - width / 2
        y: root.height - 190 * root.u - height
        text: `Hello, ${Quickshell.env("USER")}`
        color: Base16.base05
        font.family: "Archivo"
        font.weight: Font.DemiBold
        font.pixelSize: 29 * root.u
        renderType: Text.NativeRendering
    }

    Rectangle {
        id: field

        property real shake: 0

        x: root.cx - width / 2 + shake
        y: root.height - 110 * root.u - height
        width: 340 * root.u
        height: 60 * root.u
        radius: height / 2
        color: Base16.base02
        border.width: 3 * root.u
        border.color: root.ctx.failed ? Base16.base08 : root.ctx.capsLock ? Base16.base0A : root.accent

        Behavior on border.color {
            ColorAnimation { duration: Theme.animNormal }
        }

        SequentialAnimation {
            id: shakeAnimation

            NumberAnimation { target: field; property: "shake"; to: -14; duration: 50 }
            NumberAnimation { target: field; property: "shake"; to: 12; duration: 70 }
            NumberAnimation { target: field; property: "shake"; to: -8; duration: 70 }
            NumberAnimation { target: field; property: "shake"; to: 4; duration: 60 }
            NumberAnimation { target: field; property: "shake"; to: 0; duration: 60 }
        }

        Connections {
            target: root.ctx

            function onAttemptsChanged() {
                shakeAnimation.restart();
            }
        }

        TextInput {
            id: input

            anchors.fill: parent
            opacity: 0
            echoMode: TextInput.Password
            text: root.ctx.password
            onTextEdited: {
                root.ctx.password = text;
                root.ctx.failed = false;
            }
            onAccepted: root.ctx.submit()
            Keys.onPressed: event => {
                root.ctx.checkCapsLock(event);
                if (event.key === Qt.Key_Escape) {
                    root.ctx.password = "";
                    event.accepted = true;
                }
            }
        }

        // dots start centred, then grow leftwards once they would reach the submit
        // button; when even that is full, older dots slide out on the left
        Item {
            id: dotArea

            readonly property real fieldCenter: parent.width / 2 - x

            x: 24 * root.u
            width: 238 * root.u
            height: parent.height
            clip: true

        Row {
            id: dots

            x: Math.min(dotArea.fieldCenter - width / 2, dotArea.width - width)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * root.u

            Behavior on x {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: root.ctx.password.length

                delegate: Rectangle {
                    width: 12 * root.u
                    height: 12 * root.u
                    radius: 6 * root.u
                    color: Base16.base05

                    NumberAnimation on scale {
                        from: 0
                        to: 1
                        duration: Theme.animFast
                        easing.type: Easing.OutBack
                    }
                }
            }
        }
        }

        Text {
            anchors.centerIn: parent
            visible: root.ctx.password === ""
            text: root.ctx.status || "Enter password..."
            color: root.ctx.failed ? Base16.base08 : Base16.base05
            font.family: "Noto Sans"
            font.italic: root.ctx.failed
            font.pixelSize: 18 * root.u
        }

        MouseArea {
            anchors.fill: parent
            onClicked: input.forceActiveFocus()
        }
    }

    Rectangle {
        x: root.cx + 140 * root.u - width / 2
        y: root.height - 120 * root.u - height
        width: 40 * root.u
        height: 40 * root.u
        radius: 20 * root.u
        color: submitMouse.containsMouse ? root.accent : Base16.base03
        border.width: 1
        border.color: root.accent

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        Text {
            anchors.centerIn: parent
            text: "→"
            color: Base16.base05
            font.family: "Archivo"
            font.weight: Font.DemiBold
            font.pixelSize: 27 * root.u
        }

        MouseArea {
            id: submitMouse

            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.ctx.submit()
        }
    }

    RowLayout {
        x: root.cx - width / 2
        y: root.height - 55 * root.u - height
        visible: root.player !== null
        spacing: 14 * root.u

        Row {
            spacing: 6 * root.u

            Repeater {
                model: [
                    { glyph: "󰒮", run: () => root.player.previous() },
                    { glyph: root.player?.isPlaying ? "󰏤" : "󰐊", run: () => root.player.togglePlaying() },
                    { glyph: "󰒭", run: () => root.player.next() }
                ]

                delegate: Rectangle {
                    required property var modelData

                    width: 30 * root.u
                    height: 30 * root.u
                    radius: 15 * root.u
                    color: buttonMouse.containsMouse ? Qt.alpha(root.accent, 0.35) : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Glyph {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        size: 18 * root.u
                        color: root.good
                    }

                    MouseArea {
                        id: buttonMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: modelData.run()
                    }
                }
            }
        }

        Glyph {
            text: "\u{F1BC}"
            size: 20 * root.u
            color: root.good
        }

        Text {
            text: `${root.player?.trackTitle ?? ""} - ${root.player?.trackArtist ?? ""}`
            textFormat: Text.PlainText
            color: root.subtext0
            font.family: "GeistMono Nerd Font"
            font.pixelSize: 20 * root.u
            renderType: Text.NativeRendering
        }
    }
}
