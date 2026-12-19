import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../notifications/styles/chamfer"

// Two plated doors meet on the family's `\` seam: straight down from the top, a 45° step through the middle,
// straight down again. The clock rides the right door above the step, the field the left door below it, each with
// its end cut along the seam. Bolts cross the straight parts. A wrong password jolts the doors on their bolts;
// unlocking pulls the bolts and the doors run apart.
Item {
    id: root

    required property var ctx

    readonly property string layout: ctx.layoutCode
    readonly property var player: Sys.player
    readonly property var keys: [
        { name: "suspend", text: "Suspend", glyph: "\u{F04B2}" },
        { name: "reboot", text: "Reboot", glyph: "\u{F0709}", guarded: true, doing: "Restarting" },
        { name: "shutdown", text: "Shut down", glyph: "\u{F0425}", guarded: true, doing: "Shutting down" }
    ]
    readonly property int hold: 2400

    // everything is laid out at 1440 px of screen height and scaled
    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real sw: width / u
    readonly property real sh: height / u
    readonly property real cx: Math.round(sw / 2)
    readonly property real cy: Math.round(sh / 2)
    // the seam: half its step, half its gap, and how far plates keep clear of it
    readonly property real j: 320
    readonly property real hg: 3
    readonly property real g: 56
    readonly property var bolts: [120, 220, 320]

    readonly property color accent: Look.accent
    readonly property color danger: Theme.stCritical
    readonly property color warn: Theme.stWarning
    readonly property color good: Base16.base0B
    // the seam's light: accent, red after a wrong password, green while it opens
    readonly property color seamTone: mix(mix(accent, danger, red), good, ctx.unlocking ? 1 : 0)

    readonly property date now: clock.date
    property date lockedAt: new Date()

    // 1 apart, 0 shut
    property real slide: 1
    // pushes both doors apart by px, for the slam and the jolt
    property real jolt: 0
    property real boltT: 0
    property real power: 0
    property real red: 0
    property real kick: 0
    property real wave: 0
    property bool checking: false
    property int ghost: 0
    property int sent: 0
    property real fall: 0
    property int powerHover: -1
    property int mediaHover: -1
    property int armed: -1
    property real wind: 0
    property bool gone: false

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    function outBack(t, s) {
        const c = s ?? 1.7;
        return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2);
    }

    // where the seam runs at height y
    function seamX(y) {
        return y < cy - j ? cx - j : y > cy + j ? cx + j : cx + y - cy;
    }

    function submit() {
        if (checking || ctx.password === "" || ctx.unlocking) return;
        disarm();
        sent = ctx.password.length;
        checking = true;
        ctx.submit();
    }

    function press(i) {
        const key = keys[i];
        if (!key.guarded) return Power.run(key.name);
        if (armed === i) return fire();
        armed = i;
        windUp.restart();
    }

    function fire() {
        const name = keys[armed].name;
        disarm();
        Power.run(name);
    }

    function disarm() {
        armed = -1;
        windUp.stop();
        wind = 0;
    }

    function time(seconds) {
        const s = Math.max(0, Math.round(seconds));
        return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
    }

    visible: !gone
    onPowerHoverChanged: if (armed >= 0 && powerHover !== armed) disarm()

    Component.onCompleted: {
        input.forceActiveFocus();
        appear.start();
    }

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.player?.isPlaying ?? false
        onTriggered: root.player.positionChanged()
    }

    Connections {
        target: root.ctx

        function onFailedChanged() {
            if (!root.ctx.failed) return;
            root.checking = false;
            root.ghost = Math.min(root.sent, 22);
            failAnim.restart();
        }

        function onUnlockingChanged() {
            if (!root.ctx.unlocking) return;
            root.checking = false;
            root.disarm();
            appear.stop();
            failAnim.stop();
            leave.start();
        }

        function onPasswordChanged() {
            if (root.ctx.password.length === 0) return;
            kickAnim.restart();
            // typing again calms the red at once
            if (root.red > 0) {
                failAnim.stop();
                root.ghost = 0;
                root.jolt = 0;
                calm.restart();
            }
        }
    }

    // the doors come in heavy, hit, give a little and the bolts shoot home
    SequentialAnimation {
        id: appear

        ParallelAnimation {
            NumberAnimation { target: root; property: "slide"; from: 1; to: 0; duration: 540; easing.type: Easing.InCubic }
            NumberAnimation { target: backdrop; property: "opacity"; from: 0; to: 1; duration: 260 }
        }
        ParallelAnimation {
            SequentialAnimation {
                NumberAnimation { target: root; property: "jolt"; to: 12; duration: 70; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "jolt"; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
            }
            SequentialAnimation {
                PauseAnimation { duration: 140 }
                NumberAnimation { target: root; property: "boltT"; to: 1; duration: 520 }
            }
            SequentialAnimation {
                PauseAnimation { duration: 380 }
                NumberAnimation { target: root; property: "power"; to: 1; duration: 520; easing.type: Easing.OutCubic }
            }
        }
    }

    // inside lock.qml's 280 ms: the bolts pull, the doors run apart, the light behind goes
    SequentialAnimation {
        id: leave

        ParallelAnimation {
            NumberAnimation { target: root; property: "boltT"; to: 0; duration: 90; easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "jolt"; to: 0; duration: 60 }
            SequentialAnimation {
                PauseAnimation { duration: 60 }
                NumberAnimation { target: root; property: "slide"; to: 1; duration: 200; easing.type: Easing.InQuad }
            }
            SequentialAnimation {
                PauseAnimation { duration: 80 }
                NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: 180 }
            }
        }
        ScriptAction { script: root.gone = true }
    }

    // the doors are shoved apart against their bolts and slam back; the dots drop out of the field
    SequentialAnimation {
        id: failAnim

        ParallelAnimation {
            NumberAnimation { target: root; property: "red"; to: 1; duration: 120 }
            NumberAnimation { target: root; property: "fall"; from: 0; to: 1; duration: 560; easing.type: Easing.InQuad }
            SequentialAnimation {
                NumberAnimation { target: root; property: "jolt"; to: 34; duration: 70; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "jolt"; to: 0; duration: 560; easing.type: Easing.OutElastic; easing.amplitude: 1; easing.period: 0.28 }
            }
            SequentialAnimation {
                NumberAnimation { target: root; property: "boltT"; to: 0.62; duration: 70; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "boltT"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
        }
        ScriptAction { script: root.ghost = 0 }
        PauseAnimation { duration: 1100 }
        NumberAnimation { target: root; property: "red"; to: 0; duration: 600 }
    }

    NumberAnimation {
        id: calm

        target: root
        property: "red"
        to: 0
        duration: 200
    }

    SequentialAnimation {
        id: kickAnim

        NumberAnimation { target: root; property: "kick"; to: 1; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "kick"; to: 0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3 }
    }

    NumberAnimation on wave {
        running: root.checking
        from: 0
        to: 1
        duration: 760
        loops: Animation.Infinite
    }

    NumberAnimation {
        id: windUp

        target: root
        property: "wind"
        from: 0
        to: 1
        duration: root.hold
        onFinished: if (root.armed >= 0) root.fire()
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (root.armed >= 0) root.disarm();
        }

        TextInput {
            id: input

            width: 1
            height: 1
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            text: root.ctx.password
            onTextEdited: {
                root.ctx.password = text;
                root.ctx.failed = false;
            }
            onAccepted: root.submit()
            Keys.onPressed: event => {
                root.ctx.checkCapsLock(event);
                if (root.armed >= 0) root.disarm();
                if (event.key === Qt.Key_Escape) {
                    root.ctx.password = "";
                    event.accepted = true;
                }
            }
        }
    }

    Item {
        id: backdrop

        anchors.fill: parent
        opacity: 0

        Image {
            id: wallpaper

            anchors.fill: parent
            anchors.margins: -240
            source: "background.jpg"
            fillMode: Image.PreserveAspectCrop
            visible: false
        }

        MultiEffect {
            anchors.fill: wallpaper
            source: wallpaper
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 64
            blur: 1
            brightness: Theme.light ? 0 : -0.15
        }
    }

    // a parallelogram leaning like the seam: `face` wide along the top, its ends at 45° over its whole height
    component Slab: Item {
        id: slab

        property real face: 400
        property color fill: Look.plateFill
        property color stroke: Look.hairline
        property color edge: root.accent
        property real lit: 0.75
        property bool topLit: false
        readonly property string path: `M0.5 0.5 H${face} L${face + height - 0.5} ${height - 0.5} H${height} Z`

        width: face + height

        Shape {
            anchors.fill: parent
            anchors.topMargin: 5
            anchors.bottomMargin: -5
            preferredRendererType: Shape.CurveRenderer
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 16
                blur: 0.8
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: Look.shade

                PathSvg { path: slab.path }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: slab.fill
                strokeColor: slab.stroke
                strokeWidth: 1
                joinStyle: ShapePath.MiterJoin

                PathSvg { path: slab.path }
            }

            // both ends lit a little way in, as the bar's cuts are
            ShapePath {
                strokeColor: Qt.alpha(slab.edge, slab.lit)
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg {
                    path: {
                        const h = slab.height, w = slab.face, o = 6, t = 3;
                        return `M${o + t} ${t} L${h + o - t} ${h - t} M${w - o + t} ${t} L${w + h - o - t} ${h - t}`;
                    }
                }
            }
        }

        Rectangle {
            visible: slab.topLit
            x: 22
            y: 0
            width: slab.face - 44
            height: 2.5
            color: slab.edge
            opacity: slab.lit
        }
    }

    // a digit that rolls up over the old one when it changes
    component Roll: Item {
        id: roll

        property string text: ""
        property string shown: ""
        property string old: ""
        property real p: 1
        property alias font: cur.font
        property color color: Look.strong

        implicitWidth: probe.implicitWidth
        implicitHeight: probe.implicitHeight
        clip: true

        onTextChanged: {
            old = shown;
            shown = text;
            if (old !== "") rollAnim.restart();
        }
        Component.onCompleted: shown = text

        NumberAnimation {
            id: rollAnim

            target: roll
            property: "p"
            from: 0
            to: 1
            duration: 560
            easing.type: Easing.OutBack
            easing.overshoot: 1.4
        }

        Text {
            id: probe

            visible: false
            text: "0"
            font: cur.font
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -roll.p * roll.height * 0.8
            opacity: 1 - roll.p
            text: roll.old
            font: cur.font
            color: roll.color
        }

        Text {
            id: cur

            anchors.horizontalCenter: parent.horizontalCenter
            y: (1 - roll.p) * roll.height * 0.8
            opacity: Math.min(1, roll.p * 1.5)
            text: roll.shown
            color: roll.color
        }
    }

    // a seat with a glyph, for the media controls
    component Seat: Item {
        id: seat

        property string glyph: ""
        property bool on: false
        property bool hot: false
        property color ink: Look.soft

        signal clicked

        width: 40
        height: 36
        scale: hot ? 1.1 : 1

        Behavior on scale {
            SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.005 }
        }

        Outline {
            anchors.fill: parent
            deep: 8
            light: 3
            fill: seat.on ? seat.ink : seat.hot ? Qt.alpha(seat.ink, 0.16) : Look.seatFill
            stroke: seat.on || seat.hot ? seat.ink : Look.slotStroke
        }

        Brackets {
            anchors.fill: parent
            anchors.margins: -5
            deep: 12
            arm: 6
            color: seat.ink
            shown: seat.hot
        }

        Glyph {
            anchors.centerIn: parent
            text: seat.glyph
            size: 19
            renderType: Text.QtRendering
            color: seat.on ? Theme.onAccent : seat.ink
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: seat.clicked()
        }
    }

    // a status plate on the right door
    component Stat: Item {
        id: stat

        property string glyph: ""
        property color hue: root.accent
        property string label: ""
        property string value: ""
        property real meter: -1

        width: 380
        height: 64

        Shadow {
            anchors.fill: parent
        }

        Outline {
            id: statPlate

            anchors.fill: parent
        }

        Edges {
            anchors.fill: parent
            shape: statPlate
            color: Look.line
        }

        Glyph {
            x: 22
            anchors.verticalCenter: parent.verticalCenter
            text: stat.glyph
            size: 24
            renderType: Text.QtRendering
            color: stat.hue
        }

        Column {
            x: 64
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                text: stat.label
                color: Look.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: 600
                font.letterSpacing: 1.5
            }

            Word {
                width: stat.meter >= 0 ? 150 : 290
                text: stat.value
                font.pixelSize: 21
            }
        }

        Meter {
            visible: stat.meter >= 0
            x: 226
            anchors.verticalCenter: parent.verticalCenter
            width: 130
            enabled: false
            value: stat.meter
            tint: stat.hue
        }
    }

    // the light behind the seam, seen through the gap and as the doors part
    Shape {
        x: 0
        y: 0
        width: root.sw
        height: root.sh
        scale: root.u
        transformOrigin: Item.TopLeft
        opacity: backdrop.opacity
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.alpha(root.seamTone, 0.35 + 0.5 * root.power)
            strokeWidth: 10
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin

            PathSvg { path: `M${root.cx - root.j} -10 V${root.cy - root.j} L${root.cx + root.j} ${root.cy + root.j} V${root.sh + 10}` }
        }
    }

    // one door in the left door's coordinates; the right door is the same turned half round the middle
    component Shell: Item {
        id: shell

        width: root.sw
        height: root.sh

        readonly property real d: 44
        readonly property real sx: root.cx - root.j - root.hg
        // the recess on the outer part of the door: full height on a wide screen, the top corner on a narrow one
        readonly property real outerEdge: root.cx - 1180
        readonly property bool tall: outerEdge - d - 64 > 300
        readonly property rect recess: tall ? Qt.rect(d + 64, d + 64, outerEdge - d - 64, root.sh - 2 * d - 128)
            : Qt.rect(d + 64, d + 64, Math.min(520, sx - 266 - d - 64), 280)
        // the window cut through it
        readonly property rect pane: Qt.rect(recess.x + 28, recess.y + 60, recess.width - 56, recess.height - 120)
        readonly property string panePath: cut(pane, 56, 20)

        // a plate outline with the bar's corner cuts, deep on the falling diagonal
        function cut(r, deep, light) {
            const x = r.x, y = r.y, w = r.width, h = r.height;
            return `M${x + light} ${y} H${x + w - deep} L${x + w} ${y + deep} V${y + h - light} L${x + w - light} ${y + h} H${x + deep} L${x} ${y + h - deep} V${y + light} Z`;
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillRule: ShapePath.OddEvenFill
                fillGradient: LinearGradient {
                    x1: 0
                    y1: 0
                    x2: root.cx + root.j
                    y2: 0
                    GradientStop { position: 0; color: Qt.alpha(Theme.light ? Base16.base01 : Theme.crust, 0.985) }
                    GradientStop { position: 1; color: Qt.alpha(Base16.base00, 0.985) }
                }

                PathSvg { path: `M-400 -400 H${shell.sx} V${root.cy - root.j} L${shell.sx + 2 * root.j} ${root.cy + root.j} V${root.sh + 400} H-400 Z ${shell.panePath}` }
            }

            // the frame, a plate's width in from the edges, its corners cut as the bar's
            ShapePath {
                strokeColor: Qt.alpha(Look.line, Theme.light ? 0.55 : 0.35)
                strokeWidth: 1
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin

                PathSvg {
                    path: {
                        const d = shell.d, x = shell.sx - d, k = d * 0.4142, h = root.sh;
                        return `M${d} ${d + 14} L${d + 14} ${d} H${x} V${root.cy - root.j + k} L${x + 2 * root.j} ${root.cy + root.j + k} V${h - d} H${d + 40} L${d} ${h - d - 40} Z`;
                    }
                }
            }

            ShapePath {
                strokeColor: Look.hairline
                strokeWidth: 1
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin

                PathSvg { path: `M${shell.sx - 0.5} -10 V${root.cy - root.j} L${shell.sx + 2 * root.j - 0.5} ${root.cy + root.j} V${root.sh + 10}` }
            }

            // the step lit a little way in
            ShapePath {
                strokeColor: Qt.alpha(root.seamTone, 0.45 + 0.55 * root.power)
                strokeWidth: 2.5
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg { path: `M${shell.sx - 6} ${root.cy - root.j + 8} L${shell.sx + 2 * root.j - 6} ${root.cy + root.j - 2}` }
            }

            // where the other door's bolts go in
            ShapePath {
                strokeColor: Look.slotStroke
                strokeWidth: 1
                fillColor: Look.slotFill

                PathSvg {
                    path: root.bolts.map(b => {
                        const y = root.sh - b, x = shell.sx + 2 * root.j;
                        return `M${x - 64} ${y - 16} H${x} V${y + 16} H${x - 64} Z`;
                    }).join(" ")
                }
            }

            // the bolts' own housings
            ShapePath {
                strokeColor: Look.slotStroke
                strokeWidth: 1
                fillColor: Look.slotFill

                PathSvg {
                    path: root.bolts.map(b => `M${shell.sx - 196} ${b - 16} H${shell.sx} V${b + 16} H${shell.sx - 196} Z`).join(" ")
                }
            }
        }

        // the recess around the window, with a tread above and below the glass
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Qt.alpha(Theme.light ? Base16.base00 : Theme.crust, Theme.light ? 0.5 : 0.35)
                fillRule: ShapePath.OddEvenFill
                strokeColor: Qt.alpha(Look.line, Theme.light ? 0.5 : 0.3)
                strokeWidth: 1
                joinStyle: ShapePath.MiterJoin

                PathSvg { path: `${shell.cut(shell.recess, 40, 14)} ${shell.panePath}` }
            }
        }

        Meter {
            x: shell.recess.x + shell.recess.width - width - 60
            y: shell.recess.y + 18
            width: Math.min(360, shell.recess.width - 120)
            enabled: false
            value: 0
        }

        Meter {
            x: shell.recess.x + 60
            y: shell.recess.y + shell.recess.height - 48
            width: Math.min(360, shell.recess.width - 120)
            enabled: false
            value: 0
        }

        // the glass: a tint, a dark rim inside the frame, a gloss band that a fixed light drags across as the door
        // moves, and the light cuts lit like the bar's
        Shape {
            id: glass

            readonly property rect r: shell.pane
            readonly property real sweep: r.x - 900 + 0.32 * stage.travel

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillColor: Qt.alpha(root.mix(Theme.light ? Base16.base00 : Theme.crust, root.danger, 0.55 * root.red), (Theme.light ? 0.16 : 0.3) + 0.12 * root.red)

                PathSvg { path: shell.panePath }
            }

            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0
                    y1: glass.r.y
                    x2: 0
                    y2: glass.r.y + glass.r.height
                    GradientStop { position: 0; color: Qt.alpha(Theme.crust, Theme.light ? 0.18 : 0.5) }
                    GradientStop { position: Math.min(0.3, 56 / glass.r.height); color: Qt.alpha(Theme.crust, 0) }
                    GradientStop { position: Math.max(0.7, 1 - 56 / glass.r.height); color: Qt.alpha(Theme.crust, 0) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.crust, Theme.light ? 0.18 : 0.5) }
                }

                PathSvg { path: shell.panePath }
            }

            // bands along the seam's `\`, a broad one and a thin one beside it
            ShapePath {
                id: gloss

                readonly property real a: Theme.light ? 0.14 : 0.075

                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: glass.sweep
                    y1: glass.r.y
                    x2: glass.sweep + 700
                    y2: glass.r.y - 700
                    GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, gloss.a) }
                    GradientStop { position: 0.47; color: Qt.rgba(1, 1, 1, gloss.a * 0.55) }
                    GradientStop { position: 0.52; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.58; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, gloss.a * 0.45) }
                    GradientStop { position: 0.62; color: Qt.rgba(1, 1, 1, 0) }
                }

                PathSvg { path: shell.panePath }
            }

            ShapePath {
                strokeColor: Qt.alpha(root.mix(Theme.light ? Base16.base03 : Base16.base02, root.danger, 0.6 * root.red), 0.9)
                strokeWidth: 6
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin

                PathSvg { path: shell.panePath }
            }

            ShapePath {
                strokeColor: root.mix(Look.hairline, root.danger, root.red)
                strokeWidth: 1
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin

                PathSvg { path: shell.cut(Qt.rect(glass.r.x - 3.5, glass.r.y - 3.5, glass.r.width + 7, glass.r.height + 7), 58, 21) }
            }

            ShapePath {
                strokeColor: Qt.alpha(root.seamTone, 0.3 + 0.45 * root.power)
                strokeWidth: 2.5
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg {
                    path: {
                        const r = glass.r, o = 7;
                        return `M${r.x - o} ${r.y + 20 - o + 4} L${r.x + 20 - o + 4} ${r.y - o} M${r.x + r.width + o} ${r.y + r.height - 20 + o - 4} L${r.x + r.width - 20 + o - 4} ${r.y + r.height + o}`;
                    }
                }
            }
        }

        // treads of slanted segments by the seam, above and below the bolts
        Repeater {
            model: [root.bolts[0] - 68, root.bolts[2] + 68]

            delegate: Meter {
                required property var modelData

                x: shell.sx - 196
                y: modelData - 15
                width: 180
                enabled: false
                value: 0
            }
        }
    }

    component Bolts: Item {
        id: boltSet

        width: root.sw
        height: root.sh

        Repeater {
            model: root.bolts

            delegate: Item {
                id: bolt

                required property int index
                required property var modelData
                readonly property real e: root.outBack(root.clamp01((root.boltT - index * 0.14) / 0.72), 1.6)

                x: root.cx - root.j - root.hg - 186 + 58 * e
                y: modelData - 11
                width: 182
                height: 22

                Outline {
                    anchors.fill: parent
                    deep: 8
                    light: 3
                    fill: Theme.light ? Base16.base03 : Base16.base02
                    stroke: Look.hairline
                }

                Rectangle {
                    x: parent.width - 30
                    y: 5
                    width: 16
                    height: parent.height - 10
                    color: root.seamTone
                    opacity: 0.4 + 0.6 * root.power
                }
            }
        }
    }

    Item {
        id: stage

        width: root.sw
        height: root.sh
        scale: root.u
        transformOrigin: Item.TopLeft

        readonly property real travel: root.slide * (root.cx + root.j + 120) + Math.max(-3, root.jolt)

        Shell {
            x: -stage.travel
        }

        Item {
            x: stage.travel
            width: root.sw
            height: root.sh

            Shell {
                rotation: 180
            }
        }

        Bolts {
            x: -stage.travel
        }

        Item {
            x: stage.travel
            width: root.sw
            height: root.sh

            Bolts {
                rotation: 180
            }
        }

        // the left door's face: avatar and greeting above the step, the field below it, the music out to the side
        Item {
            id: leftFace

            x: -stage.travel
            width: root.sw
            height: root.sh

            Item {
                id: avatar

                x: root.cx - 292 - root.g - 136
                y: root.cy - 292
                width: 128
                height: 128

                Shadow {
                    anchors.fill: parent
                    deep: 22
                    light: 6
                }

                Picture {
                    anchors.fill: parent
                    source: Qt.resolvedUrl("avatar.png")
                    deep: 22
                }

                Brackets {
                    anchors.fill: parent
                    anchors.margins: -8
                    deep: 30
                    arm: 16
                    color: root.seamTone
                    shown: root.power > 0.5
                }
            }

            Column {
                anchors.right: avatar.left
                anchors.rightMargin: 30
                y: avatar.y + 10
                spacing: 6

                Word {
                    anchors.right: parent.right
                    text: `Hello, ${Quickshell.env("USER") ?? ""}`
                    font.pixelSize: 40
                }

                Text {
                    anchors.right: parent.right
                    text: `LOCKED SINCE ${Qt.formatTime(root.lockedAt, "HH:mm")}`
                    color: Look.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: 600
                    font.letterSpacing: 2
                }
            }

            Slab {
                id: field

                readonly property bool typing: root.ctx.password.length > 0
                readonly property color tone: root.mix(root.typing ? root.accent : root.accent, root.danger, root.red)

                x: root.cx + 56 - root.g - 560 + root.kick * 8
                y: root.cy + 56
                height: 84
                face: 560
                fill: Look.headFill
                stroke: root.red > 0.05 ? Qt.alpha(root.danger, 0.8) : typing ? Qt.alpha(root.accent, 0.7) : Look.hairline
                edge: tone
                lit: typing || root.red > 0 ? 1 : 0.4 + 0.35 * root.power
                topLit: true
                scale: typing ? 1.035 : 1

                Behavior on scale {
                    SpringAnimation { spring: 4; damping: 0.25; epsilon: 0.001 }
                }

                Brackets {
                    x: 42
                    y: -9
                    width: field.face + 18
                    height: field.height + 18
                    deep: 22
                    arm: 18
                    color: field.tone
                    shown: field.typing || root.red > 0.5
                }

                Tag {
                    x: 42 + 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.layout !== ""
                    text: root.layout.toUpperCase()
                }

                // the typed dots, slanted like the meters' segments; the oldest scroll out at the left
                Item {
                    id: dots

                    readonly property real pitch: 20
                    readonly property int fit: Math.floor(width / pitch)

                    x: 42 + 70
                    y: 0
                    width: field.face - 210
                    height: field.height
                    clip: true

                    Item {
                        x: Math.min((dots.width - root.ctx.password.length * dots.pitch) / 2, dots.width - root.ctx.password.length * dots.pitch)
                        width: root.ctx.password.length * dots.pitch
                        height: parent.height

                        Repeater {
                            model: root.ctx.password.length

                            delegate: Shape {
                                id: dot

                                required property int index
                                property real pop: 0

                                x: index * dots.pitch
                                y: (dots.height - 26) / 2 - (1 - pop) * 14 - (root.checking ? 6 * Math.max(0, Math.sin(2 * Math.PI * (root.wave - index * 0.07))) : 0)
                                width: 22
                                height: 26
                                scale: 0.3 + 0.7 * pop
                                opacity: Math.min(1, pop * 2)
                                preferredRendererType: Shape.CurveRenderer
                                Component.onCompleted: popIn.start()

                                NumberAnimation {
                                    id: popIn

                                    target: dot
                                    property: "pop"
                                    to: 1
                                    duration: 380
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.2
                                }

                                ShapePath {
                                    strokeColor: "transparent"
                                    fillColor: root.ctx.unlocking ? root.good : root.accent

                                    PathSvg { path: "M0 0 H7 L22 26 H15 Z" }
                                }
                            }
                        }
                    }

                    // the dots a wrong password throws out
                    Item {
                        x: (dots.width - root.ghost * dots.pitch) / 2
                        visible: root.ghost > 0

                        Repeater {
                            model: root.ghost

                            delegate: Shape {
                                required property int index

                                x: index * dots.pitch
                                y: (dots.height - 26) / 2 + root.fall * (40 + (index % 3) * 14)
                                width: 22
                                height: 26
                                rotation: root.fall * (index % 2 ? 24 : -18)
                                opacity: 1 - root.fall
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    strokeColor: "transparent"
                                    fillColor: root.danger

                                    PathSvg { path: "M0 0 H7 L22 26 H15 Z" }
                                }
                            }
                        }
                    }
                }

                Text {
                    x: dots.x
                    width: dots.width
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.ctx.password === "" && root.ghost === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: "PASSWORD"
                    color: Look.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: 600
                    font.letterSpacing: 4
                }

                Tag {
                    id: caps

                    property real on: root.ctx.capsLock ? 1 : 0

                    x: field.face + 42 - 96 - width
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CAPS"
                    ink: Theme.onAccent
                    fill: root.warn
                    stroke: root.warn
                    scale: on
                    visible: on > 0.01

                    Behavior on on {
                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                    }
                }

                Seat {
                    x: field.face + 42 - 78
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: root.ctx.unlocking ? "\u{F012C}" : "\u{F0311}"
                    ink: root.ctx.unlocking ? root.good : root.accent
                    on: field.typing || root.ctx.unlocking
                    onClicked: root.submit()
                }
            }

            Wire {
                anchors.fill: parent
                visible: media.visible
                lit: root.player?.isPlaying ?? false
                points: [[field.x + 38, field.y + 42], [root.cx - 560, field.y + 42], [root.cx - 560, media.y + 100], [media.x + media.width, media.y + 100]]
            }

            Item {
                id: media

                x: root.cx - 600 - width
                y: root.cy + 98
                width: 420
                height: 196
                visible: root.player !== null

                Shadow {
                    anchors.fill: parent
                }

                Outline {
                    id: mediaPlate

                    anchors.fill: parent
                }

                Edges {
                    anchors.fill: parent
                    shape: mediaPlate
                    color: Look.line
                }

                Picture {
                    x: 22
                    y: 22
                    width: 132
                    height: 132
                    source: root.player?.trackArtUrl ?? ""
                    deep: 14
                }

                Column {
                    x: 176
                    y: 20
                    width: 224
                    spacing: 2

                    Text {
                        text: root.player?.isPlaying ? "NOW PLAYING" : "PAUSED"
                        color: Theme.accMedia
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: 600
                        font.letterSpacing: 1.5
                    }

                    Word {
                        width: parent.width
                        text: root.player?.trackTitle ?? ""
                        font.pixelSize: 22
                    }

                    Text {
                        width: parent.width
                        text: root.player?.trackArtist ?? ""
                        color: Look.soft
                        elide: Text.ElideRight
                        font.family: "Archivo"
                        font.pixelSize: 16
                    }
                }

                Row {
                    x: 176
                    y: 100
                    spacing: 10

                    Repeater {
                        model: [["\u{F04AE}", "previous"], [root.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}", "togglePlaying"], ["\u{F04AD}", "next"]]

                        delegate: Seat {
                            required property var modelData
                            required property int index

                            glyph: modelData[0]
                            ink: Theme.accMedia
                            hot: root.mediaHover === index
                            on: index === 1 && (root.player?.isPlaying ?? false)
                            onClicked: root.player?.[modelData[1]]()
                        }
                    }
                }

                Meter {
                    x: 176
                    y: 148
                    width: 150
                    enabled: false
                    tint: Theme.accMedia
                    value: (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 1)
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    y: 154
                    text: root.time(root.player?.position ?? 0)
                    color: Look.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                }
            }
        }

        // the right door's face: the clock above the step, the status plates out to the side, the message and power below
        Item {
            id: rightFace

            x: stage.travel
            width: root.sw
            height: root.sh

            Slab {
                id: clockSlab

                x: root.cx - 292 + root.g
                y: root.cy - 292
                height: 190
                face: 560
                fill: Look.headFill
                edge: root.seamTone
                lit: 0.45 + 0.55 * root.power
                topLit: true

                Row {
                    id: timeRow

                    readonly property string hm: Qt.formatTime(root.now, "HH:mm")

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 22
                    spacing: 18

                    Row {
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            model: 5

                            delegate: Roll {
                                required property int index

                                text: timeRow.hm[index]
                                font.family: Theme.fontFamily
                                font.pixelSize: 112
                                font.weight: 700
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 76
                        rotation: -35
                        antialiasing: true
                        color: Look.line
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: -2

                        Text {
                            text: Qt.locale("de_DE").toString(root.now, "ddd").replace(".", "").toUpperCase()
                            color: root.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 26
                            font.weight: 700
                            font.letterSpacing: 2
                        }

                        Text {
                            text: Qt.locale("de_DE").toString(root.now, "dd.MM")
                            color: Look.soft
                            font.family: Theme.fontFamily
                            font.pixelSize: 32
                            font.weight: 560
                        }
                    }
                }

                // the seconds, one slanted segment each
                Meter {
                    x: 130
                    y: 148
                    width: 560
                    enabled: false
                    value: root.now.getSeconds() / 59
                    tint: root.seamTone
                }
            }

            Repeater {
                model: stats.visibleChildren.length

                delegate: Wire {
                    required property int index
                    readonly property Item stat: stats.visibleChildren[index] ?? null

                    anchors.fill: parent
                    visible: stat !== null
                    lit: root.power > 0.5 && index === 0
                    color: lit ? root.seamTone : Look.line
                    points: stat ? [[clockSlab.x + clockSlab.width - 95 - 4, clockSlab.y + 95], [stats.x - 40, clockSlab.y + 95], [stats.x - 40, stats.y + stat.y + stat.height / 2], [stats.x, stats.y + stat.y + stat.height / 2]] : []
                }
            }

            Column {
                id: stats

                x: root.cx + 620
                y: clockSlab.y + 95 - height / 2
                spacing: 10

                Stat {
                    glyph: !Sys.netDevice ? "\u{F05AA}" : Sys.wifi ? "\u{F05A9}" : "\u{F0200}"
                    hue: Theme.accWifi
                    label: !Sys.netDevice ? "NETWORK" : Sys.wifi ? `WI-FI · ${Sys.wifiStrength} %` : "ETHERNET"
                    value: !Sys.netDevice ? "Offline" : Sys.wifi?.name ?? Sys.netDevice.name
                }

                Stat {
                    visible: Sys.battery !== null
                    glyph: Sys.battery?.status === "Charging" ? "\u{F0084}" : "\u{F0079}"
                    hue: Theme.accBattery
                    label: Sys.battery?.status === "Charging" ? "CHARGING" : "BATTERY"
                    value: `${Sys.battery?.capacity ?? 0} %`
                    meter: (Sys.battery?.capacity ?? 0) / 100
                }

                Stat {
                    glyph: "\u{F009A}"
                    hue: Base16.muted ? Theme.muteTone : Base16.base09
                    label: "NOTIFICATIONS"
                    value: root.ctx.unread > 0 ? `${root.ctx.unread} unread` : "All read"
                }
            }

            // under the clock, beside the field: what the field wants or what went wrong
            Row {
                id: message

                readonly property bool failed: root.ctx.failed && root.ctx.password === ""
                readonly property var line: root.ctx.unlocking ? ["\u{F0FC6}", "Unlocking", root.good]
                    : root.checking ? ["\u{F0997}", "Checking…", root.accent]
                    : failed ? ["\u{F0026}", root.ctx.status.startsWith("Authentication failed") || root.ctx.status === "" ? "Wrong password" : root.ctx.status, root.danger]
                    : root.ctx.capsLock ? ["\u{F0632}", "Caps Lock is on", root.warn]
                    : ["\u{F030C}", root.ctx.layout ? `${root.ctx.layout}  ·  Esc clears` : "Esc clears the field", Look.dim]

                x: root.cx + 56 + root.g + 40
                y: root.cy + 98 - height / 2
                spacing: 12

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: message.line[0]
                    size: 22
                    renderType: Text.QtRendering
                    color: message.line[2]
                }

                Word {
                    anchors.verticalCenter: parent.verticalCenter
                    text: message.line[1]
                    color: message.line[2] === Look.dim ? Look.soft : message.line[2]
                    font.pixelSize: 21
                }

                Tag {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: message.failed && root.ctx.attempts > 0
                    text: root.ctx.attempts === 1 ? "1 FAILED ATTEMPT" : `${root.ctx.attempts} FAILED ATTEMPTS`
                    ink: root.danger
                    stroke: Qt.alpha(root.danger, 0.6)
                }
            }

            Slab {
                id: powerSlab

                x: root.cx + 176 + root.g + 24
                y: root.cy + 176
                height: 72
                face: 540
                lit: 0.35 + 0.4 * root.power
                edge: Look.line

                Repeater {
                    model: root.keys

                    delegate: Item {
                        id: pkey

                        required property var modelData
                        required property int index
                        readonly property bool hot: root.powerHover === index
                        readonly property bool arming: root.armed === index
                        readonly property color ink: arming ? root.danger : hot ? (index === 0 ? Theme.accPower : root.danger) : Look.soft

                        x: 36 + 20 + index * (powerSlab.face - 40) / 3
                        y: 10
                        width: (powerSlab.face - 40) / 3 - 10
                        height: powerSlab.height - 20
                        scale: hot || arming ? 1.08 : 1

                        Behavior on scale {
                            SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.005 }
                        }

                        Outline {
                            anchors.fill: parent
                            deep: 10
                            light: 3
                            fill: pkey.arming ? Qt.alpha(root.danger, 0.18) : pkey.hot ? Qt.alpha(pkey.ink, 0.12) : "transparent"
                            stroke: pkey.hot || pkey.arming ? Qt.alpha(pkey.ink, 0.8) : "transparent"
                        }

                        // the wind-up drains from right to left
                        Rectangle {
                            visible: pkey.arming
                            x: 6
                            y: parent.height - 6
                            width: (parent.width - 12) * root.wind
                            height: 2.5
                            color: root.danger
                        }

                        Brackets {
                            anchors.fill: parent
                            anchors.margins: -6
                            deep: 14
                            arm: 8
                            color: pkey.ink
                            shown: pkey.hot || pkey.arming
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 9

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pkey.modelData.glyph
                                size: 21
                                renderType: Text.QtRendering
                                color: pkey.ink
                            }

                            Word {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pkey.arming ? `${pkey.modelData.doing} ${Math.max(1, Math.ceil((1 - root.wind) * root.hold / 1000))}` : pkey.modelData.text
                                color: pkey.hot || pkey.arming ? pkey.ink : Look.strong
                                font.pixelSize: 16
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.powerHover = pkey.index
                            onExited: if (root.powerHover === pkey.index) root.powerHover = -1
                            onClicked: root.press(pkey.index)
                        }
                    }
                }
            }

            Text {
                x: powerSlab.x + 72 + 40
                y: powerSlab.y + powerSlab.height + 12
                visible: root.armed >= 0
                text: "CLICK AGAIN TO GO NOW  ·  ANY KEY STOPS"
                color: root.danger
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: 600
                font.letterSpacing: 1.5
            }
        }
    }
}
