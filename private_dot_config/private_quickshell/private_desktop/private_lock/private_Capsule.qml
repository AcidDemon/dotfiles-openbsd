import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../notifications/styles/capsule"

// The Capsule lock: a glass hero capsule (face in a seconds ring, the clock, who and since when),
// the password capsule under it whose submit lens is a liquid drop, the power lenses below. Status and
// music fly out to both sides on rods, mirrored and equally wide. Every moving value runs on one
// clock, advance(), and the frame loop stops when nothing moves.
Item {
    id: root

    required property var ctx

    readonly property bool wide: width >= 3000
    readonly property real k: wide ? 1.2 : 0.9
    readonly property real cx: width / 2
    readonly property string sans: "NotoSans Nerd Font"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property color accent: Theme.accClock
    readonly property color alarm: Base16.base08
    readonly property color warn: Theme.light ? Base16.base09 : Base16.base0A
    readonly property color lensBg: Qt.alpha(Base16.base02, 0.7)
    readonly property var player: Sys.player
    readonly property int unread: ctx.unread
    // "English (US)" shows as US, a name without a country code by its first two letters
    readonly property string layoutName: ctx.layoutCode.toUpperCase()
    readonly property int typed: ctx.password.length

    readonly property real heroH: Math.round(168 * k)
    readonly property real ringD: Math.round(140 * k)
    readonly property real fieldH: Math.round(88 * k)
    readonly property real lensD: Math.round(60 * k)
    readonly property real pad: (fieldH - lensD) / 2
    readonly property real msgH: Math.round(42 * k)
    readonly property real powerH: Math.round(76 * k)
    readonly property real sideH: Math.round(92 * k)
    readonly property real stackTop: Math.round(height / 2 - 205 * k)
    readonly property real heroY: stackTop
    readonly property real fieldY: heroY + heroH + Math.round(30 * k)
    readonly property real msgY: fieldY + fieldH + Math.round(16 * k)
    // the power capsule makes room when a warning pill hangs out under the field
    readonly property real powerY: fieldY + fieldH + Math.round(22 * k) + Math.max(clamp(failPill.value), clamp(capsOn.value)) * (msgH + Math.round(14 * k))
    // status left and music right are mirrored, so both get the wider one's width
    readonly property real sideW: Math.max(statusPiece.natural, media.natural)

    property real clock: 0
    property real lastEvent: 0
    property var springs: []
    readonly property real nowMs: wallClock.date.getTime()
    property real lockedAt: 0
    property bool verifying: false
    property real shakeAt: -1e9
    property real unlockAt: 0
    readonly property real leave: ctx.unlocking ? Math.min(1, (clock - unlockAt) / 250) : 0
    readonly property real leaveEase: 1 - Math.pow(1 - leave, 3)
    property var dotAt: []
    readonly property string timeText: Qt.formatTime(new Date(nowMs), "HH:mm")
    property string shownTime: ""
    property var prevChars: []
    property var rollAt: [-1e9, -1e9, -1e9, -1e9, -1e9]

    readonly property var powerActions: [
        { name: "suspend", text: "Suspend", glyph: "\u{f0904}" },
        { name: "reboot", text: "Reboot", glyph: "\u{f0709}", pending: "Reboot in" },
        { name: "shutdown", text: "Shut down", glyph: "\u{f0425}", pending: "Off in" }
    ]
    property int powerFocus: -1
    property bool keyNav: false
    property int pendingIndex: -1
    property real pendingAt: 0
    readonly property real remaining: pendingIndex < 0 ? 3 : Math.max(0, 3 - (clock - pendingAt) / 1000)
    readonly property int second: Math.ceil(remaining)
    property int mediaHover: -1

    function clamp(v) {
        return Math.max(0, Math.min(1, v));
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    // the step response of an underdamped spring, ms since the kick; a little over 1 and back
    function pop(t) {
        if (t <= 0) return 0;
        if (t > 900) return 1;
        const z = 0.42, w = 2 * Math.PI * 3.4, s = t / 1000, r = Math.sqrt(1 - z * z);
        return 1 - Math.exp(-z * w * s) * (Math.cos(w * r * s) + z / r * Math.sin(w * r * s));
    }

    function wake() {
        ticker.running = true;
    }

    function poke() {
        lastEvent = clock;
        wake();
    }

    function advance(ms) {
        ms = Math.min(ms, 50);
        clock += ms;
        let busy = clock - lastEvent < 950 || pendingIndex >= 0 || verifying || ctx.unlocking;
        for (const s of springs) busy = s.step(ms / 1000) || busy;
        if (pendingIndex >= 0 && remaining <= 0) firePower(pendingIndex);
        return busy;
    }

    function submit() {
        if (ctx.password !== "" && !ctx.unlocking) {
            verifying = true;
            poke();
        }
        ctx.submit();
    }

    function cancel() {
        if (keyNav) {
            keyNav = false;
            pendingIndex = -1;
            powerFocus = -1;
        } else if (pendingIndex >= 0) {
            pendingIndex = -1;
            powerFocus = -1;
        } else {
            ctx.password = "";
        }
        poke();
    }

    // Tab or Down walks from the field to the power lenses, Left and Right pick, Enter fires, Esc or Up go back
    function navKey(key) {
        if (!keyNav) {
            if (key !== Qt.Key_Tab && key !== Qt.Key_Down) return false;
            keyNav = true;
            hoverPower(0);
            return true;
        }
        if (key === Qt.Key_Left || key === Qt.Key_Right || key === Qt.Key_Tab) {
            const n = powerActions.length;
            const i = ((powerFocus < 0 ? 0 : powerFocus) + (key === Qt.Key_Left ? n - 1 : 1)) % n;
            pendingIndex = -1;
            hoverPower(i);
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            activatePower(powerFocus);
        } else if (key === Qt.Key_Up || key === Qt.Key_Escape) {
            cancel();
        } else {
            cancel();
            return false;
        }
        return true;
    }

    function hoverPower(i) {
        if (i < 0 && keyNav) return;
        if (pendingIndex < 0) powerFocus = i;
        poke();
    }

    function activatePower(i) {
        if (pendingIndex >= 0 && pendingIndex !== i) {
            pendingIndex = -1;
            powerFocus = i;
        } else if (!powerActions[i].pending || pendingIndex === i) {
            firePower(i);
        } else {
            pendingIndex = i;
            pendingAt = clock;
            powerFocus = i;
        }
        poke();
    }

    function firePower(i) {
        pendingIndex = -1;
        tick.v += 4;
        Power.run(powerActions[i].name);
    }

    onTypedChanged: {
        const next = dotAt.slice(0, typed);
        while (next.length < typed) next.push(clock);
        dotAt = next;
        poke();
    }

    onTimeTextChanged: {
        if (shownTime !== "") {
            const r = rollAt.slice();
            for (let i = 0; i < 5; i++) if (shownTime[i] !== timeText[i]) r[i] = clock;
            prevChars = shownTime.split("");
            rollAt = r;
            poke();
        }
        shownTime = timeText;
    }

    Connections {
        target: root.ctx

        function onAttemptsChanged() {
            root.verifying = false;
            root.shakeAt = root.clock;
            failFlash.value = 1;
            dropW.v -= 900 * root.k;
            root.poke();
        }

        function onUnlockingChanged() {
            if (!root.ctx.unlocking) return;
            root.unlockAt = root.clock;
            root.poke();
        }

        function onFailedChanged() {
            if (root.ctx.failed) root.verifying = false;
            root.poke();
        }

        function onCapsLockChanged() {
            root.poke();
        }
    }

    opacity: 1 - Math.pow(leave, 1.6)

    FrameAnimation {
        id: ticker

        onTriggered: if (!root.advance(frameTime * 1000)) running = false
    }

    SystemClock {
        id: wallClock

        precision: SystemClock.Seconds
    }

    CapsuleLockSpring {
        id: scrim

        engine: root
        target: 1
        stiffness: 60
        damping: 1
        eps: 0.002
    }

    CapsuleLockSpring {
        id: heroIn

        engine: root
        target: root.clock > 40 ? 1 : 0
        stiffness: 240
        damping: 0.58
        eps: 0.001
    }

    CapsuleLockSpring {
        id: fieldIn

        engine: root
        target: root.clock > 130 ? 1 : 0
        stiffness: 240
        damping: 0.58
        eps: 0.001
    }

    CapsuleLockSpring {
        id: powerIn

        engine: root
        target: root.clock > 220 ? 1 : 0
        stiffness: 240
        damping: 0.6
        eps: 0.001
    }

    CapsuleLockSpring {
        id: side

        engine: root
        target: root.clock > 260 ? 1 : 0
        stiffness: 140
        damping: 0.62
        eps: 0.001
    }

    // grows when typing starts, then by every dot past the first ten
    CapsuleLockSpring {
        id: fieldW

        engine: root
        value: 540 * root.k
        target: Math.min(840, 540 + (root.typed > 0 ? 70 : 0) + Math.max(0, root.typed - 10) * 22) * root.k
        stiffness: 300
        damping: 0.6
    }

    CapsuleLockSpring {
        id: typeOn

        engine: root
        target: root.typed > 0 ? 1 : 0
        stiffness: 260
        damping: 0.8
        eps: 0.002
    }

    CapsuleLockSpring {
        id: capsOn

        engine: root
        target: root.ctx.capsLock ? 1 : 0
        stiffness: 260
        damping: 0.55
        eps: 0.002
    }

    CapsuleLockSpring {
        id: failOn

        engine: root
        target: root.ctx.failed ? 1 : 0
        stiffness: 200
        damping: 0.9
        eps: 0.002
    }

    CapsuleLockSpring {
        id: failFlash

        engine: root
        target: 0
        stiffness: 40
        damping: 1
        eps: 0.002
    }

    CapsuleLockSpring {
        id: failPill

        engine: root
        target: root.ctx.attempts > 0 ? 1 : 0
        stiffness: 260
        damping: 0.55
        eps: 0.002
    }

    // the submit lens is a drop: it stretches over the dots while checking and floods the field to unlock
    CapsuleLockSpring {
        id: dropW

        engine: root
        value: root.lensD
        target: root.ctx.unlocking ? fieldW.value - 2 * root.pad : root.verifying ? fieldW.value * 0.58 : root.lensD
        stiffness: root.ctx.unlocking ? 520 : root.verifying ? 90 : 260
        damping: root.verifying ? 0.9 : 0.5
    }

    // the seconds ring, in minutes so a whole minute empties it instead of running backwards
    CapsuleLockSpring {
        id: secS

        engine: root
        target: Math.floor(root.nowMs / 1000) / 60
        stiffness: 300
        damping: 0.5
        eps: 0.0005
    }

    CapsuleLockSpring {
        id: alarmOn

        engine: root
        target: root.pendingIndex >= 0 ? 1 : 0
        stiffness: 220
        damping: 0.9
        eps: 0.002
    }

    CapsuleLockSpring {
        id: tick

        engine: root
        stiffness: 420
        damping: 0.35
        eps: 0.001
    }

    onSecondChanged: if (pendingIndex >= 0) tick.v += 4

    Component.onCompleted: {
        lockedAt = nowMs;
        shownTime = timeText;
        // the ring sweeps up to the current second as the lock comes in
        secS.value = Math.floor(secS.target);
        input.forceActiveFocus();
        poke();
    }

    component T: Text {
        color: Base16.base05
        textFormat: Text.PlainText
        font.family: root.sans
    }

    component Glyph: Text {
        property real size: 22

        color: Base16.base05
        font.family: Theme.iconFamily
        font.pixelSize: Math.round(size * root.k)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    // a round well on the glass with a glyph in it
    component Lens: Rectangle {
        property alias glyph: lensGlyph.text
        property alias ink: lensGlyph.color
        property alias glyphSize: lensGlyph.size

        width: root.lensD
        height: width
        radius: width / 2
        color: root.lensBg
        border.width: 1
        border.color: Qt.alpha(Base16.base05, 0.1)

        Glyph {
            id: lensGlyph

            anchors.centerIn: parent
        }
    }

    // the wallpaper sharp at first, as the desktop was, then frosted and dimmed
    Item {
        anchors.fill: parent

        Image {
            id: wallpaper

            anchors.fill: parent
            source: "background.jpg"
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: root.width
            asynchronous: false
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: wallpaper
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 64
            blur: root.clamp(scrim.value) * (1 - root.leaveEase)
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base00, 0.42) : Qt.alpha(Theme.crust, 0.46)
            opacity: root.clamp(scrim.value) * (1 - root.leaveEase)
        }
    }

    // a click anywhere else cancels an armed power action and gives the field back its focus
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.pendingIndex >= 0) root.cancel();
            input.forceActiveFocus();
        }
    }

    Item {
        id: stage

        anchors.fill: parent
        scale: 1 + 0.05 * root.leaveEase
        opacity: 1 - root.leaveEase

        // thin glass rods from the hero to the side pieces
        Repeater {
            model: [-1, 1]

            Rectangle {
                required property int modelData
                readonly property real inner: root.cx + modelData * hero.width / 2
                readonly property real outer: modelData < 0 ? statusPiece.x + statusPiece.width : media.x

                x: Math.min(inner, outer) + 10
                y: root.heroY + root.heroH / 2 - 1
                width: Math.max(0, Math.abs(outer - inner) - 20)
                height: 2
                radius: 1
                color: Qt.alpha(Base16.base05, Theme.light ? 0.24 : 0.14)
                opacity: root.clamp(side.value)
            }
        }

        GlassPiece {
            id: hero

            width: heroRow.width + (root.heroH - root.ringD) / 2 + 48 * root.k
            height: root.heroH
            x: root.cx - width / 2
            y: root.heroY
            opacity: root.clamp(heroIn.value * 2)
            scale: 0.72 + 0.28 * heroIn.value

            Row {
                id: heroRow

                x: (root.heroH - root.ringD) / 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(32 * root.k)

                Item {
                    width: root.ringD
                    height: width

                    ProgressRing {
                        anchors.fill: parent
                        thickness: Math.max(3, 4 * root.k)
                        progress: root.clamp(secS.value - Math.floor(secS.target))
                    }

                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: parent.width - Math.round(22 * root.k)
                        height: width
                        radius: width / 2
                        color: Base16.base02

                        Image {
                            anchors.fill: parent
                            source: "avatar.png"
                            sourceSize: Qt.size(256, 256)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }
                }

                // each digit rolls over on its own when the minute turns
                Row {
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: 5

                        Item {
                            id: digit

                            required property int index
                            readonly property real p: root.pop(root.clock - root.rollAt[index])

                            width: now.implicitWidth
                            height: now.implicitHeight

                            T {
                                id: now

                                y: (1 - digit.p) * height * 0.5
                                opacity: root.clamp(digit.p * 1.4)
                                text: root.timeText[digit.index]
                                color: digit.index > 2 ? root.accent : Base16.base05
                                font.pixelSize: Math.round(108 * root.k)
                                font.weight: Font.Light
                            }

                            T {
                                visible: digit.p < 1
                                y: -digit.p * height * 0.5
                                opacity: root.clamp(1 - digit.p * 1.6)
                                text: root.prevChars[digit.index] ?? ""
                                color: now.color
                                font: now.font
                            }
                        }
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(4 * root.k)

                    T {
                        text: `Hello, ${Quickshell.env("USER") ?? ""}`
                        font.pixelSize: Math.round(24 * root.k)
                        font.weight: Font.Medium
                    }

                    T {
                        text: Qt.locale("en_GB").toString(new Date(root.nowMs), "dddd, d MMMM")
                        color: Theme.fgDim
                        font.pixelSize: Math.round(18 * root.k)
                    }

                    Row {
                        spacing: Math.round(8 * root.k)

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u{f033e}"
                            size: 15
                            color: Theme.fgDim
                        }

                        T {
                            text: `locked since ${Qt.formatTime(new Date(root.lockedAt), "HH:mm")}`
                            color: Theme.fgDim
                            font.pixelSize: Math.round(16 * root.k)
                        }
                    }
                }
            }
        }

        GlassPiece {
            id: field

            readonly property real shake: {
                const t = root.clock - root.shakeAt;
                return t < 0 || t > 700 ? 0 : 22 * root.k * Math.exp(-t / 140) * Math.sin(2 * Math.PI * t / 95);
            }
            readonly property color tone: root.mix(root.mix(root.accent, root.warn, root.clamp(capsOn.value)), root.alarm, root.clamp(failOn.value))
            // the recoil may pull the spring below a lens; that part squeezes the drop instead of thinning it
            readonly property real dropWidth: Math.max(root.lensD, dropW.value)
            readonly property real dropX: width - root.pad - dropWidth
            readonly property real dotsL: root.pad + root.lensD + 22 * root.k
            readonly property real dotsR: width - root.pad - root.lensD - (chip.visible ? chip.width + 14 * root.k : 0) - 18 * root.k

            width: fieldW.value
            height: root.fieldH
            x: root.cx - width / 2 + shake
            y: root.fieldY
            opacity: root.clamp(fieldIn.value * 2)
            scale: 0.72 + 0.28 * fieldIn.value
            ring: Qt.alpha(tone, Math.max(root.clamp(typeOn.value) * 0.75, root.clamp(capsOn.value), root.clamp(failOn.value)))

            Lens {
                x: root.pad
                anchors.verticalCenter: parent.verticalCenter
                glyph: root.ctx.unlocking ? "\u{f033f}" : "\u{f033e}"
                ink: root.ctx.unlocking ? root.accent : root.mix(Base16.base05, root.alarm, root.clamp(failOn.value))
                glyphSize: 26
                rotation: field.shake * 0.9
                scale: root.typed > 0 ? 0.9 + 0.1 * root.pop(root.clock - (root.dotAt[root.typed - 1] ?? root.clock)) : 1
            }

            T {
                readonly property string message: root.ctx.failed && root.ctx.status && !root.ctx.status.startsWith("Authentication failed") ? root.ctx.status : "Type your password"

                x: (field.dotsL + field.dotsR - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                text: message
                color: Theme.fgDim
                opacity: 1 - root.clamp(typeOn.value)
                font.pixelSize: Math.round(19 * root.k)
            }

            Item {
                id: dotArea

                x: field.dotsL
                width: Math.max(0, field.dotsR - field.dotsL)
                height: parent.height
                clip: true

                Row {
                    id: dots

                    x: Math.min((dotArea.width - width) / 2, dotArea.width - width)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(10 * root.k)

                    Repeater {
                        model: root.typed

                        Rectangle {
                            id: dot

                            required property int index
                            readonly property real p: root.pop(root.clock - (root.dotAt[index] ?? -1e9))

                            width: Math.round(14 * root.k)
                            height: width
                            radius: width / 2
                            color: Base16.base05
                            scale: Math.max(0, p)
                            // each dot drops in from above and lands with a bounce
                            transform: Translate { y: (1 - dot.p) * -16 * root.k }
                        }
                    }
                }
            }

            // keyboard layout, so a wrong layout is not mistaken for a wrong password
            Rectangle {
                id: chip

                visible: root.layoutName !== ""
                x: field.width - root.pad - root.lensD - width - 14 * root.k
                anchors.verticalCenter: parent.verticalCenter
                width: chipText.implicitWidth + 20 * root.k
                height: Math.round(30 * root.k)
                radius: height / 2
                color: Qt.alpha(Base16.base05, 0.08)

                Text {
                    id: chipText

                    anchors.centerIn: parent
                    text: root.layoutName
                    color: Theme.fgDim
                    font.family: root.mono
                    font.pixelSize: Math.round(14 * root.k)
                    font.weight: Font.Bold
                }
            }

            Item {
                x: field.dropX
                width: field.dropWidth
                scale: 1 - 0.3 * root.clamp((root.lensD - dropW.value) / root.lensD)
                height: root.lensD
                anchors.verticalCenter: parent.verticalCenter

                RectangularShadow {
                    anchors.fill: parent
                    radius: height / 2
                    blur: 26 * root.k
                    color: Qt.alpha(dropFill.color, Theme.light ? 0.3 : 0.4)
                }

                Rectangle {
                    id: dropFill

                    anchors.fill: parent
                    radius: height / 2
                    color: root.mix(root.accent, root.alarm, root.clamp(failFlash.value))
                }

                Glyph {
                    x: parent.width - root.lensD / 2 - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.ctx.unlocking ? "\u{f012c}" : "\u{f0054}"
                    size: 28
                    color: Theme.onAccent
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.submit()
                }
            }

            TextInput {
                id: input

                anchors.fill: parent
                opacity: 0
                echoMode: TextInput.Password
                readOnly: root.verifying || root.ctx.unlocking
                text: root.ctx.password
                onTextEdited: {
                    root.ctx.password = text;
                    root.ctx.failed = false;
                }
                onAccepted: root.submit()
                Keys.onPressed: event => {
                    root.ctx.checkCapsLock(event);
                    if (root.navKey(event.key)) {
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        root.cancel();
                        event.accepted = true;
                    }
                }
            }
        }

        // what went wrong and caps lock hang out from under the field
        Row {
            x: root.cx - width / 2
            y: root.msgY
            spacing: Math.round(14 * root.k)

            GlassPiece {
                readonly property real p: failPill.value

                visible: p > 0.01
                width: p > 0.01 ? failRow.width + 36 * root.k : 0
                height: root.msgH
                opacity: root.clamp(p * 1.5)
                scale: 0.6 + 0.4 * p
                transform: Translate { y: (1 - root.clamp(failPill.value)) * -18 * root.k }
                ring: Qt.alpha(root.alarm, root.clamp(failOn.value))

                Row {
                    id: failRow

                    anchors.centerIn: parent
                    spacing: Math.round(10 * root.k)

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f0028}"
                        size: 19
                        color: root.mix(Theme.fgDim, root.alarm, root.clamp(failOn.value))
                    }

                    T {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.ctx.failed ? "Wrong password" : `${root.ctx.attempts} failed attempt${root.ctx.attempts === 1 ? "" : "s"}`
                        color: root.ctx.failed ? Base16.base05 : Theme.fgDim
                        font.pixelSize: Math.round(17 * root.k)
                        font.weight: root.ctx.failed ? Font.Medium : Font.Normal
                    }

                    Rectangle {
                        visible: root.ctx.failed
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(height, attemptsText.implicitWidth + 12 * root.k)
                        height: Math.round(24 * root.k)
                        radius: height / 2
                        color: root.alarm
                        scale: 1 + 0.3 * (1 - root.pop(root.clock - root.shakeAt))

                        T {
                            id: attemptsText

                            anchors.centerIn: parent
                            text: root.ctx.attempts
                            color: Theme.onAccent
                            font.pixelSize: Math.round(14 * root.k)
                            font.weight: Font.Bold
                        }
                    }
                }
            }

            GlassPiece {
                readonly property real p: capsOn.value

                visible: p > 0.01
                width: p > 0.01 ? capsRow.width + 36 * root.k : 0
                height: root.msgH
                opacity: root.clamp(p * 1.5)
                scale: 0.6 + 0.4 * p
                transform: Translate { y: (1 - root.clamp(capsOn.value)) * -18 * root.k }
                ring: Qt.alpha(root.warn, 0.8)

                Row {
                    id: capsRow

                    anchors.centerIn: parent
                    spacing: Math.round(10 * root.k)

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f0632}"
                        size: 19
                        color: root.warn
                    }

                    T {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Caps Lock is on"
                        font.pixelSize: Math.round(17 * root.k)
                        font.weight: Font.Medium
                    }
                }
            }
        }

        // the music, mirrored to the status piece on the right rod
        GlassPiece {
            id: media

            readonly property real reach: (root.wide ? 1180 : 600) * root.k
            readonly property real near: root.cx + hero.width / 2 + 40 * root.k
            readonly property real fixed: (root.sideH - root.lensD) + root.lensD + 2 * mediaRow.spacing + mediaKeys.width + 10 * root.k
            readonly property real natural: fixed + Math.min(Math.max(titleText.implicitWidth, artistText.implicitWidth), 380 * root.k)

            // stays without a player too, so the right rod never goes empty
            width: root.sideW
            height: root.sideH
            x: Math.max(near, root.cx - width / 2 + media.reach * side.value)
            y: root.heroY + root.heroH / 2 - height / 2
            opacity: root.clamp((side.value - 0.25) * 2)
            transform: Scale {
                origin.x: 0
                origin.y: media.height / 2
                xScale: 1 + Math.min(0.18, Math.abs(side.v) * 0.05)
                yScale: 1 - Math.min(0.1, Math.abs(side.v) * 0.025)
            }

            Row {
                id: mediaRow

                x: (root.sideH - root.lensD) / 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(16 * root.k)

                ClippingRectangle {
                    width: root.lensD
                    height: width
                    radius: width / 2
                    color: root.lensBg

                    Glyph {
                        anchors.centerIn: parent
                        text: "\u{f075a}"
                        size: 22
                        color: Theme.fgDim
                    }

                    Image {
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: media.width - media.fixed

                    T {
                        id: titleText

                        width: parent.width
                        text: root.player?.trackTitle ?? "Nothing playing"
                        color: root.player ? Base16.base05 : Theme.fgDim
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(18 * root.k)
                        font.weight: Font.Medium
                    }

                    T {
                        id: artistText

                        width: parent.width
                        text: root.player?.trackArtist ?? ""
                        visible: text !== ""
                        elide: Text.ElideRight
                        color: Theme.fgDim
                        font.pixelSize: Math.round(15 * root.k)
                    }
                }

                Row {
                    id: mediaKeys

                    visible: root.player !== null
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(6 * root.k)

                    Repeater {
                        model: [
                            { glyph: "\u{f04ae}", run: () => root.player.previous() },
                            { glyph: root.player?.isPlaying ? "\u{f03e4}" : "\u{f040a}", run: () => root.player.togglePlaying() },
                            { glyph: "\u{f04ad}", run: () => root.player.next() }
                        ]

                        Lens {
                            id: key

                            required property var modelData
                            required property int index
                            readonly property bool hot: root.mediaHover === index

                            width: Math.round(46 * root.k)
                            glyph: modelData.glyph
                            glyphSize: index === 1 ? 24 : 20
                            color: hot ? root.accent : index === 1 ? Qt.alpha(Base16.base05, 0.12) : "transparent"
                            border.width: 0
                            ink: hot ? Theme.onAccent : Base16.base05
                            scale: hot ? 1.1 : 1

                            Behavior on scale {
                                NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onContainsMouseChanged: root.mediaHover = containsMouse ? key.index : -1
                                onClicked: key.modelData.run()
                            }
                        }
                    }
                }
            }
        }

        // battery, network and the unread count, at a glance
        GlassPiece {
            id: statusPiece

            readonly property real reach: (root.wide ? 1180 : 600) * root.k
            readonly property real near: root.cx - hero.width / 2 - 40 * root.k - width
            readonly property real natural: statusRow.width + (root.sideH - root.lensD) + 20 * root.k

            width: root.sideW
            height: root.sideH
            x: Math.min(near, root.cx - width / 2 - statusPiece.reach * side.value)
            y: root.heroY + root.heroH / 2 - height / 2
            opacity: root.clamp((side.value - 0.25) * 2)
            transform: Scale {
                origin.x: statusPiece.width
                origin.y: statusPiece.height / 2
                xScale: 1 + Math.min(0.18, Math.abs(side.v) * 0.05)
                yScale: 1 - Math.min(0.1, Math.abs(side.v) * 0.025)
            }

            Row {
                id: statusRow

                x: (root.sideH - root.lensD) / 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(14 * root.k)

                Item {
                    visible: Sys.battery !== null
                    width: root.lensD
                    height: width
                    anchors.verticalCenter: parent.verticalCenter

                    ProgressRing {
                        anchors.fill: parent
                        thickness: Math.max(3, 4 * root.k)
                        progress: (Sys.battery?.capacity ?? 0) / 100
                    }

                    Glyph {
                        anchors.centerIn: parent
                        text: Sys.battery?.status === "Charging" ? "\u{f0084}" : "\u{f0079}"
                        size: 22
                    }
                }

                T {
                    visible: Sys.battery !== null
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Sys.battery?.capacity ?? 0} %`
                    font.pixelSize: Math.round(19 * root.k)
                    rightPadding: Math.round(12 * root.k)
                }

                Lens {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: !Sys.netDevice ? "\u{f05aa}" : Sys.wifi ? "\u{f05a9}" : "\u{f0200}"
                    ink: Sys.netDevice ? Base16.base05 : Theme.fgDim
                }

                T {
                    anchors.verticalCenter: parent.verticalCenter
                    text: !Sys.netDevice ? "offline" : Sys.wifi?.name ?? Sys.netDevice.name
                    color: Sys.netDevice ? Base16.base05 : Theme.fgDim
                    font.pixelSize: Math.round(19 * root.k)
                    rightPadding: Math.round(12 * root.k)
                }

                Lens {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: root.unread > 0 ? "\u{f009a}" : "\u{f009c}"
                    ink: root.unread > 0 ? Base16.base05 : Theme.fgDim

                    Rectangle {
                        visible: root.unread > 0
                        x: parent.width - width * 0.8
                        y: -height * 0.2
                        width: Math.max(height, badgeText.implicitWidth + 10 * root.k)
                        height: Math.round(24 * root.k)
                        radius: height / 2
                        color: root.accent
                        scale: root.clamp(side.value) * (1 + 0.25 * Math.max(0, 1 - root.pop(root.clock - 700)))

                        T {
                            id: badgeText

                            anchors.centerIn: parent
                            text: root.unread > 99 ? "99+" : root.unread
                            color: Theme.onAccent
                            font.pixelSize: Math.round(13 * root.k)
                            font.weight: Font.Bold
                        }
                    }
                }

                T {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.unread > 0 ? "unread" : "all read"
                    color: Theme.fgDim
                    font.pixelSize: Math.round(19 * root.k)
                }
            }
        }

        // suspend, reboot, shutdown: a lens swells into a labelled accent pill; reboot and shutdown arm a
        // three-second countdown first, like in the power menu
        GlassPiece {
            id: powerPiece

            readonly property real inset: (height - root.lensD) / 2

            width: powerRow.width + 2 * inset
            height: root.powerH
            x: root.cx - width / 2
            y: root.powerY
            opacity: root.clamp(powerIn.value * 2)
            scale: 0.72 + 0.28 * powerIn.value
            ring: Qt.alpha(root.alarm, root.clamp(alarmOn.value))

            Row {
                id: powerRow

                x: powerPiece.inset
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(12 * root.k)

                Repeater {
                    model: root.powerActions

                    Item {
                        id: cell

                        required property var modelData
                        required property int index
                        readonly property bool focused: root.powerFocus === index || root.pendingIndex === index
                        readonly property bool armed: root.pendingIndex === index
                        readonly property real s: root.clamp(sel.value)
                        readonly property string label: armed ? `${modelData.pending} ${root.second}` : modelData.text

                        width: wideS.value
                        height: root.lensD

                        TextMetrics {
                            id: metrics

                            font.family: root.sans
                            font.pixelSize: Math.round(18 * root.k)
                            font.weight: Font.Medium
                            text: cell.label
                        }

                        CapsuleLockSpring {
                            id: wideS

                            engine: root
                            value: root.lensD
                            target: cell.focused ? root.lensD * 0.92 + metrics.advanceWidth + 26 * root.k : root.lensD
                            stiffness: 300
                            damping: 0.6
                        }

                        CapsuleLockSpring {
                            id: sel

                            engine: root
                            target: cell.focused ? 1 : 0
                            stiffness: 320
                            damping: 0.78
                            eps: 0.002
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: root.mix(root.lensBg, cell.armed ? root.mix(Base16.base00, root.alarm, 0.35) : root.accent, cell.s)
                            border.width: 1
                            border.color: Qt.alpha(Base16.base05, 0.1 * (1 - cell.s))
                            scale: cell.armed ? 1 + tick.value * 0.04 : 1

                            RectangularShadow {
                                z: -1
                                anchors.fill: parent
                                radius: height / 2
                                blur: 28 * root.k
                                color: Qt.alpha(parent.color, 0.4 * cell.s)
                            }

                            // the solid alarm drains from the right
                            Rectangle {
                                visible: cell.armed
                                width: parent.height + (parent.width - parent.height) * root.remaining / 3
                                height: parent.height
                                radius: height / 2
                                color: root.alarm
                            }
                        }

                        Item {
                            anchors.fill: parent
                            clip: true

                            Glyph {
                                x: root.lensD / 2 - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                text: cell.modelData.glyph
                                size: 24
                                color: root.mix(Base16.base05, Theme.onAccent, cell.s)
                            }

                            T {
                                x: root.lensD * 0.92
                                anchors.verticalCenter: parent.verticalCenter
                                text: cell.label
                                color: Theme.onAccent
                                opacity: cell.s * cell.s
                                font: metrics.font
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: root.hoverPower(containsMouse ? cell.index : -1)
                            onClicked: root.activatePower(cell.index)
                        }
                    }
                }
            }
        }
    }
}
