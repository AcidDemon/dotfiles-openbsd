import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../notifications/styles/orrery"

// The Horizon's dial is the password field: the time on its face, the typed dots under it and an arc
// that winds round it with every key. Avatar, the unlock key, status and power ride the orbit around it.
Item {
    id: root

    required property var ctx

    readonly property int unread: ctx.unread
    // "English (US)" becomes "us"; a name without a short code in brackets stays whole
    readonly property string layout: ctx.layoutCode

    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real dialR: 210 * u
    readonly property real arcR: 252 * u
    readonly property real orbitR: 362 * u

    readonly property color accent: Look.accent
    readonly property color danger: Base16.base08
    readonly property color warn: Theme.stWarning
    readonly property date date: clock.date
    property date lockedAt: new Date()

    // static, so a battery or network change never rebuilds the moons (and replays their swing-out)
    readonly property var moons: [
        { id: "avatar", a: 180, size: 120, order: 0 },
        { id: "key", a: 0, size: 76, order: 0 },
        { id: "net", a: -132, size: 50, order: 2 },
        { id: "bell", a: -90, size: 50, order: 3 },
        { id: "bat", a: -48, size: 50, order: 4 },
        { id: "suspend", a: 132, size: 54, order: 2, power: true, glyph: "\u{F04B2}", label: "Suspend" },
        { id: "reboot", a: 90, size: 54, order: 3, power: true, glyph: "\u{F0709}", label: "Reboot", guarded: true, doing: "Restarting" },
        { id: "shutdown", a: 48, size: 54, order: 4, power: true, glyph: "\u{F0425}", label: "Shutdown", guarded: true, doing: "Shutting down" }
    ]
    // what the status moons show; without a battery, network and bell close the gap
    readonly property var live: ({
        net: { a: Sys.battery ? -132 : -111, glyph: !Sys.netDevice ? "\u{F05AA}" : Sys.wifi ? "\u{F0928}" : "\u{F0200}", tone: Theme.accWifi, label: !Sys.netDevice ? "offline" : Sys.wifi?.name ?? Sys.netDevice.name },
        bell: { a: Sys.battery ? -90 : -69, glyph: "\u{F009A}", tone: Base16.muted ? Theme.muteTone : Base16.base09, label: root.unread > 0 ? `${root.unread} unread` : "all read" },
        bat: { hidden: !Sys.battery, glyph: Sys.battery?.status === "Charging" ? "\u{F0084}" : "\u{F0079}", tone: Theme.accBattery, label: `${Sys.battery?.capacity ?? 0} %` }
    })
    readonly property int hold: 3000

    // ms since the surface appeared; every spring and timing runs on it
    property real now: 0
    property bool idle: false
    property string hover: ""
    property bool checking: false
    property real exitAt: -1
    readonly property real exitE: exitAt < 0 ? 0 : ease(Math.min(1, (now - exitAt) / 280))

    property string cd: ""
    property real cdStart: 0
    readonly property real cdLeft: cd === "" ? 0 : Math.max(0, hold - (now - cdStart))
    readonly property real cdP: cd === "" ? 0 : 1 - cdLeft / hold
    readonly property var cdMoon: moons.find(m => m.id === cd) ?? null

    // springs: value, velocity
    property real show: 0
    property real showV: 0
    property real arc: 0
    property real arcV: 0
    property real red: 0
    property real redV: 0
    property real spin: 0
    property real spinV: 0
    property real sec: -90
    property real secV: 0
    property real wob: 0
    property real wobV: 0
    property real shake: 0
    property real shakeV: 0
    property real rowN: 0
    property real rowNV: 0
    property real ready: 0
    property real readyV: 0
    property real caps: 0
    property real capsV: 0
    property real cdF: 0
    property real cdFV: 0
    property real wind: 0
    property real windV: 0
    property real windFrom: 0
    property string windId: ""

    // when each dot arrived, and the dots a failure or Esc threw away
    property var born: []
    property int lostN: 0
    property real lostAt: -1000
    property bool lostRed: false

    function ease(v) {
        return 1 - Math.pow(1 - v, 3);
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    // a dot's pop: 0 to past 1 and back, a spring in closed form
    function pop(t) {
        return t <= 0 ? 0 : 1 - Math.exp(-t / 70) * Math.cos(t / 1000 * 2 * Math.PI * 5.5);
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

    function wake() {
        idle = false;
    }

    function advance(dt) {
        now += dt;
        const t = now;
        const n = ctx.password.length;
        let moving = t < 1200;
        moving |= spring(root, "show", 1, 2.2, 0.78, dt);
        // on unlock it has to close within the 280 ms fade
        moving |= spring(root, "arc", ctx.unlocking ? 360 : Math.min(n, 23) * 15, ctx.unlocking ? 7 : 3.2, ctx.unlocking ? 0.8 : 0.55, dt);
        moving |= spring(root, "red", ctx.failed ? 1 : 0, 4, 1, dt);
        moving |= spring(root, "wob", 0, 1.6, 0.22, dt);
        moving |= spring(root, "shake", 0, 6, 0.25, dt);
        moving |= spring(root, "rowN", Math.min(n, 16), 4, 0.8, dt);
        moving |= spring(root, "ready", n > 0 || ctx.unlocking ? 1 : 0, 3.2, 0.45, dt);
        moving |= spring(root, "caps", ctx.capsLock ? 1 : 0, 3.4, 0.5, dt);
        moving |= spring(root, "cdF", cd !== "" ? 1 : 0, 4, 0.9, dt);
        moving |= spring(root, "wind", 0, 3.4, 0.82, dt);
        // while PAM thinks the arc runs round; after, it settles back to the top
        if (checking) {
            spin += dt * 0.42;
            spinV = 0;
            moving = true;
        } else {
            moving |= spring(root, "spin", 360 * Math.round(spin / 360), 2.4, 0.7, dt);
        }
        // the seconds mark on the dial steps once a second with a small overshoot
        let target = -90 + 6 * date.getSeconds();
        target += 360 * Math.round((sec - target) / 360);
        moving |= spring(root, "sec", target, 3, 0.45, dt);
        for (let i = 0; i < moonRep.count; i++) moving |= moonRep.itemAt(i)?.advance(dt, t) ?? true;
        if (cd !== "") {
            moving = true;
            if (cdLeft <= 0) fire(cd);
        }
        moving |= t - (born[born.length - 1] ?? -1000) < 700 || t - lostAt < 500 || exitAt >= 0;
        idle = !moving;
    }

    function submitNow() {
        if (ctx.password === "" || ctx.unlocking) return;
        cancel();
        checking = true;
        ctx.submit();
        wake();
    }

    function fire(id) {
        cd = "";
        Power.run(id);
    }

    function cancel() {
        if (cd === "") return;
        windFrom = cdP;
        windId = cd;
        wind = 1;
        windV = 0;
        cd = "";
    }

    function act(id) {
        const m = moons.find(x => x.id === id);
        wake();
        if (!m?.power || ctx.unlocking) return;
        if (!m.guarded || cd === id) return fire(id);
        cancel();
        cd = id;
        cdStart = now;
    }

    function setHover(id, on) {
        if (on) hover = id;
        else if (hover === id) hover = "";
        wake();
    }

    opacity: 1 - exitE
    visible: opacity > 0.001

    Component.onCompleted: input.forceActiveFocus()

    Connections {
        target: root.ctx

        function onPasswordChanged() {
            const n = root.ctx.password.length;
            const next = root.born.slice(0, n);
            while (next.length < n) next.push(root.now);
            root.born = next;
            root.wake();
        }

        function onAttemptsChanged() {
            root.checking = false;
            root.lostN = Math.min(16, root.born.length || root.lostN);
            root.lostAt = root.now;
            root.lostRed = true;
            root.wobV = 170;
            root.shakeV = 900;
            root.wake();
        }

        function onFailedChanged() {
            if (root.ctx.failed) root.checking = false;
            root.wake();
        }

        function onUnlockingChanged() {
            if (!root.ctx.unlocking) return;
            root.checking = false;
            root.cd = "";
            root.exitAt = root.now;
            root.wake();
        }

        function onCapsLockChanged() {
            root.wake();
        }

        function onStatusChanged() {
            root.wake();
        }
    }

    FrameAnimation {
        running: !root.idle
        onTriggered: root.advance(Math.min(50, frameTime * 1000))
    }

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
        onDateChanged: root.wake()
    }

    FileView {
        id: hostname

        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)

        path: `${Tools.proc}/hostname`
    }

    TextInput {
        id: input

        width: 0
        height: 0
        opacity: 0
        echoMode: TextInput.Password
        text: root.ctx.password
        onTextEdited: {
            root.cancel();
            root.checking = false;
            root.ctx.password = text;
            root.ctx.failed = false;
        }
        onAccepted: root.submitNow()
        Keys.onPressed: event => {
            root.ctx.checkCapsLock(event);
            if (event.key === Qt.Key_Escape) {
                if (root.cd !== "") root.cancel();
                else if (root.ctx.password !== "") {
                    root.lostN = Math.min(16, root.born.length);
                    root.lostAt = root.now;
                    root.lostRed = false;
                    root.ctx.password = "";
                }
                root.wake();
                event.accepted = true;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    // the lock owns the screen: the wallpaper, blurred in as it appears
    Image {
        id: wallpaper

        // past the edges, so the blur does not pull transparency in
        anchors {
            fill: parent
            margins: -96
        }
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: false
    }

    MultiEffect {
        anchors.fill: wallpaper
        source: wallpaper
        opacity: root.clamp01(root.show * 1.6)
        blurEnabled: true
        blurMax: 64
        blur: root.clamp01(root.show)
        brightness: -0.06
        contrast: -0.18
        saturation: 0.05
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Base16.base00, Theme.light ? 0.66 : 0.5)
        opacity: root.clamp01(root.show * 1.4)
    }

    // a darker pool under the orbit
    Shape {
        readonly property real r: root.orbitR + 300 * root.u

        x: root.cx - r
        y: root.cy - r
        width: 2 * r
        height: 2 * r
        opacity: root.clamp01(root.show)
        scale: 1 + 0.4 * root.exitE

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.orbitR + 300 * root.u
                centerY: centerX
                centerRadius: centerX
                focalX: centerX
                focalY: centerX
                GradientStop { position: 0; color: Qt.alpha(Base16.base00, 0.6) }
                GradientStop { position: 0.6; color: Qt.alpha(Base16.base00, 0.42) }
                GradientStop { position: 1; color: Qt.alpha(Base16.base00, 0) }
            }

            PathAngleArc {
                centerX: root.orbitR + 300 * root.u
                centerY: centerX
                radiusX: centerX
                radiusY: centerX
                sweepAngle: 360
            }
        }
    }

    // the horizon, ticked from the orbit out to both edges
    Repeater {
        model: 2

        delegate: Item {
            id: side

            required property int index
            readonly property real start: root.orbitR + 74 * root.u
            readonly property real room: root.cx - start
            readonly property real drawn: room * root.clamp01(root.show) * (1 - root.exitE)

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

    Rectangle {
        x: root.cx - width / 2
        y: root.cy - 1
        width: 2 * root.orbitR
        height: 2
        color: Look.dim
        opacity: root.clamp01(root.show) * (1 - root.exitE)
    }

    // context plates on the horizon
    component HorizonPlate: Rectangle {
        id: plate

        property int side: -1
        default property alias content: row.data
        readonly property real inner: root.orbitR + 74 * root.u
        readonly property real gap: Math.min(300 * root.u + 60, (root.cx - inner - width) / 2)

        x: root.cx + side * (inner + gap) - (side < 0 ? width : 0) + side * 50 * (1 - root.show + root.exitE)
        y: root.cy - height / 2
        width: row.implicitWidth + 36
        height: 54
        radius: 27
        opacity: root.clamp01(root.show * 1.6 - 0.5)
        color: Qt.alpha(Base16.base01, 0.95)
        border.color: Look.hairline

        Row {
            id: row

            anchors.centerIn: parent
            spacing: 14
        }
    }

    component MediaKey: Rectangle {
        id: key

        property string name
        property string glyph
        property var run
        readonly property bool hot: root.hover === name

        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 34
        radius: 17
        scale: hot ? 1.12 : 1
        color: hot ? root.accent : Base16.base02
        border.color: hot ? root.accent : Look.line

        Text {
            anchors.centerIn: parent
            text: key.glyph
            color: key.hot ? Theme.onAccent : Base16.base05
            font.family: Theme.iconFamily
            font.pixelSize: 18
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: root.setHover(key.name, containsMouse)
            onClicked: key.run()
        }
    }

    HorizonPlate {
        side: -1
        visible: Sys.player !== null

        ClippingRectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 38
            radius: 19
            color: Base16.base02
            border.color: Look.line

            Image {
                anchors.fill: parent
                source: Sys.player?.trackArtUrl ?? ""
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            Name {
                width: Math.min(implicitWidth, 260)
                text: Sys.player?.trackTitle ?? ""
                color: Look.strong
                font.pixelSize: 16
            }

            Mono {
                width: Math.min(implicitWidth, 260)
                text: Sys.player?.trackArtist ?? ""
                font.pixelSize: 13
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            MediaKey {
                name: "prev"
                glyph: "\u{F04AE}"
                run: () => Sys.player.previous()
            }

            MediaKey {
                name: "play"
                glyph: Sys.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
                run: () => Sys.player.togglePlaying()
            }

            MediaKey {
                name: "next"
                glyph: "\u{F04AD}"
                run: () => Sys.player.next()
            }
        }
    }

    HorizonPlate {
        side: 1

        Name {
            anchors.verticalCenter: parent.verticalCenter
            text: `${Quickshell.env("USER")} · ${hostname.text().trim()}`
            color: Look.strong
            font.pixelSize: 17
        }

        Mono {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const m = Math.max(0, Math.floor((root.date - root.lockedAt) / 60000));
                const since = `locked ${Qt.formatTime(root.lockedAt, "HH:mm")}`;
                return m < 1 ? since : m < 60 ? `${since} · ${m} min` : `${since} · ${Math.floor(m / 60)} h ${m % 60} min`;
            }
        }

        Hint {
            anchors.verticalCenter: parent.verticalCenter
            key: "↵"
            label: "unlock"
        }

        Hint {
            anchors.verticalCenter: parent.verticalCenter
            key: "Esc"
            label: root.cd !== "" ? "stop" : "clear"
        }
    }

    // the orbit: a ticked ring, swung by a failure
    Item {
        x: root.cx
        y: root.cy
        rotation: root.wob - 30 * (1 - root.show)
        scale: (0.9 + 0.1 * root.show) * (1 + 0.3 * root.exitE)
        opacity: root.clamp01(root.show * 1.3 - 0.15)

        Shape {
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Look.hairline
                strokeWidth: 1.5
                fillColor: "transparent"

                PathAngleArc {
                    radiusX: root.orbitR
                    radiusY: root.orbitR
                    sweepAngle: 360
                }
            }

            // a guarded power action counting down, or winding back after Esc
            ShapePath {
                id: countArc

                readonly property real sweep: root.cd !== "" ? 360 * root.cdP : 360 * root.windFrom * root.wind
                readonly property var from: root.cdMoon ?? root.moons.find(m => m.id === root.windId)

                strokeColor: sweep > 0.5 ? root.danger : "transparent"
                strokeWidth: 3.5
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"

                PathAngleArc {
                    radiusX: root.orbitR
                    radiusY: root.orbitR
                    startAngle: countArc.from?.a ?? 0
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

                x: (root.orbitR - 4 - width / 2) * Math.cos(angle * Math.PI / 180) - width / 2
                y: (root.orbitR - 4 - width / 2) * Math.sin(angle * Math.PI / 180) - height / 2
                width: major ? 14 : 7
                height: major ? 2 : 1.5
                rotation: angle
                antialiasing: true
                color: Look.dim
                opacity: major ? 0.9 : 0.55
            }
        }
    }

    // the typing arc, between the dial and the orbit
    Item {
        id: arcItem

        x: root.cx + root.shake
        y: root.cy
        opacity: root.clamp01(root.show * 2 - 0.6)
        scale: 1 + 0.12 * root.exitE

        readonly property color tone: root.mix(root.accent, root.danger, root.red)

        Shape {
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Qt.alpha(Look.line, 0.35)
                strokeWidth: 1
                fillColor: "transparent"

                PathAngleArc {
                    radiusX: root.arcR
                    radiusY: root.arcR
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeColor: root.arc > 0.5 ? arcItem.tone : "transparent"
                strokeWidth: 7 * root.u
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"

                PathAngleArc {
                    radiusX: root.arcR
                    radiusY: root.arcR
                    startAngle: -90 + root.spin
                    sweepAngle: Math.max(0.01, Math.min(359.9, root.arc))
                }
            }
        }

        // the head of the arc, where the next key lands
        Rectangle {
            readonly property real a: (-90 + root.spin + Math.min(359.9, root.arc)) * Math.PI / 180

            visible: root.arc > 0.5
            x: root.arcR * Math.cos(a) - width / 2
            y: root.arcR * Math.sin(a) - height / 2
            width: 16 * root.u
            height: width
            radius: width / 2
            color: Base16.base00
            border.color: arcItem.tone
            border.width: 3.5 * root.u
        }
    }

    // the dial: time, date, the typed dots and the state of the field
    Item {
        id: dial

        x: root.cx + root.shake
        y: root.cy
        scale: (0.8 + 0.2 * root.show) * (1 + 0.15 * root.exitE)
        opacity: root.clamp01(root.show * 2)

        Shape {
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 1.5
                strokeColor: root.mix(root.mix(Look.line, root.warn, root.caps * 0.8), root.danger, root.red * 0.8)
                fillGradient: LinearGradient {
                    y1: -root.dialR
                    y2: root.dialR
                    GradientStop { position: 0; color: Base16.base02 }
                    GradientStop { position: 1; color: Base16.base00 }
                }

                PathAngleArc {
                    radiusX: root.dialR
                    radiusY: root.dialR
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

                x: (root.dialR - 9 - width / 2) * Math.cos(angle * Math.PI / 180) - width / 2
                y: (root.dialR - 9 - width / 2) * Math.sin(angle * Math.PI / 180) - height / 2
                width: major ? 10 : 5
                height: major ? 2 : 1.2
                rotation: angle
                antialiasing: true
                opacity: major ? 1 : 0.6
                color: Look.dim
            }
        }

        // the seconds, a short bright tick that steps round the dial
        Rectangle {
            x: (root.dialR - 11) * Math.cos(root.sec * Math.PI / 180) - width / 2
            y: (root.dialR - 11) * Math.sin(root.sec * Math.PI / 180) - height / 2
            width: 16
            height: 3
            radius: 1.5
            rotation: root.sec
            antialiasing: true
            color: root.accent
        }

        Item {
            opacity: 1 - root.cdF
            visible: opacity > 0.01

            Name {
                x: -width / 2
                y: -112 * root.u - height / 2
                text: Qt.locale("en_GB").toString(root.date, "dddd d MMMM")
                color: Look.soft
                font.pixelSize: Math.round(19 * root.u)
                font.weight: 560
            }

            Name {
                x: -width / 2
                y: -34 * root.u - height / 2
                text: Qt.formatTime(root.date, "HH:mm")
                color: Look.strong
                font.pixelSize: Math.round(100 * root.u)
                font.weight: 700
                font.features: ({ tnum: 1 })
            }

            // dots: each drops in with a pop; thrown-away ones fall out of the dial
            Repeater {
                model: 16

                delegate: Rectangle {
                    required property int index
                    readonly property int n: Math.min(root.ctx.password.length, 16)
                    readonly property int skip: Math.max(0, root.ctx.password.length - 16)
                    readonly property real t: root.now - (root.born[index + skip] ?? root.now)
                    readonly property real p: root.pop(t)
                    readonly property real gap: 23 * root.u

                    visible: index < n
                    x: (index - (root.rowN - 1) / 2) * gap - width / 2
                    y: 50 * root.u - height / 2 - 16 * root.u * Math.exp(-t / 60)
                    width: 13 * root.u
                    height: width
                    radius: width / 2
                    scale: p
                    color: root.mix(Look.strong, root.accent, Math.exp(-t / 260))
                }
            }

            Repeater {
                model: 16

                delegate: Rectangle {
                    required property int index
                    readonly property real e: root.clamp01((root.now - root.lostAt) / 420)
                    readonly property real gap: 23 * root.u

                    visible: index < root.lostN && e < 1
                    x: (index - (root.lostN - 1) / 2) * gap - width / 2 + (index - (root.lostN - 1) / 2) * 8 * e
                    y: 50 * root.u - height / 2 + 46 * root.u * e * e
                    width: 13 * root.u
                    height: width
                    radius: width / 2
                    opacity: 1 - e
                    color: root.lostRed ? root.danger : Look.dim
                }
            }

            Item {
                y: 104 * root.u

                Name {
                    x: -width / 2
                    y: -height / 2
                    visible: root.ctx.failed && !root.checking
                    text: root.ctx.status.startsWith("Authentication error") ? root.ctx.status : "Wrong password"
                    color: root.danger
                    font.pixelSize: Math.round(19 * root.u)
                }

                Mono {
                    x: -width / 2
                    y: -height / 2
                    visible: !(root.ctx.failed && !root.checking)
                    text: root.ctx.unlocking ? "welcome back"
                        : root.checking ? "checking …"
                        : root.ctx.attempts > 0 ? `${root.ctx.attempts} failed attempt${root.ctx.attempts > 1 ? "s" : ""}`
                        : root.ctx.password === "" ? "type to unlock" : "↵ to unlock"
                    color: root.checking || root.ctx.unlocking ? root.accent : root.ctx.attempts > 0 && root.ctx.password === "" ? Qt.alpha(root.danger, 0.85) : Look.dim
                    font.pixelSize: Math.round(15 * root.u)
                }
            }

            Hint {
                x: -width / 2
                y: 142 * root.u - height / 2
                visible: root.layout !== ""
                key: root.layout
                label: "layout"
            }
        }

        // a guarded power action: the seconds left instead of the time
        Column {
            anchors.centerIn: parent
            spacing: 4
            opacity: root.cdF
            visible: opacity > 0.01

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4

                Name {
                    id: cdNum

                    text: (Math.ceil(root.cdLeft / 100) / 10).toFixed(1)
                    color: Look.strong
                    font.pixelSize: Math.round(80 * root.u)
                    font.weight: 700
                    font.features: ({ tnum: 1 })
                }

                Name {
                    anchors.baseline: cdNum.baseline
                    text: "s"
                    color: Look.soft
                    font.pixelSize: 22
                }
            }

            Name {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.cdMoon?.doing ?? ""
                color: root.danger
                font.pixelSize: 19
            }

            Mono {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Esc or typing stops it"
                color: Look.soft
            }
        }
    }

    // everything that rides the orbit
    Repeater {
        id: moonRep

        model: root.moons

        delegate: Item {
            id: moon

            required property var modelData
            required property int index
            readonly property string mid: modelData.id
            readonly property var info: Object.assign({}, modelData, root.live[mid] ?? {})
            readonly property bool hot: root.hover === mid
            readonly property bool counting: root.cd === mid
            readonly property bool power: modelData.power ?? false
            readonly property color tone: modelData.guarded ? root.danger : root.accent

            // springs
            property real g: 0
            property real gV: 0
            property real swing: -46
            property real swingV: 0
            property real h: 0
            property real hV: 0
            property real pulse: 0

            function advance(dt, t) {
                // they leave the dial one after another and swing out onto the orbit
                const go = t > 140 + 55 * modelData.order ? 1 : 0;
                let m = root.spring(moon, "g", go, 2.2, 0.62, dt);
                m |= root.spring(moon, "swing", go ? 0 : -46, 1.8, 0.6, dt);
                m |= root.spring(moon, "h", hot || counting ? 1 : 0, 3.2, 0.45, dt);
                pulse = counting ? 0.5 - 0.5 * Math.cos((t - root.cdStart) / 1000 * 2 * Math.PI * 1.5) : 0;
                return m;
            }

            readonly property real a: (info.a + swing + root.wob - 30 * (1 - root.show)) * Math.PI / 180
            readonly property real r: (root.dialR + (root.orbitR - root.dialR) * g + 12 * root.u * h) * (1 + 0.35 * root.exitE)
            readonly property real grow: mid === "key" ? 0.22 * root.ready : 0.3 * h
            readonly property real size: modelData.size * root.u * (1 + grow)
            readonly property real lit: power ? root.clamp01(h * 1.4) : mid === "key" ? root.clamp01(root.ready) : 0

            x: root.cx + r * Math.cos(a)
            y: root.cy + r * Math.sin(a)
            visible: !info.hidden
            opacity: root.clamp01(g * 1.8)

            // a soft halo while hovered, counting or ready
            Rectangle {
                x: -width / 2
                y: -height / 2
                width: moon.size + 16
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 6
                border.color: Qt.alpha(moon.mid === "key" ? root.accent : moon.tone, 0.2 * moon.lit + 0.3 * moon.pulse)
            }

            Rectangle {
                id: body

                x: -width / 2
                y: -height / 2
                width: moon.size
                height: width
                radius: width / 2
                color: moon.mid === "avatar" ? root.accent
                    : moon.power ? root.mix(Qt.alpha(Base16.base01, 0.96), moon.tone, moon.lit * (0.85 + 0.15 * moon.pulse))
                    : moon.mid === "key" ? root.mix(Qt.alpha(Base16.base01, 0.96), root.accent, moon.lit)
                    : Qt.alpha(Base16.base01, 0.96)
                border.width: moon.mid === "key" && root.caps > 0.02 ? 2.5 : moon.info.tone ? 1.5 : 1.2
                border.color: moon.mid === "key" ? root.mix(root.mix(Look.line, root.accent, moon.lit), root.warn, root.clamp01(root.caps))
                    : moon.info.tone ? Qt.alpha(moon.info.tone, 0.7)
                    : root.mix(Look.hairline, moon.tone, moon.lit)

                ClippingRectangle {
                    anchors {
                        fill: parent
                        margins: 4
                    }
                    visible: moon.mid === "avatar"
                    radius: width / 2
                    color: Base16.base02

                    Image {
                        anchors.fill: parent
                        source: moon.mid === "avatar" ? "avatar.png" : ""
                        sourceSize: Qt.size(320, 320)
                        fillMode: Image.PreserveAspectCrop
                        mipmap: true
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: moon.mid !== "avatar"
                    text: moon.mid === "key" ? (root.ctx.unlocking ? "\u{F033F}" : root.ready > 0.5 ? "\u{F0054}" : root.ctx.capsLock ? "\u{F0632}" : "\u{F033E}") : moon.info.glyph ?? ""
                    color: moon.lit > 0.5 ? Theme.onAccent : moon.info.tone ?? (moon.mid === "key" && root.ctx.capsLock ? root.warn : Base16.base05)
                    font.family: Theme.iconFamily
                    font.pixelSize: Math.round(moon.size * 0.44)
                }

                // the unread count rides on the bell
                Rectangle {
                    visible: moon.mid === "bell" && root.unread > 0
                    x: parent.width - width * 0.75
                    y: -height * 0.25
                    width: Math.max(height, badge.implicitWidth + 10)
                    height: 22 * root.u
                    radius: height / 2
                    color: moon.info.tone ?? root.accent

                    Mono {
                        id: badge

                        anchors.centerIn: parent
                        text: root.unread > 99 ? "99+" : root.unread
                        color: Theme.onAccent
                        font.pixelSize: Math.round(12 * root.u)
                        font.weight: Font.Bold
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: moon.power || moon.mid === "key" ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onContainsMouseChanged: root.setHover(moon.mid, containsMouse)
                    onClicked: moon.mid === "key" ? root.submitNow() : root.act(moon.mid)
                }
            }

            // the greeting sits across the orbit, so it gets a plate the ring and the countdown pass under
            Rectangle {
                visible: moon.mid === "avatar"
                x: lbl.x - 16 * root.u
                y: lbl.y - 5 * root.u
                width: lbl.width + 32 * root.u
                height: lbl.height + 10 * root.u
                radius: height / 2
                color: Qt.alpha(Base16.base01, 0.95)
                border.color: Look.hairline
            }

            // the label, pushed out away from the dial (the avatar's goes underneath)
            Column {
                id: lbl

                readonly property real la: moon.mid === "avatar" ? Math.PI / 2 : moon.a
                readonly property real reach: moon.size / 2 + 18 * root.u
                readonly property real px: reach * Math.cos(la)
                readonly property real py: reach * Math.sin(la)

                visible: moon.mid !== "key"
                x: px - width / 2 + width / 2 * Math.cos(la)
                y: py - height / 2 + height / 2 * Math.sin(la)
                spacing: 2

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: moon.mid === "avatar" ? `Hello, ${Quickshell.env("USER")}` : moon.info.label ?? ""
                    color: moon.mid === "avatar" || moon.lit > 0.5 ? Look.strong : moon.power ? Look.soft : Base16.base05
                    font.pixelSize: Math.round((moon.mid === "avatar" ? 22 : moon.power ? 15 + 2 * moon.h : 15) * root.u)
                    font.weight: moon.mid === "avatar" ? 640 : 560
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: moon.power && moon.h > 0.3
                    opacity: root.clamp01(moon.h * 1.5 - 0.3)
                    text: moon.counting ? "again: now" : moon.modelData.guarded ? "asks 3 s" : "click"
                    font.pixelSize: Math.round(12 * root.u)
                }
            }
        }
    }

    // caps lock: a chip that springs out of the key along the horizon
    Rectangle {
        readonly property real keyEdge: root.cx + root.orbitR + 50 * root.u

        x: keyEdge + 20 * root.u * root.caps
        y: root.cy + 50 * root.u - height / 2
        width: capsRow.implicitWidth + 28
        height: 36
        radius: 18
        scale: root.clamp01(root.caps * 1.2) * (0.7 + 0.3 * root.caps)
        transformOrigin: Item.Left
        visible: root.caps > 0.02
        opacity: root.clamp01(root.caps * 1.5) * (1 - root.exitE)
        color: Qt.tint(Base16.base01, Qt.alpha(root.warn, 0.18))
        border.color: root.warn

        Row {
            id: capsRow

            anchors.centerIn: parent
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0632}"
                color: root.warn
                font.family: Theme.iconFamily
                font.pixelSize: 18
            }

            Name {
                anchors.verticalCenter: parent.verticalCenter
                text: "Caps Lock is on"
                color: Look.strong
                font.pixelSize: 15
            }
        }
    }
}
