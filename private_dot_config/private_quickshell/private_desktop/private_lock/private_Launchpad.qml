import QtQuick
import QtQuick.Effects
import Quickshell
import qs.bar
import qs.theme
import "../launcher/styles/launchpad"

// The launcher's look: the clock where the query goes, the password as a dock that fills with key tiles,
// the launcher's grid ghosted over the screen and rippling, the Day Board's zones at the ends of the ultrawide
// (under the dock on the laptop) and three power tiles at the foot.
Item {
    id: root

    required property var ctx
    readonly property bool big: width >= 3400 && height >= 1300
    readonly property real k: big ? 1 : 0.68
    readonly property real q: big ? 300 : 200
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Theme.light ? Base16.subtext1 : Base16.subtext0
    readonly property color acc: Theme.accClock
    readonly property color alarm: Base16.base08
    // yellow is too pale on light themes
    readonly property color warn: Theme.light ? Base16.base09 : Base16.base0A
    readonly property color good: Base16.base0B
    readonly property color tone: ctx.unlocking ? good : ctx.failed ? alarm : ctx.capsLock ? warn : acc
    readonly property var player: Sys.player
    readonly property var actions: [
        { name: "suspend", text: "Suspend", glyph: 0xF0594, tone: Base16.base0D, detail: "to memory" },
        { name: "reboot", text: "Reboot", glyph: 0xF0709, tone: Base16.base09, detail: "waits 3 s", guarded: true },
        { name: "shutdown", text: "Shut down", glyph: 0xF0425, tone: Base16.base08, detail: "waits 3 s", guarded: true }
    ]
    readonly property real pad: 20 * k
    readonly property real wellS: keyS
    readonly property real head: 50 * k
    readonly property real zoneW: big ? 760 : 600
    readonly property real zoneH: big ? 360 : 236
    readonly property real tw: 200 * k
    readonly property real tg: 24 * k
    readonly property real push: 18 * k
    // the dock and its key tiles
    readonly property real keyS: big ? 120 : 76
    readonly property real gapK: 18 * k
    readonly property real pitchK: keyS + gapK
    readonly property real sepW: 34 * k
    readonly property int minSlots: 6
    readonly property real leadW: big ? 104 : 72
    readonly property int maxKeys: big ? 12 : 10
    readonly property real cell: big ? 92 : 64
    // star, heart, rocket, leaf, flash, cloud, fire, coffee, palette, music, flower, moon
    readonly property var glyphs: [0xF04CE, 0xF02D1, 0xF0463, 0xF032A, 0xF0241, 0xF015F, 0xF0238, 0xF0176, 0xF03D8, 0xF075A, 0xF024A, 0xF0594]
    property int seed: Math.floor(Math.random() * 8)
    // the caret slot and the colon share one breath
    property real blink: 1

    property bool checking: false
    // the dots of a wrong password, falling away
    property int ghosts: 0
    property int lastLength: 0
    property int typed: 0
    property int hover: -1
    property int mediaHover: -1
    property int armed: -1
    // the countdown, 1 down to 0 over three seconds
    property real remain: 1
    property date now: clock.date
    property date since: new Date()

    function px(size) {
        return Math.max(13, Math.round(size * k));
    }

    // whole minutes on both sides, so "since 13:41" at 13:54 reads 13 min
    function span(from, to) {
        const m = Math.max(0, Math.floor(to / 60000) - Math.floor(from / 60000));
        return m < 1 ? "just now" : m < 60 ? `${m} min` : `${Math.floor(m / 60)} h ${m % 60} min`;
    }

    function submit() {
        if (ctx.password === "" || checking || ctx.unlocking) return;
        checking = true;
        ctx.submit();
    }

    function cancel() {
        armed = -1;
        drain.stop();
        remain = 1;
    }

    function fire(i) {
        cancel();
        Power.run(actions[i].name);
    }

    // suspend goes at once; reboot and shut down count down, a second click goes now
    function activate(i) {
        if (armed >= 0 && armed !== i) cancel();
        if (!actions[i].guarded || armed === i) {
            fire(i);
            return;
        }
        armed = i;
        remain = 1;
        drain.restart();
    }

    // the lock leaves within lock.qml's 280 ms: a short beat in green, then the fade
    opacity: ctx.unlocking ? 0 : 1

    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { duration: 200; easing.type: Easing.InOutQuad }
        }
    }

    Component.onCompleted: input.forceActiveFocus()

    ListModel {
        id: keys
    }

    // three ripples take turns, so fast typing does not cut the last one short
    property int nextRipple: 0

    function ripple(x, y, color, amp, reach, duration) {
        const r = [rip1, rip2, rip3][nextRipple];
        const a = [a1, a2, a3][nextRipple];
        nextRipple = (nextRipple + 1) % 3;
        a.stop();
        r.x = x;
        r.y = y;
        r.color = color;
        r.amp = amp;
        r.reach = reach;
        a.duration = duration;
        a.to = reach;
        a.start();
    }

    function keyRipple() {
        const p = area.mapToItem(root, (band.caret - 1) * pitchK + keyS / 2, keyS / 2);
        ripple(p.x, p.y, tone, 0.8, big ? 1500 : 900, 900);
    }

    QtObject { id: rip1; property real x; property real y; property real r: 0; property real amp: 0; property real reach: 1; property color color }
    QtObject { id: rip2; property real x; property real y; property real r: 0; property real amp: 0; property real reach: 1; property color color }
    QtObject { id: rip3; property real x; property real y; property real r: 0; property real amp: 0; property real reach: 1; property color color }
    NumberAnimation { id: a1; target: rip1; property: "r"; from: 0; easing.type: Easing.OutQuad }
    NumberAnimation { id: a2; target: rip2; property: "r"; from: 0; easing.type: Easing.OutQuad }
    NumberAnimation { id: a3; target: rip3; property: "r"; from: 0; easing.type: Easing.OutQuad }

    // idle life: a whole ring from the dock, first after the reveal has settled, then every 8 s
    SequentialAnimation {
        running: !root.ctx.unlocking
        loops: Animation.Infinite

        PauseAnimation { duration: 5000 }
        ScriptAction { script: root.ripple(root.width / 2, lattice.cy, root.acc, 0.16, root.big ? 2600 : 1500, 3400) }
        PauseAnimation { duration: 3000 }
    }

    SequentialAnimation on blink {
        loops: Animation.Infinite

        NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutSine }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    NumberAnimation {
        id: drain

        target: root
        property: "remain"
        from: 1
        to: 0
        duration: 3000
        onFinished: if (root.armed >= 0 && root.remain <= 0.001) root.fire(root.armed)
    }

    Connections {
        target: root.ctx

        function onPasswordChanged() {
            const n = root.ctx.password.length;
            while (keys.count < n) keys.append({ k: 0 });
            if (keys.count > n) keys.remove(n, keys.count - n);
            // backspace only pulls the tiles back; a new key also kicks the dock and sends a ripple
            if (n > root.typed) {
                kickAnim.restart();
                root.keyRipple();
            }
            root.typed = n;
            if (n > 0) {
                root.lastLength = n;
                root.checking = false;
            }
        }
        function onAttemptsChanged() {
            root.checking = false;
            root.ghosts = root.lastLength;
            shake.restart();
            fall.restart();
            root.ripple(root.width / 2, lattice.cy, root.alarm, 1, root.big ? 2600 : 1600, 1300);
        }
        function onFailedChanged() {
            if (root.ctx.failed) root.checking = false;
        }
        function onUnlockingChanged() {
            root.checking = false;
            if (root.ctx.unlocking) root.ripple(root.width / 2, lattice.cy, root.good, 1, root.big ? 2000 : 1200, 300);
        }
    }

    // a ghost row lives as long as its fall
    SequentialAnimation {
        id: fall

        PauseAnimation { duration: 900 }
        ScriptAction { script: root.ghosts = 0 }
    }

    Image {
        id: wallpaper

        // larger than the screen, so the blur does not darken the edges
        anchors.fill: parent
        anchors.margins: -96
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    // the desktop goes soft and dark behind the lock, as behind the launcher
    Item {
        id: backdrop

        property real intro: 0

        anchors.fill: parent
        opacity: Math.min(1, intro * 1.4)

        NumberAnimation on intro {
            from: 0
            to: 1
            duration: 460
            easing.type: Easing.OutCubic
        }

        MultiEffect {
            anchors.fill: parent
            anchors.margins: -96
            source: wallpaper
            blurEnabled: true
            blurMax: 64
            blur: backdrop.intro
            brightness: -0.04
            saturation: 0.1
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base00, 0.72) : Qt.alpha(Theme.crust, 0.62)
            opacity: backdrop.intro
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.cancel();
                input.forceActiveFocus();
            }
        }
    }

    Item {
        id: stage

        anchors.fill: parent
        transform: Scale {
            origin.x: stage.width / 2
            origin.y: stage.height * 0.45
            xScale: root.ctx.unlocking ? 1.045 : 1
            yScale: xScale

            Behavior on xScale {
                NumberAnimation { duration: 270; easing.type: Easing.InOutCubic }
            }
        }

        // the launcher's app grid, ghosted over the whole screen; it unfolds from the dock and every key,
        // failure or unlock sends a ripple through it
        Item {
            id: lattice

            readonly property real pitch: root.cell * 1.34
            readonly property real cx: width / 2
            readonly property real cy: band.y + root.head + root.pad + root.keyS / 2
            property real reveal: 0

            anchors.fill: parent

            NumberAnimation on reveal {
                from: 0
                to: 3600
                duration: 1100
                easing.type: Easing.OutCubic
            }

            // one quad: the cells, the unfolding front and three ripples are drawn in shaders/launchpad-grid.frag
            ShaderEffect {
                readonly property real pitch: lattice.pitch
                readonly property real cell: root.cell
                readonly property real reveal: lattice.reveal
                readonly property real lit: lattice.reveal >= 3600 ? 0 : 0.6
                readonly property real spread: root.cell * 2.4
                readonly property real fill: Theme.light ? 0.035 : 0.022
                readonly property real line: Theme.light ? 0.09 : 0.06
                readonly property size size: Qt.size(width, height)
                readonly property point center: Qt.point(lattice.cx, lattice.cy)
                readonly property vector4d r1: Qt.vector4d(rip1.x, rip1.y, rip1.r, rip1.amp)
                readonly property vector4d r2: Qt.vector4d(rip2.x, rip2.y, rip2.r, rip2.amp)
                readonly property vector4d r3: Qt.vector4d(rip3.x, rip3.y, rip3.r, rip3.amp)
                readonly property vector4d reach: Qt.vector4d(rip1.reach, rip2.reach, rip3.reach, 0)
                readonly property color c1: rip1.color
                readonly property color c2: rip2.color
                readonly property color c3: rip3.color
                readonly property color ink: Theme.fg
                readonly property color accent: root.acc
                // the dock with its label and status line, and the power tiles
                readonly property vector4d hole1: Qt.vector4d(band.x - root.pad, band.y - root.pad, band.width + 2 * root.pad, (root.big ? status.y + status.height : lapZones.y + lapZones.height) - band.y + root.pad)
                readonly property vector4d hole2: Qt.vector4d(power.x - root.pad, power.y - root.pad, power.width + 2 * root.pad, power.height + 2 * root.pad)
                // the 49" zones; the shader mirrors this one for the right zone
                readonly property vector4d hole3: root.big ? Qt.vector4d(width / 2 - 1130 - root.zoneW - root.pad, band.y + band.height - root.head - root.zoneH - root.pad, root.zoneW + 2 * root.pad, root.head + root.zoneH + 2 * root.pad) : Qt.vector4d(-1e5, -1e5, 0, 0)

                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("shaders/launchpad-grid.frag.qsb")
            }
        }
        // the haze behind the clock breathes very slowly
        RectangularShadow {
            id: haze

            property real breath: 0
            property real intro: 0

            anchors.horizontalCenter: header.horizontalCenter
            y: header.y + header.height * 0.2
            width: root.q * 3.2
            height: root.q * 0.9
            radius: height / 2
            blur: 180 * root.k
            spread: 0
            color: Qt.alpha(root.tone, Theme.light ? 0.14 : 0.2)
            opacity: intro * (0.75 + 0.25 * breath)

            Behavior on color {
                ColorAnimation { duration: 300 }
            }

            NumberAnimation on intro {
                from: 0
                to: 1
                duration: 900
                easing.type: Easing.OutCubic
            }

            SequentialAnimation on breath {
                loops: Animation.Infinite

                NumberAnimation { to: 1; duration: 3200; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 3200; easing.type: Easing.InOutSine }
            }
        }

        Item {
            id: header

            property real intro: 0

            y: root.big ? 150 : 56
            width: parent.width
            height: root.q * 1.2
            opacity: intro
            transform: Translate { y: -14 * (1 - header.intro) }

            SequentialAnimation on intro {
                PauseAnimation { duration: 120 }
                NumberAnimation { to: 1; duration: 300; easing.type: Easing.OutCubic }
            }

            Row {
                id: time

                anchors.centerIn: parent

                Digits {
                    text: Qt.formatTime(root.now, "hh")
                }

                Text {
                    id: colon

                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -root.q * 0.05
                    text: ":"
                    color: root.tone
                    opacity: 0.35 + 0.65 * root.blink
                    font.family: Theme.fontFamily
                    font.pixelSize: root.q
                    font.weight: Font.Thin
                }

                Digits {
                    text: Qt.formatTime(root.now, "mm")
                }
            }

            Column {
                id: meta

                anchors {
                    left: time.right
                    leftMargin: root.q * 0.3
                    verticalCenter: time.verticalCenter
                }
                spacing: 10 * root.k

                Row {
                    spacing: root.q * 0.06

                    Txt {
                        text: "locked"
                        font.pixelSize: root.px(26)
                        font.weight: Font.Normal
                        color: Theme.fgDim
                    }

                    Txt {
                        text: root.span(root.since, root.now)
                        font.pixelSize: root.px(26)
                        font.weight: Font.Medium
                    }
                }

                Txt {
                    text: `since ${Qt.formatTime(root.since, "hh:mm")}`
                    font.pixelSize: root.px(20)
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }
            }
        }

        Txt {
            id: dateLine

            anchors.horizontalCenter: parent.horizontalCenter
            y: header.y + header.height + 4 * root.k
            opacity: header.intro
            text: Qt.locale("en_GB").toString(root.now, "dddd, d MMMM")
            font.pixelSize: root.px(34)
            font.weight: Font.Light
            color: root.soft
        }

        // the password is a dock: the avatar, a row of key tiles that fills as you type, the go tile
        Item {
            id: band

            readonly property int count: root.ctx.password.length
            // one slot is always free: the caret, where the next key lands
            readonly property int caret: Math.min(count, root.maxKeys - 1)
            // the dock keeps its width while a wrong password falls out of it
            readonly property int slots: Math.max(root.minSlots, caret + 1, Math.min(root.ghosts + 1, root.maxKeys))
            // keys that slid out on the left; only their number is shown, as "+N"
            readonly property int hidden: Math.max(0, Math.max(count, root.ghosts) - (root.maxKeys - 1))
            property real lead: hidden > 0 ? root.leadW : 0

            Behavior on lead {
                NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
            }
            property real intro: 0
            property real jolt: 0
            property real kick: 0
            property real grow: count > 0 || root.checking ? 1 : 0

            x: (parent.width - width) / 2 + jolt
            y: root.big ? 650 : 408
            width: shelf.width
            height: root.head + shelf.height

            Behavior on grow {
                NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            }

            SequentialAnimation on intro {
                PauseAnimation { duration: 140 }
                NumberAnimation { to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            }

            SequentialAnimation {
                id: shake

                NumberAnimation { target: band; property: "jolt"; to: -30 * root.k; duration: 50 }
                NumberAnimation { target: band; property: "jolt"; to: 24 * root.k; duration: 70 }
                NumberAnimation { target: band; property: "jolt"; to: -16 * root.k; duration: 70 }
                NumberAnimation { target: band; property: "jolt"; to: 8 * root.k; duration: 60 }
                NumberAnimation { target: band; property: "jolt"; to: 0; duration: 60 }
            }

            NumberAnimation {
                id: kickAnim

                target: band
                property: "kick"
                from: 1
                to: 0
                duration: 420
                easing.type: Easing.OutCubic
            }

            Section {
                width: parent.width
                delay: 200
                title: `Hello, ${Quickshell.env("USER") ?? ""}`
                note: Sys.netDevice ? "this session is locked" : "locked, offline"
                hot: root.ctx.failed
            }

            // cast by the dock's bottom only, as under the launcher's dock
            RectangularShadow {
                x: shelf.x
                y: shelf.y + shelf.height - 2 * shelf.radius
                width: shelf.width
                height: 2 * shelf.radius
                radius: shelf.radius
                offset.y: 24 * root.k
                blur: 70 * root.k
                spread: -10 * root.k
                opacity: band.intro
                color: Qt.alpha(Theme.crust, Theme.light ? 0.25 : 0.5)
            }

            // the dock glows in the current tone while it holds keys, brighter on each key
            RectangularShadow {
                anchors.fill: shelf
                radius: shelf.radius
                blur: 46 * root.k
                spread: 0
                color: Qt.alpha(root.tone, 0.6)
                opacity: Math.min(1, band.intro) * (0.22 * band.grow + 0.55 * band.kick)
                visible: opacity > 0.01
            }

            Rectangle {
                id: shelf

                y: root.head + 50 * root.k * (1 - band.intro)
                width: 2 * root.pad + 2 * root.keyS + 2 * root.sepW + band.lead + area.width
                height: root.keyS + 2 * root.pad
                radius: height * 0.36
                opacity: Math.min(1, band.intro)
                scale: 0.72 + 0.28 * band.intro
                color: Theme.light ? Qt.alpha(Base16.base00, 0.82) : Qt.alpha(Base16.mantle, 0.72)
                border.width: 1.5 + 1.5 * band.kick
                border.color: Qt.alpha(root.tone, 0.16 + 0.34 * band.grow + 0.4 * band.kick)

                Well {
                    id: avatar

                    x: root.pad
                    delay: 300
                    radius: width * 0.28

                    Image {
                        anchors.fill: parent
                        anchors.margins: 5 * root.k
                        source: "avatar.png"
                        sourceSize: Qt.size(320, 320)
                        fillMode: Image.PreserveAspectCrop
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: avatarMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1
                        }
                    }

                    Rectangle {
                        id: avatarMask

                        width: avatar.width - 10 * root.k
                        height: width
                        radius: avatar.radius - 4 * root.k
                        visible: false
                        layer.enabled: true
                    }

                    // unread notifications as an app badge: a number, never what they say
                    Badge {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: -12 * root.k
                        show: root.ctx.unread > 0 && avatar.intro >= 1
                        text: root.ctx.unread > 99 ? "99+" : root.ctx.unread
                        tint: Base16.base08
                    }
                }

                Rectangle {
                    x: root.pad + root.keyS + root.sepW / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1.5
                    height: root.keyS * 0.6
                    color: Qt.alpha(Theme.fg, 0.16)
                }

                // how many keys scrolled out on the left: springs in, ticks with every key, never the characters
                Rectangle {
                    id: more

                    property real tick: 0
                    property int shown: band.hidden

                    x: root.pad + root.keyS + root.sepW + (band.lead - root.gapK - width) / 2
                    // above the tiles that slide back in under it
                    z: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(height * 1.5, moreText.implicitWidth + height * 0.7)
                    height: root.keyS * 0.44
                    radius: height / 2
                    color: Qt.alpha(root.tone, Theme.light ? 0.14 : 0.18)
                    border.width: 1.5
                    border.color: Qt.alpha(root.tone, 0.55)
                    property real pop: band.hidden > 0 ? 1 : 0

                    scale: pop * (1 + 0.22 * tick)
                    visible: pop > 0.01

                    Behavior on pop {
                        NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                    }

                    // keep the last number while the badge springs out
                    onShownChanged: if (shown > 0) {
                        moreText.text = "+" + shown;
                        tickAnim.restart();
                    }

                    NumberAnimation {
                        id: tickAnim

                        target: more
                        property: "tick"
                        from: 1
                        to: 0
                        duration: 300
                        easing.type: Easing.OutCubic
                    }

                    Txt {
                        id: moreText

                        anchors.centerIn: parent
                        font.pixelSize: root.px(22)
                        font.weight: Font.Bold
                        color: Theme.light ? Qt.darker(root.tone, 1.25) : Qt.lighter(root.tone, 1.15)
                    }
                }

                Item {
                    id: area

                    x: root.pad + root.keyS + root.sepW + band.lead
                    y: root.pad
                    width: band.slots * root.pitchK - root.gapK
                    height: root.keyS

                    // the go tile rides on this, so it never leaves the dock while it springs
                    Behavior on width {
                        NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                    }

                    // empty slots; the one at the caret breathes in the tone
                    Repeater {
                        model: band.slots

                        delegate: Rectangle {
                            id: slot

                            required property int index
                            readonly property bool caret: index === band.caret && !root.ctx.unlocking && !root.checking
                            property real intro: 0

                            x: index * root.pitchK
                            width: root.keyS
                            height: root.keyS
                            radius: width * 0.28
                            visible: index >= band.caret
                            opacity: intro
                            scale: (0.5 + 0.5 * intro) * (caret ? 0.9 + 0.06 * root.blink : 0.84)
                            color: caret ? Qt.alpha(root.tone, 0.08 + 0.08 * root.blink) : Qt.alpha(Theme.fg, Theme.light ? 0.05 : 0.04)
                            border.width: caret ? 2 : 1
                            border.color: caret ? Qt.alpha(root.tone, 0.35 + 0.5 * root.blink) : Qt.alpha(Theme.fg, 0.1)

                            SequentialAnimation on intro {
                                PauseAnimation { duration: band.intro < 1 ? 360 + slot.index * 45 : 0 }
                                NumberAnimation { to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2 }
                            }
                        }
                    }

                    // the typed tiles sit on one strip that scrolls as a whole, so fast typing never piles them up
                    Item {
                        id: strip

                        x: -Math.max(0, band.count - (root.maxKeys - 1)) * root.pitchK

                        Behavior on x {
                            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                        }

                        Repeater {
                            // a counted model, so a key adds or drops one tile instead of rebuilding them all
                            model: keys

                            delegate: KeyTile {
                                count: band.count
                            }
                        }
                    }

                    Repeater {
                        model: root.ghosts

                        delegate: KeyTile {
                            count: root.ghosts
                            falling: true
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
                        onAccepted: root.submit()
                        Keys.onPressed: event => {
                            root.ctx.checkCapsLock(event);
                            if (root.armed >= 0) root.cancel();
                            if (event.key === Qt.Key_Escape) {
                                root.ctx.password = "";
                                event.accepted = true;
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: input.forceActiveFocus()
                    }
                }

                Rectangle {
                    x: area.x + area.width + root.sepW / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1.5
                    height: root.keyS * 0.6
                    color: Qt.alpha(Theme.fg, 0.16)
                }

                Well {
                    id: go

                    readonly property bool ready: band.count > 0 || root.checking || root.ctx.unlocking
                    property real pop: ready ? 1 : 0

                    x: area.x + area.width + root.sepW
                    delay: 420
                    radius: width * 0.28
                    scale: (0.6 + 0.4 * intro) * (1 + 0.08 * pop + (goMouse.containsMouse ? 0.05 : 0))
                    color: ready ? root.tone : Qt.alpha(Theme.fg, Theme.light ? 0.07 : 0.09)

                    Behavior on pop {
                        NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
                    }

                    Behavior on color {
                        ColorAnimation { duration: 180 }
                    }

                    Glyph {
                        anchors.centerIn: parent
                        text: String.fromCodePoint(root.ctx.unlocking ? 0xF012C : 0xF0054)
                        size: root.keyS * 0.42
                        color: go.ready ? Theme.onAccent : root.acc
                        scale: 1 + 0.15 * go.pop
                    }

                    // the keyboard layout and caps lock ride on the go tile like app badges
                    Badge {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: -12 * root.k
                        show: root.ctx.layout !== "" && go.intro >= 1
                        text: root.ctx.layoutCode.toUpperCase()
                        tint: Base16.base02
                        ink: Theme.fg
                    }

                    Badge {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: -12 * root.k
                        show: root.ctx.capsLock
                        text: "⇪"
                        tint: root.warn
                    }

                    MouseArea {
                        id: goMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.submit()
                    }
                }
            }
        }
        // what the field is doing, in one line under the card
        Item {
            id: status

            readonly property string mode: root.ctx.unlocking ? "open" : root.checking ? "check" : root.ctx.failed ? "fail" : root.ctx.capsLock ? "caps" : "idle"
            property real intro: 0

            anchors.horizontalCenter: parent.horizontalCenter
            y: band.y + band.height + 26 * root.k
            width: line.width
            height: root.px(22) * 1.8
            opacity: intro

            onModeChanged: change.restart()

            SequentialAnimation on intro {
                PauseAnimation { duration: 480 }
                NumberAnimation { to: 1; duration: 300 }
            }

            ParallelAnimation {
                id: change

                NumberAnimation { target: line; property: "scale"; from: 0.82; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2 }
                NumberAnimation { target: line; property: "opacity"; from: 0.2; to: 1; duration: 220 }
            }

            Row {
                id: line

                anchors.centerIn: parent
                spacing: root.px(22) * 0.6

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: status.mode !== "idle"
                    text: String.fromCodePoint(({ open: 0xF012C, check: 0xF0150, fail: 0xF0028, caps: 0xF0632 })[status.mode] ?? 0xF0054)
                    size: root.px(24)
                    color: ({ open: root.good, check: root.soft, fail: root.alarm, caps: root.warn })[status.mode] ?? root.soft
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: status.mode !== "idle"
                    text: ({
                        open: "Welcome back",
                        check: "Checking",
                        // PAM's own words when it is not a plain wrong password
                        fail: root.ctx.status.startsWith("Authentication error") ? root.ctx.status : "Wrong password",
                        caps: "Caps Lock is on"
                    })[status.mode] ?? ""
                    font.pixelSize: root.px(22)
                    font.weight: Font.DemiBold
                    color: ({ open: root.good, fail: root.alarm, caps: root.warn })[status.mode] ?? Theme.fg
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: status.mode === "fail" && root.ctx.attempts > 0
                    text: root.ctx.attempts === 1 ? "· 1 failed attempt" : `· ${root.ctx.attempts} failed attempts`
                    font.pixelSize: root.px(22)
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }

                Kbd {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: status.mode === "idle" || status.mode === "fail" || status.mode === "caps"
                    key: "↵"
                    label: "unlock"
                    size: root.px(17)
                }

                Kbd {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: status.mode === "idle"
                    key: "Esc"
                    label: "clear"
                    size: root.px(17)
                }
            }
        }

        Zone {
            visible: root.big
            x: parent.width / 2 - 1130 - width
            y: band.y + band.height - height
            from: -1
            title: "This machine"
            note: "no content on the lock"
            body: machine
        }

        Zone {
            visible: root.big
            x: parent.width / 2 + 1130
            y: band.y + band.height - height
            from: 1
            title: "Playing"
            note: root.player?.identity ?? "no player"
            body: media
        }

        // the laptop has no room at the ends, so the zones sit under the card
        Row {
            id: lapZones

            visible: !root.big
            x: (parent.width - width) / 2
            y: status.y + status.height + 24 * root.k
            spacing: 60 * root.k

            Zone {
                from: -1
                title: "This machine"
                note: "no content on the lock"
                body: machine
            }

            Zone {
                from: 1
                title: "Playing"
                note: root.player?.identity ?? "no player"
                body: media
            }
        }

        // three of the power menu's tiles at the foot
        Item {
            id: power

            x: (parent.width - width) / 2
            y: parent.height - height - (root.big ? 110 : 44)
            width: 3 * root.tw + 2 * root.tg
            height: root.head + root.tw

            Section {
                width: parent.width
                delay: 340
                title: "Power"
                note: root.armed >= 0 ? "click again for now" : "the session stays locked"
                hot: root.armed >= 0
            }

            Repeater {
                model: root.actions

                delegate: Tile {}
            }
        }
    }

    Component {
        id: machine

        Item {
            Row {
                x: 26 * root.k
                y: 18 * root.k
                spacing: 14 * root.k

                Text {
                    id: count

                    text: root.ctx.unread
                    color: root.ctx.unread > 0 ? root.ink : root.soft
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(96)
                    font.weight: Font.Thin
                }

                Column {
                    anchors.verticalCenter: count.verticalCenter

                    Txt {
                        text: root.ctx.unread === 1 ? "notification" : "notifications"
                        font.pixelSize: root.px(26)
                        font.weight: Font.Light
                        color: root.ink
                    }

                    Txt {
                        text: root.ctx.unread > 0 ? "waiting, unread" : "nothing new"
                        font.pixelSize: root.px(16)
                        font.weight: Font.Normal
                        color: root.soft
                    }
                }
            }

            Rows {
                anchors.bottom: parent.bottom
                rows: [
                    Sys.wifi ? [0xF05A9, "Network", Sys.wifi.name, false] : Sys.netDevice ? [0xF0200, "Network", Sys.netDevice.name, false] : [0xF05AA, "Network", "offline", true],
                    Sys.battery ? [Sys.battery.status === "Charging" ? 0xF0084 : 0xF0079, "Battery", `${Sys.battery.capacity} %  ·  ${Sys.battery.status === "Charging" ? "charging" : Sys.battery.timeTo}`, Sys.battery.capacity <= 15] : null,
                    root.ctx.layout !== "" ? [0xF030C, "Keyboard", root.ctx.layout, false] : null
                ].filter(r => r !== null)
            }
        }
    }

    Component {
        id: media

        Item {
            Item {
                visible: !root.player
                anchors.fill: parent

                Glyph {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -20 * root.k
                    text: String.fromCodePoint(0xF075A)
                    size: root.px(80)
                    color: Qt.alpha(Theme.fg, 0.18)
                }

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 30 * root.k
                    text: "Nothing playing"
                    font.pixelSize: root.px(18)
                    font.weight: Font.Normal
                    color: root.soft
                }
            }

            Rectangle {
                id: art

                visible: !!root.player
                x: 26 * root.k
                y: 26 * root.k
                width: root.big ? 220 : 120
                height: width
                radius: 22 * root.k
                color: Qt.alpha(Theme.fg, 0.09)

                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    sourceSize: Qt.size(440, 440)
                    fillMode: Image.PreserveAspectCrop
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: artMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                }

                Rectangle {
                    id: artMask

                    width: art.width
                    height: width
                    radius: art.radius
                    visible: false
                    layer.enabled: true
                }
            }

            Column {
                visible: !!root.player
                anchors {
                    left: art.right
                    leftMargin: 24 * root.k
                    right: parent.right
                    rightMargin: 24 * root.k
                    top: art.top
                }
                spacing: 6 * root.k

                Text {
                    width: parent.width
                    text: root.player?.trackTitle ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    color: root.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(40)
                    font.weight: Font.Light
                }

                Txt {
                    width: parent.width
                    text: root.player?.trackArtist ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.px(20)
                    font.weight: Font.Normal
                    color: root.soft
                }
            }

            Row {
                visible: !!root.player
                x: 26 * root.k
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24 * root.k
                spacing: 16 * root.k

                Repeater {
                    model: [
                        { glyph: 0xF04AE, run: () => root.player.previous() },
                        { glyph: root.player?.isPlaying ? 0xF03E4 : 0xF040A, run: () => root.player.togglePlaying(), main: true },
                        { glyph: 0xF04AD, run: () => root.player.next() }
                    ]

                    delegate: Rectangle {
                        id: button

                        required property var modelData
                        required property int index
                        property real grow: root.mediaHover === index ? 1 : 0

                        width: (root.big ? 76 : 52) * (modelData.main ? 1.25 : 1)
                        height: width
                        anchors.verticalCenter: parent.verticalCenter
                        radius: width * 0.3
                        scale: 1 + 0.14 * grow
                        color: modelData.main ? root.acc : Qt.alpha(Theme.fg, 0.07 + 0.08 * Math.min(1, grow))
                        border.width: modelData.main ? 0 : 1
                        border.color: Qt.alpha(Theme.fg, 0.1)

                        Behavior on grow {
                            NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2 }
                        }

                        Glyph {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(button.modelData.glyph)
                            size: button.width * 0.42
                            color: button.modelData.main ? Theme.onAccent : root.ink
                            scale: 1 + 0.12 * button.grow
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.mediaHover = button.index
                            onExited: if (root.mediaHover === button.index) root.mediaHover = -1
                            onClicked: button.modelData.run()
                        }
                    }
                }
            }
        }
    }

    // big hours and minutes; a new minute rolls in from above
    component Digits: Text {
        id: digits

        anchors.verticalCenter: parent.verticalCenter
        color: root.ink
        font.family: Theme.fontFamily
        font.pixelSize: root.q
        font.weight: Font.Thin
        font.letterSpacing: -root.q * 0.02
        transform: Translate { id: roll }

        onTextChanged: tick.restart()

        ParallelAnimation {
            id: tick

            NumberAnimation { target: roll; property: "y"; from: -root.q * 0.16; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
            NumberAnimation { target: digits; property: "opacity"; from: 0; to: 1; duration: 260 }
        }
    }

    // the band's section head: a title, a note, a rule drawing itself in
    component Section: Item {
        id: section

        property string title
        property string note
        property bool hot: false
        property int delay: 0
        property real intro: 0

        height: root.head
        opacity: intro

        SequentialAnimation on intro {
            PauseAnimation { duration: section.delay }
            NumberAnimation { to: 1; duration: 420; easing.type: Easing.OutCubic }
        }

        Txt {
            id: label

            x: 18 * root.k
            text: section.title
            font.pixelSize: root.px(22)
            font.weight: Font.DemiBold
            color: section.hot ? root.alarm : Theme.fg
        }

        Txt {
            anchors {
                left: label.right
                leftMargin: 12 * root.k
                baseline: label.baseline
            }
            text: section.note
            font.pixelSize: root.px(17)
            font.weight: Font.Normal
            color: Theme.fgDim
        }

        Rectangle {
            y: label.height + 12 * root.k
            width: parent.width * section.intro
            height: 1
            color: section.hot ? Qt.alpha(root.alarm, 0.6) : Qt.alpha(Theme.fg, 0.14)
        }
    }

    // a well inside the card; each one springs in after the card
    component Well: Rectangle {
        id: well

        property int delay: 0
        property real intro: 0

        y: root.pad
        width: root.wellS
        height: root.wellS
        radius: 22 * root.k
        opacity: Math.min(1, intro)
        scale: 0.6 + 0.4 * intro
        color: Qt.alpha(Theme.fg, Theme.light ? 0.07 : 0.09)
        border.width: 1
        border.color: Qt.alpha(Theme.fg, 0.08)

        SequentialAnimation on intro {
            PauseAnimation { duration: well.delay }
            NumberAnimation { to: 1; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2 }
        }
    }

    // one key: an app icon dropping into the dock. Its colour and glyph come from its place and a
    // per-lock seed, never from the character typed
    component KeyTile: Item {
        id: key

        required property int index
        property int count: 0
        property bool falling: false
        readonly property int first: Math.max(0, count - (root.maxKeys - 1))
        readonly property int slot: index - first
        readonly property bool newest: !falling && index === count - 1
        // one colour, the tone; only the lightness steps from tile to tile, picked by position and seed
        // index drops to -1 while the lock is torn down
        readonly property int place: Math.max(0, index)
        readonly property real shade: [1, 1.09, 0.93][(root.seed + place) % 3]
        property color fill: falling ? root.alarm : root.tone
        // where the tile shows in the dock; typed tiles ride the strip
        readonly property real at: falling ? x : x + strip.x
        // tiles that scroll out on the left fade and shrink as they pass the divider
        readonly property real gone: Math.max(0, Math.min(1, -at / (root.pitchK * 0.7)))
        // and squeeze into the divider, so they never reach the "+N" counter
        readonly property real squeeze: Math.max(0, Math.min(1, 1 + at / root.keyS))
        readonly property real near: falling ? 0 : Math.exp(-Math.pow(index - (count - 1), 2) / 1.6)
        property real arrive: falling ? 1 : 0
        property real lift: 0
        property real drop: 0

        x: (falling ? slot : index) * root.pitchK
        width: root.keyS
        height: root.keyS
        z: newest ? 2 : 1
        visible: gone < 1
        opacity: (1 - gone) * (1 - drop)
        transformOrigin: at < 0 ? Item.Right : Item.Center
        scale: Math.max(0, arrive) * squeeze * (1 + 0.2 * band.kick * near)
        rotation: drop * (index % 2 ? 40 : -32) + (newest ? -6 * band.kick : 0)
        transform: Translate {
            y: -root.keyS * 1.1 * (1 - key.arrive) - key.lift * root.keyS * 0.4 + key.drop * root.keyS * 1.7
        }

        Behavior on fill {
            ColorAnimation { duration: 140 }
        }

        NumberAnimation on arrive {
            running: !key.falling
            from: 0
            to: 1
            duration: 420
            easing.type: Easing.OutBack
            easing.overshoot: 2.4
        }

        // a wave runs through the keys while the password is checked
        SequentialAnimation on lift {
            running: root.checking && !key.falling
            loops: Animation.Infinite

            PauseAnimation { duration: Math.max(0, key.slot) * 60 }
            NumberAnimation { to: 1; duration: 150; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 260; easing.type: Easing.InQuad }
            PauseAnimation { duration: Math.max(0, 900 - 410 - Math.max(0, key.slot) * 60) }
        }

        SequentialAnimation on drop {
            running: key.falling

            PauseAnimation { duration: 140 + Math.max(0, key.slot) * 40 }
            NumberAnimation { to: 1; duration: 520; easing.type: Easing.InQuad }
        }

        Rectangle {
            anchors.fill: parent
            radius: width * 0.28
            border.width: 1
            border.color: Qt.alpha("#ffffff", Theme.light ? 0.35 : 0.2)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(key.fill, 1.18 * key.shade) }
                GradientStop { position: 1; color: Qt.darker(key.fill, 1.22 / key.shade) }
            }

            // the glossy top half of an icon
            Rectangle {
                x: 3
                y: 3
                width: parent.width - 6
                height: parent.height * 0.46
                radius: parent.radius - 3
                color: Qt.alpha("#ffffff", 0.16)
            }

            Glyph {
                anchors.centerIn: parent
                text: String.fromCodePoint(root.glyphs[(root.seed * 7 + key.place * 5) % root.glyphs.length])
                size: root.keyS * 0.46
                color: Theme.onAccent
                scale: 1 + 0.25 * band.kick * key.near
            }
        }
    }

    // a round count on a tile's corner that springs in
    component Badge: Rectangle {
        property alias text: badgeText.text
        property bool show: false
        property color tint: Base16.base08
        property color ink: Theme.onAccent

        width: Math.max(height, badgeText.implicitWidth + root.px(18) * 0.9)
        height: root.px(18) * 1.7
        radius: height / 2
        color: tint
        border.width: 2.5 * root.k
        border.color: Theme.light ? Base16.base00 : Base16.mantle
        scale: show ? 1 : 0
        visible: scale > 0.01

        Behavior on scale {
            NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
        }

        Txt {
            id: badgeText

            anchors.centerIn: parent
            font.pixelSize: root.px(18)
            font.weight: Font.Bold
            color: parent.ink
        }
    }
    // icon, label, value; a hot row turns red
    component Rows: Column {
        property var rows: []

        x: 26 * root.k
        width: parent.width - 52 * root.k
        bottomPadding: 22 * root.k
        spacing: 8 * root.k

        Repeater {
            model: parent.rows

            delegate: Item {
                required property var modelData

                width: parent.width
                height: root.px(17) * 1.6

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(parent.modelData[0])
                    size: root.px(17)
                    color: parent.modelData[3] ? root.alarm : root.soft
                }

                Txt {
                    x: 32 * root.k
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    font.pixelSize: root.px(17)
                    font.weight: Font.Normal
                    color: root.soft
                }

                Txt {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[2]
                    textFormat: Text.PlainText
                    font.pixelSize: root.px(17)
                    color: parent.modelData[3] ? root.alarm : Theme.fg
                }
            }
        }
    }

    // a Day Board zone: a header like the band's, then glass; it slides in from its own end
    component Zone: Item {
        id: zone

        property string title
        property string note
        property Component body
        property int from: 1

        width: root.zoneW
        height: root.head + root.zoneH
        opacity: zoneHead.intro
        transform: Translate { x: zone.from * 70 * root.k * (1 - zoneHead.intro) }

        Section {
            id: zoneHead

            width: parent.width
            delay: 260
            title: zone.title
            note: zone.note
        }

        Rectangle {
            y: root.head
            width: parent.width
            height: root.zoneH
            radius: 22 * root.k
            color: Theme.light ? Qt.alpha(Base16.base00, 0.86) : Qt.alpha(Base16.mantle, 0.86)
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.12)

            Loader {
                anchors.fill: parent
                sourceComponent: zone.body
            }
        }
    }

    // the power menu's tile, smaller: the plate grows, the icon pops later and further, the others step aside
    component Tile: Item {
        id: tile

        required property var modelData
        required property int index
        readonly property bool selected: root.hover === index || root.armed === index
        readonly property bool hot: root.armed === index
        readonly property color tint: hot ? root.alarm : root.acc
        readonly property int lead: root.armed >= 0 ? root.armed : root.hover
        property real grow: selected ? 1 : 0
        property real pop: selected ? 1 : 0
        property real shift: lead < 0 || selected ? 0 : index < lead ? -root.push : root.push
        property real beat: 0
        property real intro: 0

        x: index * (root.tw + root.tg) + shift
        y: root.head + 40 * root.k * (1 - intro)
        z: selected ? 2 : 0
        width: root.tw
        height: root.tw
        opacity: Math.min(1, intro)
        scale: (0.72 + 0.28 * intro) * (1 + 0.1 * grow + 0.035 * beat)

        Behavior on grow {
            NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }

        Behavior on pop {
            NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
        }

        Behavior on shift {
            NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }

        SequentialAnimation on intro {
            PauseAnimation { duration: 420 + tile.index * 55 }
            NumberAnimation { to: 1; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        }

        SequentialAnimation on beat {
            running: tile.hot
            loops: Animation.Infinite

            NumberAnimation { to: 1; duration: 130; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 420; easing.type: Easing.InOutSine }
            PauseAnimation { duration: 450 }
        }

        onHotChanged: if (!hot) beat = 0
        onSelectedChanged: if (selected && intro >= 1) wobble.restart()

        SequentialAnimation {
            id: wobble

            NumberAnimation { target: icon; property: "rotation"; to: -9; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: 6; duration: 120; easing.type: Easing.InOutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: -3; duration: 110; easing.type: Easing.InOutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: 0; duration: 130; easing.type: Easing.OutQuad }
        }

        RectangularShadow {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.78
            width: parent.width * 0.78
            height: parent.height * 0.34
            radius: height / 2
            offset.y: 18 * root.k
            blur: 50 * root.k
            spread: 0
            color: Qt.alpha(tile.tint, Theme.light ? 0.35 : 0.5)
            opacity: Math.max(0, Math.min(1, tile.grow)) * (0.75 + 0.25 * tile.beat)
            visible: opacity > 0.01
        }

        Rectangle {
            id: plate

            anchors.fill: parent
            radius: (22 + 10 * tile.grow) * root.k
            color: Qt.alpha(tile.tint, 0.16)
            border.width: 2.5
            border.color: tile.tint
            opacity: Math.max(0, Math.min(1, tile.grow))

            Item {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * (tile.hot ? root.remain : 0)
                clip: true

                Rectangle {
                    y: parent.height - plate.height
                    width: plate.width
                    height: plate.height
                    radius: plate.radius
                    color: Qt.alpha(root.alarm, 0.22 + 0.1 * tile.beat)
                }
            }
        }

        Rectangle {
            id: iconWell

            anchors.horizontalCenter: parent.horizontalCenter
            y: 20 * root.k - 3 * root.k * tile.pop
            width: 96 * root.k
            height: width
            radius: width * 0.26
            color: Qt.alpha(Theme.fg, Theme.light ? 0.07 : 0.09)
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.08)

            Glyph {
                id: icon

                anchors.centerIn: parent
                text: String.fromCodePoint(tile.modelData.glyph)
                size: iconWell.width * 0.44
                color: tile.hot ? root.alarm : tile.modelData.tone
                scale: 1 + 0.2 * tile.pop
            }
        }

        Rectangle {
            id: chip

            anchors.horizontalCenter: parent.horizontalCenter
            y: iconWell.y + iconWell.height + 12 * root.k
            width: name.implicitWidth + root.px(18) * 1.2
            height: name.implicitHeight + root.px(18) * 0.25
            radius: height / 2
            color: tile.selected ? tile.tint : "transparent"

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            Txt {
                id: name

                anchors.centerIn: parent
                text: tile.modelData.text
                font.pixelSize: root.px(18)
                font.weight: tile.selected ? Font.Bold : Font.Medium
                color: tile.selected ? Theme.onAccent : root.ink
            }
        }

        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: chip.y + chip.height + 4 * root.k
            text: tile.hot ? `${(root.remain * 3).toFixed(1)} s · again now` : tile.modelData.detail
            font.pixelSize: root.px(14)
            font.weight: Font.Normal
            color: tile.hot ? root.alarm : tile.selected ? Theme.fg : Theme.fgDim
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: root.hover = tile.index
            onExited: if (root.hover === tile.index) root.hover = -1
            onClicked: root.activate(tile.index)
        }
    }
}
