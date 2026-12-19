import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.bar
import qs.theme
import "../notifications/styles/orrery"

// The Horizon's clock dial in the middle of the screen, the six actions as sectors of a ring around it.
// The dial's arm points at the chosen sector; for Reboot and Shutdown it sweeps once round the ticked rim.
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
    readonly property int hold: 3000

    // the ring, in px at 1440 px of screen height
    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real hub: 158 * u
    readonly property real inner: 194 * u
    readonly property real outer: 420 * u
    readonly property real rimR: 448 * u
    readonly property real lift: 16 * u

    readonly property color accent: Look.accent
    readonly property color danger: Base16.base08

    // every spring and the countdown run on this clock
    property real now: 0
    property int focusIndex: 0
    property int cdIndex: -1
    property real cdStart: 0
    readonly property real cdLeft: cdIndex < 0 ? 0 : Math.max(0, hold - (now - cdStart))
    readonly property real cdP: cdIndex < 0 ? 0 : 1 - cdLeft / hold
    property bool closing: false
    property int fired: -1
    property real firedAt: 0

    // springs: value, velocity
    property real show: 0
    property real showV: 0
    property real arm: -90
    property real armV: 0
    property real red: 0
    property real redV: 0
    property real wind: 0
    property real windV: 0
    property real windFrom: 0
    property int windAt: 0
    // all springs at rest; the frame clock stops until something moves again
    property bool idle: false

    function centre(i) {
        return -90 + i * 60;
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    // one damped spring; f in Hz, z the damping ratio (below 1 overshoots)
    function spring(o, key, target, f, z, dt) {
        const w = 2 * Math.PI * f;
        let x = o[key], v = o[key + "V"];
        for (let left = dt / 1000; left > 0; left -= 0.004) {
            const h = Math.min(0.004, left);
            v += (w * w * (target - x) - 2 * z * w * v) * h;
            x += v * h;
        }
        if (Math.abs(target - x) < 0.0005 && Math.abs(v) < 0.005) {
            x = target;
            v = 0;
        }
        o[key] = x;
        o[key + "V"] = v;
        return v !== 0;
    }

    function advance(dt) {
        now += dt;
        const t = now;
        // the sectors fan out one after another in the first 250 ms
        let moving = t < 300;
        moving |= spring(root, "show", closing ? 0 : 1, closing ? 3.2 : 2.2, closing ? 1 : 0.78, dt);
        moving |= spring(root, "red", cdIndex >= 0 ? 1 : 0, 4, 1, dt);
        moving |= spring(root, "wind", 0, 3.4, 0.82, dt);
        if (cdIndex >= 0) {
            // the arm goes once round, from its sector back to it
            arm = centre(cdIndex) + 360 * cdP;
            armV = 0;
            if (cdLeft <= 0) fire(cdIndex);
        } else {
            let target = centre(focusIndex);
            target += 360 * Math.round((arm - target) / 360);
            moving |= spring(root, "arm", target, 2.6, 0.62, dt);
        }
        for (let i = 0; i < sectors.count; i++) moving |= sectors.itemAt(i)?.advance(dt, t) ?? true;
        idle = !moving;
        if (fired >= 0 && t - firedAt > 170) closing = true;
        if (closing && show < 0.015) finish();
    }

    function finish() {
        // every screen has a window; only the first to finish closes the menu and runs the action
        if (!Power.open) return;
        const i = fired;
        fired = -1;
        Power.open = false;
        if (i >= 0) Power.run(actions[i].name);
    }

    function fire(i) {
        if (fired >= 0) return;
        cdIndex = -1;
        focusIndex = i;
        fired = i;
        firedAt = now;
    }

    function cancel() {
        if (cdIndex < 0) return;
        windFrom = cdP;
        wind = 1;
        windV = 0;
        windAt = cdIndex;
        // back the short way: from where the sweep stopped to the sector
        arm = centre(cdIndex) + 360 * cdP;
        cdIndex = -1;
    }

    function activate(i) {
        if (fired >= 0 || closing) return;
        const a = actions[i];
        if (!a.guarded) return fire(i);
        if (cdIndex === i) return fire(i);
        cancel();
        focusIndex = i;
        cdIndex = i;
        cdStart = now;
    }

    function step(d) {
        cancel();
        focusIndex = (focusIndex + d + actions.length) % actions.length;
    }

    function press(key, auto) {
        if (closing || fired >= 0) return true;
        const i = actions.findIndex(a => a.key === key);
        if (auto) return i >= 0;
        if (key === Qt.Key_Escape) {
            if (cdIndex >= 0) cancel();
            else closing = true;
        } else if (i >= 0) {
            if (cdIndex >= 0 && cdIndex !== i) {
                cancel();
                focusIndex = i;
            } else activate(i);
        } else if (key === Qt.Key_Right || key === Qt.Key_Down || key === Qt.Key_Tab) step(1);
        else if (key === Qt.Key_Left || key === Qt.Key_Up || key === Qt.Key_Backtab) step(-1);
        else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) activate(focusIndex);
        else if (cdIndex >= 0) cancel();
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

    onFocusIndexChanged: idle = false

    FrameAnimation {
        running: !root.idle || root.cdIndex >= 0 || root.closing || root.fired >= 0
        onTriggered: root.advance(Math.min(50, frameTime * 1000))
    }

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    FileView {
        id: uptime

        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)

        path: `${Tools.proc}/uptime`
    }

    FileView {
        id: hostname

        path: `${Tools.proc}/hostname`
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = root.press(event.key, event.isAutoRepeat)

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Base16.base00, Theme.light ? 0.5 : 0.62)
            opacity: Math.min(1, root.show * 1.4)
        }

        // a darker pool under the ring
        Rectangle {
            x: root.cx - width / 2
            y: root.cy - height / 2
            width: 2 * (root.rimR + 260 * root.u)
            height: width
            radius: width / 2
            opacity: Math.min(1, root.show)
            color: "transparent"

            Shape {
                anchors.fill: parent

                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: root.rimR + 260 * root.u
                        centerY: centerX
                        centerRadius: centerX
                        focalX: centerX
                        focalY: centerX
                        GradientStop { position: 0; color: Qt.alpha(Base16.base00, 0.55) }
                        GradientStop { position: 0.62; color: Qt.alpha(Base16.base00, 0.4) }
                        GradientStop { position: 1; color: Qt.alpha(Base16.base00, 0) }
                    }

                    PathAngleArc {
                        centerX: root.rimR + 260 * root.u
                        centerY: centerX
                        radiusX: centerX
                        radiusY: centerX
                        sweepAngle: 360
                    }
                }
            }
        }

        // the horizon, ticked from the dial out to both edges
        Repeater {
            model: 2

            delegate: Item {
                id: side

                required property int index
                readonly property real start: root.rimR + 18 * root.u
                readonly property real room: root.cx - start
                readonly property real drawn: room * Math.max(0, Math.min(1, root.show))

                x: index === 0 ? root.cx - start - drawn : root.cx + start
                y: root.cy - 1
                width: drawn
                height: 2

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: side.index === 0 ? 0 : 1; color: Qt.alpha(Look.dim, 0.1) }
                        GradientStop { position: side.index === 0 ? 1 : 0; color: Look.dim }
                    }
                }

                Repeater {
                    model: Math.max(0, Math.floor(side.room / 40))

                    delegate: Rectangle {
                        required property int index
                        readonly property int n: Math.ceil(side.start / 40) + index
                        readonly property real off: n * 40 - side.start
                        readonly property bool major: n % 5 === 0

                        visible: off < side.drawn
                        x: (side.index === 0 ? side.drawn - off : off) - 1
                        y: 1 - height / 2
                        width: 2
                        height: major ? 18 : 8
                        opacity: 1 - 0.85 * off / side.room
                        color: Look.dim
                    }
                }
            }
        }

        // the horizon runs on through the gaps of the ring into the dial
        Rectangle {
            x: root.cx - width / 2
            y: root.cy - 1
            width: 2 * root.rimR + 36 * root.u
            height: 2
            color: Look.dim
            opacity: Math.min(1, root.show)
        }

        // context plates on the horizon
        component HorizonPlate: Rectangle {
            id: plate

            property int side: -1
            default property alias content: row.data

            readonly property real gap: Math.min(300 * root.u + 80, (root.cx - root.rimR - width) / 2)

            x: root.cx + plate.side * (root.rimR + gap) - (plate.side < 0 ? width : 0) + plate.side * 40 * (1 - root.show)
            y: root.cy - height / 2
            width: row.implicitWidth + 36
            height: 46
            radius: 23
            opacity: Math.max(0, Math.min(1, root.show * 1.6 - 0.5))
            color: Qt.alpha(Base16.base01, 0.95)
            border.color: Look.hairline

            Row {
                id: row

                anchors.centerIn: parent
                spacing: 14
            }
        }

        HorizonPlate {
            side: -1

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰀄"
                color: root.accent
                font.family: Theme.iconFamily
                font.pixelSize: 20
            }

            Name {
                anchors.verticalCenter: parent.verticalCenter
                text: `${Quickshell.env("USER")} · ${hostname.text().trim()}`
                color: Look.strong
                font.pixelSize: 17
            }

            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    const s = parseFloat(uptime.text()) || 0;
                    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
                    return h > 0 ? `up ${h} h ${m} min` : `up ${m} min`;
                }
            }
        }

        HorizonPlate {
            side: 1

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Sys.battery !== null
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sys.battery?.status === "Charging" ? "󰂄" : "󰁿"
                    color: Theme.accBattery
                    font.family: Theme.iconFamily
                    font.pixelSize: 20
                }

                Mono {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Sys.battery?.capacity ?? 0} %`
                    color: Look.soft
                }
            }

            Hint {
                anchors.verticalCenter: parent.verticalCenter
                key: "←→"
                label: "turn"
            }

            Hint {
                anchors.verticalCenter: parent.verticalCenter
                key: "↵"
                label: "run"
            }

            Hint {
                anchors.verticalCenter: parent.verticalCenter
                key: "Esc"
                label: root.cdIndex >= 0 ? "stop" : "close"
            }
        }

        // the ticked rim
        Item {
            id: rim

            x: root.cx
            y: root.cy
            opacity: Math.max(0, Math.min(1, root.show * 1.3 - 0.15))
            scale: 0.9 + 0.1 * root.show
            rotation: -30 * (1 - root.show)

            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Look.hairline
                    strokeWidth: 1.5
                    fillColor: "transparent"

                    PathAngleArc {
                        radiusX: root.rimR
                        radiusY: root.rimR
                        sweepAngle: 360
                    }
                }

                // the countdown, or the arm winding back after a cancel
                ShapePath {
                    id: countArc

                    readonly property real sweep: root.cdIndex >= 0 ? 360 * root.cdP : 360 * root.windFrom * root.wind

                    strokeColor: sweep > 0.5 ? root.danger : "transparent"
                    strokeWidth: 3.5
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"

                    PathAngleArc {
                        radiusX: root.rimR
                        radiusY: root.rimR
                        startAngle: root.centre(root.cdIndex >= 0 ? root.cdIndex : root.windAt)
                        sweepAngle: Math.max(0.01, countArc.sweep)
                    }
                }
            }

            Repeater {
                model: 72

                delegate: Rectangle {
                    required property int index
                    readonly property real angle: -90 + index * 5
                    readonly property bool major: index % 6 === 0
                    readonly property real from: root.centre(root.cdIndex >= 0 ? root.cdIndex : root.windAt)
                    readonly property real sweep: root.cdIndex >= 0 ? 360 * root.cdP : 360 * root.windFrom * root.wind
                    readonly property bool lit: sweep > 0.5 && ((angle - from) % 360 + 360) % 360 <= sweep

                    x: (root.rimR - 4 - width / 2) * Math.cos(angle * Math.PI / 180) - width / 2
                    y: (root.rimR - 4 - width / 2) * Math.sin(angle * Math.PI / 180) - height / 2
                    width: major ? 16 : 8
                    height: major ? 2 : 1.5
                    rotation: angle
                    antialiasing: true
                    color: lit ? root.danger : Look.dim
                    opacity: lit || major ? 1 : 0.7
                }
            }
        }

        Repeater {
            id: sectors

            model: root.actions

            delegate: Item {
                id: sector

                required property var modelData
                required property int index
                readonly property real mid: root.centre(index)
                readonly property bool focused: root.focusIndex === index
                readonly property bool counting: root.cdIndex === index
                readonly property real rad: mid * Math.PI / 180

                // springs
                property real grow: 0
                property real growV: 0
                property real lit: 0
                property real litV: 0
                property real up: 0
                property real upV: 0
                property real pulse: 0

                function advance(dt, t) {
                    // they fan out of the hub one after another, the focused one first
                    const order = (index - root.focusIndex + 6) % 6;
                    const go = root.closing ? 0 : t > 60 + 38 * order ? 1 : 0;
                    pulse = counting ? 0.5 - 0.5 * Math.cos((t - root.cdStart) / 1000 * 2 * Math.PI * 1.5) : 0;
                    return root.spring(sector, "grow", go, root.closing ? 3.4 : 2.4, root.closing ? 1 : 0.6, dt)
                        | root.spring(sector, "lit", focused ? 1 : 0, 5, 1, dt)
                        | root.spring(sector, "up", focused ? 1 : 0, 3.2, 0.45, dt);
                }

                readonly property real flash: root.fired === index ? Math.max(0, 1 - (root.now - root.firedAt) / 300) : 0
                readonly property real g: Math.max(0, grow)
                readonly property real spin: -24 * (1 - Math.min(1, g))
                readonly property real a: mid + spin
                readonly property real rIn: root.hub + (root.inner - root.hub) * Math.min(1.2, g)
                readonly property real rOut: rIn + (root.outer - root.inner) * g + root.lift * 0.6 * up
                readonly property real shift: root.lift * up
                readonly property real dx: shift * Math.cos(a * Math.PI / 180)
                readonly property real dy: shift * Math.sin(a * Math.PI / 180)
                // the same 6 px gap at both radii
                readonly property real gapIn: Math.asin(3 / Math.max(10, rIn)) * 180 / Math.PI
                readonly property real gapOut: Math.asin(3 / Math.max(10, rOut)) * 180 / Math.PI
                readonly property color tone: root.mix(root.accent, root.danger, counting ? root.red : root.fired === index ? 1 : 0)
                readonly property color fill: root.mix(root.mix(Qt.alpha(Base16.base01, 0.94), Qt.alpha(Base16.base02, 0.98), Math.min(1, lit * 1.5)), tone, lit * (0.88 + 0.12 * pulse) + flash * 0.3)
                readonly property color ink: root.mix(Base16.base05, Theme.onAccent, lit)

                x: root.cx + dx
                y: root.cy + dy
                opacity: Math.max(0, Math.min(1, g * 1.8))

                Shape {
                    id: shape

                    x: -root.outer - root.lift * 2
                    y: x
                    width: -2 * x
                    height: width
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real c: width / 2

                    // a soft halo round the lit one
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.alpha(sector.tone, 0.22 * sector.lit + 0.25 * sector.pulse)
                        strokeWidth: 10
                        joinStyle: ShapePath.RoundJoin
                        startX: shape.c + sector.rOut * Math.cos((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                        startY: shape.c + sector.rOut * Math.sin((sector.a - 30 + sector.gapOut) * Math.PI / 180)

                        PathAngleArc {
                            centerX: shape.c
                            centerY: shape.c
                            radiusX: sector.rOut
                            radiusY: sector.rOut
                            startAngle: sector.a - 30 + sector.gapOut
                            sweepAngle: 60 - 2 * sector.gapOut
                            moveToStart: false
                        }

                        PathAngleArc {
                            centerX: shape.c
                            centerY: shape.c
                            radiusX: sector.rIn
                            radiusY: sector.rIn
                            startAngle: sector.a + 30 - sector.gapIn
                            sweepAngle: -(60 - 2 * sector.gapIn)
                            moveToStart: false
                        }

                        PathLine {
                            x: shape.c + sector.rOut * Math.cos((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                            y: shape.c + sector.rOut * Math.sin((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                        }
                    }

                    ShapePath {
                        fillColor: sector.fill
                        strokeColor: root.mix(Look.hairline, sector.tone, sector.lit)
                        strokeWidth: 1.2
                        joinStyle: ShapePath.RoundJoin
                        startX: shape.c + sector.rOut * Math.cos((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                        startY: shape.c + sector.rOut * Math.sin((sector.a - 30 + sector.gapOut) * Math.PI / 180)

                        PathAngleArc {
                            centerX: shape.c
                            centerY: shape.c
                            radiusX: sector.rOut
                            radiusY: sector.rOut
                            startAngle: sector.a - 30 + sector.gapOut
                            sweepAngle: 60 - 2 * sector.gapOut
                            moveToStart: false
                        }

                        PathAngleArc {
                            centerX: shape.c
                            centerY: shape.c
                            radiusX: sector.rIn
                            radiusY: sector.rIn
                            startAngle: sector.a + 30 - sector.gapIn
                            sweepAngle: -(60 - 2 * sector.gapIn)
                            moveToStart: false
                        }

                        PathLine {
                            x: shape.c + sector.rOut * Math.cos((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                            y: shape.c + sector.rOut * Math.sin((sector.a - 30 + sector.gapOut) * Math.PI / 180)
                        }
                    }
                }

                // the label, upright, in the middle of the sector
                Column {
                    readonly property real r: (sector.rIn + sector.rOut) / 2 + 4 * root.u

                    x: r * Math.cos(sector.a * Math.PI / 180) - width / 2
                    y: r * Math.sin(sector.a * Math.PI / 180) - height / 2
                    spacing: 6
                    scale: 0.92 + 0.08 * sector.up

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: sector.modelData.glyph
                        color: sector.ink
                        font.family: Theme.iconFamily
                        font.pixelSize: 40 * root.u + 4 * sector.up
                    }

                    Name {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: sector.modelData.text
                        color: sector.ink
                        font.pixelSize: 19
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: Math.max(24, cap.implicitWidth + 14)
                        implicitHeight: 22
                        radius: 6
                        color: sector.lit > 0.5 ? Qt.alpha(Theme.onAccent, 0.18) : Base16.base02
                        border.color: sector.lit > 0.5 ? Qt.alpha(Theme.onAccent, 0.5) : Look.line

                        Mono {
                            id: cap

                            anchors.centerIn: parent
                            text: sector.counting ? `${sector.modelData.letter} again` : sector.modelData.letter
                            color: sector.ink
                            font.pixelSize: 13
                        }
                    }
                }
            }
        }

        // one hit test by angle and radius; a Shape as containmentMask missed most sectors
        MouseArea {
            property int over: -1

            function sectorAt(x, y) {
                const r = Math.hypot(x - root.cx, y - root.cy);
                if (r < root.inner || r > root.outer + root.lift) return -1;
                return Math.round(Math.atan2(y - root.cy, x - root.cx) * 3 / Math.PI + 7.5) % 6;
            }

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: over >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mouse => {
                const i = sectorAt(mouse.x, mouse.y);
                if (i >= 0) root.activate(i);
            }
            onExited: over = -1
            onPositionChanged: mouse => {
                const i = sectorAt(mouse.x, mouse.y);
                if (i >= 0 && i !== over && root.cdIndex < 0) root.focusIndex = i;
                over = i;
            }
        }

        // the arm, from the dial's face to the chosen sector
        Item {
            x: root.cx
            y: root.cy
            rotation: root.arm + (1 - root.show) * -40
            opacity: Math.max(0, Math.min(1, root.show * 2 - 0.6))

            readonly property color tone: root.mix(root.accent, root.danger, root.red)

            Rectangle {
                x: root.hub - 26 * root.u
                y: -1.5
                width: root.inner - 10 * root.u - x
                height: 3
                radius: 1.5
                antialiasing: true
                color: parent.tone
            }

            Rectangle {
                x: root.hub - 26 * root.u - 5
                y: -5
                width: 10
                height: 10
                radius: 5
                color: parent.tone
            }

            Rectangle {
                x: root.inner - 10 * root.u - 6
                y: -6
                width: 12
                height: 12
                radius: 6
                color: Base16.base00
                border.color: parent.tone
                border.width: 3
            }
        }

        // the dial
        Item {
            id: dial

            x: root.cx
            y: root.cy
            scale: 0.8 + 0.2 * root.show
            opacity: Math.min(1, root.show * 2)

            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 1.5
                    strokeColor: root.mix(Look.line, root.danger, root.red * 0.8)
                    fillGradient: LinearGradient {
                        y1: -root.hub
                        y2: root.hub
                        GradientStop { position: 0; color: Base16.base02 }
                        GradientStop { position: 1; color: Base16.base00 }
                    }

                    PathAngleArc {
                        radiusX: root.hub
                        radiusY: root.hub
                        sweepAngle: 360
                    }
                }
            }

            Repeater {
                model: 60

                delegate: Rectangle {
                    required property int index
                    readonly property real angle: -90 + index * 6
                    readonly property bool major: index % 5 === 0

                    x: (root.hub - 8 - width / 2) * Math.cos(angle * Math.PI / 180) - width / 2
                    y: (root.hub - 8 - width / 2) * Math.sin(angle * Math.PI / 180) - height / 2
                    width: major ? 9 : 5
                    height: major ? 1.8 : 1.2
                    rotation: angle
                    antialiasing: true
                    opacity: major ? 1 : 0.6
                    color: Look.dim
                }
            }

            // the face: the time and the chosen action, or the seconds left
            Column {
                anchors.centerIn: parent
                spacing: 4
                visible: root.cdIndex < 0

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "HH:mm")
                    color: Look.strong
                    font.pixelSize: 50 * root.u
                    font.weight: 640
                    font.features: ({ tnum: 1 })
                }

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.locale("de_DE").toString(clock.date, "ddd dd.MM").replace(". ", " ")
                    color: Look.soft
                    font.pixelSize: 16
                    font.weight: 560
                }

                Item {
                    width: 1
                    height: 10
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 90 * root.u
                    height: 1
                    color: Look.hairline
                }

                Item {
                    width: 1
                    height: 6
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.actions[root.focusIndex].about
                    color: root.accent
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 2
                visible: root.cdIndex >= 0

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Name {
                        text: (Math.ceil(root.cdLeft / 100) / 10).toFixed(1)
                        color: Look.strong
                        font.pixelSize: 58 * root.u
                        font.weight: 640
                        font.features: ({ tnum: 1 })
                    }

                    Name {
                        anchors.baseline: parent.children[0].baseline
                        text: "s"
                        color: Look.soft
                        font.pixelSize: 20
                    }
                }

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.cdIndex >= 0 ? root.actions[root.cdIndex].doing : ""
                    color: root.danger
                    font.pixelSize: 18
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Esc stops it"
                    color: Look.soft
                }
            }
        }
    }
}
