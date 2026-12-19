import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.theme
import "../notifications/styles/chamfer"

// Six plates hang on cables from a rail bolted to the top of the screen and sway around their rail, like signs in a draught.
// The chosen one settles, tips its foot toward you and lights; its cable pulls it up into the rail to run the action.
// Reboot and Shutdown wind up slowly first, so Esc or any arrow drops them back before anything happens.
PanelWindow {
    id: root

    required property ShellScreen modelData

    readonly property var actions: [
        { name: "lock", text: "Lock", key: Qt.Key_L, letter: "L", glyph: String.fromCodePoint(0xf033e), about: "lock screen" },
        { name: "logout", text: "Logout", key: Qt.Key_E, letter: "E", glyph: String.fromCodePoint(0xf0343), about: "end session" },
        { name: "suspend", text: "Suspend", key: Qt.Key_U, letter: "U", glyph: String.fromCodePoint(0xf04b2), about: "sleep to RAM" },
        { name: "hibernate", text: "Hibernate", key: Qt.Key_H, letter: "H", glyph: String.fromCodePoint(0xf0717), about: "sleep to disk" },
        { name: "reboot", text: "Reboot", key: Qt.Key_R, letter: "R", glyph: String.fromCodePoint(0xf0709), about: "asks first", guarded: true, doing: "Restarting" },
        { name: "shutdown", text: "Shutdown", key: Qt.Key_S, letter: "S", glyph: String.fromCodePoint(0xf0425), about: "asks first", guarded: true, doing: "Shutting down" }
    ]
    readonly property int hold: 2400

    // in px at 1440 px of screen height
    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real k: width - 2 * Theme.railMarginSide < 3000 ? 0.9 : 1
    readonly property real mid: Math.round(width / 2)
    readonly property real railY: Math.round(Math.round(Look.tall * u) + 26 * u)
    readonly property real tileW: Math.round(232 * u)
    readonly property real tileH: Math.round(292 * u)
    readonly property real gap: Math.round(38 * u)
    // the laptop's screen is taller for its width, so longer cables bring the row down into the middle
    readonly property real cable: Math.round(k < 1 ? Math.max(370 * u, height * 0.6 - railY - tileH) : 370 * u)
    readonly property real cableIn: Math.round(28 * u)
    readonly property real rowW: actions.length * tileW + (actions.length - 1) * gap
    readonly property real left: mid - rowW / 2
    readonly property real tipAngle: 9

    property int focusIndex: -1
    property int windIndex: -1
    property real wind: 0
    property int fired: -1
    property bool closing: false
    property bool opened: false
    property real show: opened ? 1 : 0

    function tileX(i) {
        return left + i * (tileW + gap);
    }

    function fire(i) {
        if (fired >= 0) return;
        windUp.stop();
        focusIndex = i;
        fired = i;
        finishTimer.interval = 560;
        finishTimer.start();
    }

    function cancel() {
        if (windIndex < 0) return;
        windUp.stop();
        windIndex = -1;
        windDown.start();
    }

    function activate(i) {
        if (fired >= 0 || closing) return;
        if (!actions[i].guarded || windIndex === i) return fire(i);
        cancel();
        windDown.stop();
        focusIndex = i;
        windIndex = i;
        windUp.from = wind;
        windUp.duration = hold * (1 - wind);
        windUp.start();
    }

    function close() {
        if (closing || fired >= 0) return;
        cancel();
        closing = true;
        finishTimer.interval = 560;
        finishTimer.start();
    }

    function finish() {
        // every screen has a window; only the first to finish closes the menu and runs the action
        if (!Power.open) return;
        const i = fired;
        Power.open = false;
        if (i >= 0) Power.run(actions[i].name);
    }

    function press(key, auto) {
        if (closing || fired >= 0) return true;
        const i = actions.findIndex(a => a.key === key);
        if (auto) return i >= 0 || key === Qt.Key_Return || key === Qt.Key_Enter;
        const n = actions.length;
        if (key === Qt.Key_Escape) {
            if (windIndex >= 0) cancel();
            else close();
        } else if (i >= 0) {
            if (windIndex >= 0 && windIndex !== i) {
                cancel();
                focusIndex = i;
            } else activate(i);
        } else if (key === Qt.Key_Right || key === Qt.Key_Tab) {
            cancel();
            focusIndex = (focusIndex + 1) % n;
        } else if (key === Qt.Key_Left || key === Qt.Key_Backtab) {
            cancel();
            focusIndex = focusIndex < 0 ? n - 1 : (focusIndex + n - 1) % n;
        } else if ((key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) && focusIndex >= 0) activate(focusIndex);
        else if (windIndex >= 0) cancel();
        else return false;
        return true;
    }

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "logout_dialog"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Component.onCompleted: opened = true

    Behavior on show {
        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: windUp

        target: root
        property: "wind"
        to: 1
        onFinished: if (root.windIndex >= 0) root.fire(root.windIndex)
    }

    // the cable lets go and the plate drops back onto its full length
    NumberAnimation {
        id: windDown

        target: root
        property: "wind"
        to: 0
        duration: 620
        easing.type: Easing.OutBack
        easing.overshoot: 2.2
    }

    Timer {
        id: finishTimer

        onTriggered: root.finish()
    }

    Item {
        id: scene

        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = root.press(event.key, event.isAutoRepeat)

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base05, 0.3) : Qt.alpha(Theme.crust, 0.55)
            opacity: root.closing || root.fired >= 0 ? 0 : root.show

            Behavior on opacity {
                NumberAnimation { duration: 300 }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rig {
            id: rig

            anchors.fill: parent
            u: root.u
            mid: root.mid
            railY: root.railY
            half: root.rowW / 2 - root.cableIn + root.gap
            grow: 0
            lit: root.focusIndex >= 0
            contentWidth: mountGlyph.implicitWidth

            Glyph {
                id: mountGlyph

                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: "\u{F0425}"
                size: Math.round(19 * root.u)
                renderType: Text.QtRendering
                color: Look.accent
            }
        }

        NumberAnimation {
            running: root.opened
            target: rig
            property: "grow"
            to: 1
            duration: 560
        }

        // once the plates are up in it, inside the 560 ms before the window goes
        SequentialAnimation {
            running: root.closing

            PauseAnimation { duration: 300 }
            NumberAnimation { target: rig; property: "grow"; to: 0; duration: 250 }
        }

        // the chosen plate is still on its way up into the rail when the action runs
        SequentialAnimation {
            running: root.fired >= 0

            PauseAnimation { duration: 300 }
            NumberAnimation { target: rig; property: "opacity"; to: 0; duration: 240 }
        }

        // the chosen plate's stretch of rail and a pin at every cable
        Item {
            anchors.fill: parent
            opacity: root.closing || root.fired >= 0 ? 0 : root.show

            Behavior on opacity {
                NumberAnimation { duration: 260 }
            }

            Wire {
                readonly property real to: Math.max(root.mid - rig.reach, Math.min(root.mid + rig.reach, root.tileX(Math.max(0, root.focusIndex)) + root.tileW / 2))

                anchors.fill: parent
                visible: root.focusIndex >= 0
                lit: true
                points: [[root.mid, root.railY], [to, root.railY]]
            }

            Repeater {
                model: root.actions.length * 2

                delegate: Rectangle {
                    required property int index
                    readonly property int tile: Math.floor(index / 2)

                    x: root.tileX(tile) + (index % 2 ? root.tileW - root.cableIn : root.cableIn) - 3
                    visible: Math.abs(x + 3 - root.mid) <= rig.reach
                    y: root.railY - 3
                    width: 7
                    height: 7
                    color: root.focusIndex === tile ? Look.accent : Look.line
                }
            }
        }

        // nothing shows above the rail, so the plates come out of it and go back into it
        Item {
            id: hang

            x: 0
            y: root.railY
            width: parent.width
            height: parent.height - root.railY
            clip: true

            SlabEye {
                id: camera

                u: root.u
                x: root.mid
                y: Math.round(root.height * 1.12) - root.railY
            }

            Repeater {
                model: slabs.count

                delegate: SlabCast {
                    required property int index

                    hang: slabs.itemAt(index)
                }
            }

            Repeater {
                id: slabs

                model: root.actions

                delegate: Slab {
                    id: hanger

                    required property var modelData
                    required property int index
                    readonly property bool chosen: root.focusIndex === index
                    readonly property bool winding: root.windIndex === index || (root.fired === index && root.wind > 0)
                    // the middle plates come first, the outer ones last
                    readonly property real order: Math.abs(index - (root.actions.length - 1) / 2) - 0.5
                    readonly property real span: root.cable + root.tileH + 30

                    property real drop: 0
                    property real fall: 0
                    property real kick: 1
                    property real sway: index % 2 ? 1 : -1
                    property real amp: chosen ? 0 : 2.6
                    property real tip: chosen ? root.tipAngle : 0
                    readonly property real lift: chosen ? root.wind * root.cable * 0.82 : 0

                    eye: camera
                    plateW: root.tileW
                    plateH: root.tileH
                    cableLen: root.cable
                    cableIn: root.cableIn
                    lit: chosen
                    angle: (amp + kick * 5) * sway + tip + fall * 14
                    px: root.tileX(index)
                    py: -(1 - drop) * span - lift + fall * 140 * root.u
                    // swung back in its slot, the perspective would bring its foot down past the rail
                    opacity: drop > 0 ? 1 - fall : 0
                    z: chosen ? 2 : 1

                    Behavior on amp {
                        NumberAnimation { duration: 1400; easing.type: Easing.OutCubic }
                    }

                    // overshoots once and settles, like a sign caught by the hand
                    Behavior on tip {
                        SpringAnimation { spring: 2.4; damping: 0.2; epsilon: 0.02 }
                    }

                    // a slightly different period each, so they drift in and out of step
                    SequentialAnimation on sway {
                        loops: Animation.Infinite

                        NumberAnimation {
                            to: hanger.index % 2 ? -1 : 1
                            duration: (2700 + [0, 380, 160, 520, 240, 90][hanger.index]) / 2
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            to: hanger.index % 2 ? 1 : -1
                            duration: (2700 + [0, 380, 160, 520, 240, 90][hanger.index]) / 2
                            easing.type: Easing.InOutSine
                        }
                    }

                    // once the rail is out
                    SequentialAnimation {
                        running: root.opened

                        PauseAnimation { duration: 400 + hanger.order * 70 }
                        ParallelAnimation {
                            NumberAnimation { target: hanger; property: "drop"; to: 1; duration: 720; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                            NumberAnimation { target: hanger; property: "kick"; to: 0; duration: 2600; easing.type: Easing.OutCubic }
                        }
                    }

                    SequentialAnimation {
                        running: root.closing

                        PauseAnimation { duration: (2 - hanger.order) * 30 }
                        NumberAnimation { target: hanger; property: "drop"; to: 0; duration: 320; easing.type: Easing.InBack; easing.overshoot: 1.1 }
                    }

                    // the chosen one dips as the cable takes up, then goes; the rest let go and drop away
                    SequentialAnimation {
                        running: root.fired === hanger.index

                        NumberAnimation { target: hanger; property: "drop"; to: 1.03; duration: 120; easing.type: Easing.OutQuad }
                        NumberAnimation { target: hanger; property: "drop"; to: 0; duration: 380; easing.type: Easing.InCubic }
                    }

                    NumberAnimation {
                        running: root.fired >= 0 && root.fired !== hanger.index
                        target: hanger
                        property: "fall"
                        to: 1
                        duration: 420
                        easing.type: Easing.InQuad
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 58 * root.u
                        text: hanger.modelData.glyph
                        color: hanger.chosen ? Look.accent : Look.soft
                        font.family: Theme.iconFamily
                        font.pixelSize: Math.round(66 * root.u)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animNormal }
                        }
                    }

                    Word {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 158 * root.u
                        text: hanger.modelData.text
                        font.pixelSize: Math.round(30 * root.u)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 200 * root.u
                        visible: !hanger.winding
                        text: hanger.modelData.about
                        color: Look.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(14 * root.u)
                        font.letterSpacing: 1
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 200 * root.u
                        visible: hanger.winding
                        text: `${hanger.modelData.doing ?? ""} in ${Math.max(1, Math.ceil((1 - root.wind) * root.hold / 1000))}`
                        color: Look.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(14 * root.u)
                        font.letterSpacing: 1
                    }

                    Meter {
                        x: 24 * root.u
                        y: root.tileH - 58 * root.u
                        width: root.tileW - 48 * root.u
                        visible: hanger.winding
                        enabled: false
                        value: root.wind
                    }

                    Key {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.tileH - 60 * root.u
                        visible: !hanger.winding
                        size: Math.round(34 * root.u)
                        label: hanger.modelData.letter
                        on: hanger.chosen
                        onClicked: root.activate(hanger.index)
                    }

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: if (root.windIndex < 0 && root.fired < 0) root.focusIndex = hanger.index
                        onClicked: root.activate(hanger.index)
                    }
                }
            }
        }

        // keys, on a small plate under the row
        Item {
            readonly property real at: root.railY + root.cable + root.tileH + 120 * root.u

            x: root.mid - width / 2
            y: at + (1 - root.show) * 20
            width: hints.implicitWidth + 40
            height: 46
            opacity: root.closing || root.fired >= 0 ? 0 : root.show

            Behavior on opacity {
                NumberAnimation { duration: 200 }
            }

            Outline {
                anchors.fill: parent
            }

            Row {
                id: hints

                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [["←→", "choose"], ["↵", root.windIndex >= 0 ? "now" : "run"], ["Esc", root.windIndex >= 0 ? "stop" : "close"]]

                    delegate: Row {
                        required property var modelData

                        spacing: 7

                        Key {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 28
                            label: parent.modelData[0]
                        }

                        Word {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData[1]
                            color: Look.soft
                            font.pixelSize: 15
                            rightPadding: 8
                        }
                    }
                }
            }
        }
    }
}
