import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.bar
import qs.theme
import "../notifications/styles/capsule"

// One capsule of the bar's plastic with round keys. The focused key swells into a wide accent pill
// with its label; the accent is a liquid drop whose leading edge runs ahead of its tail.
Item {
    id: root

    required property var screen
    readonly property bool wide: width >= 3000
    readonly property real k: wide ? 1 : 0.86
    readonly property real capH: Math.round((wide ? 148 : 132) * k)
    readonly property real lensD: Math.round((wide ? 98 : 84) * k)
    readonly property real pillH: Math.round((wide ? 122 : 108) * k)
    readonly property real pad: Math.round(24 * k)
    readonly property real gap: Math.round((wide ? 22 : 14) * k)
    readonly property real sideH: Math.round(100 * k)
    readonly property string sans: "NotoSans Nerd Font"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property color accent: Theme.accClock
    readonly property color alarm: Base16.base08
    readonly property var actions: [
        { name: "lock", text: "Lock", key: Qt.Key_L, letter: "L", glyph: "\u{f033e}" },
        { name: "logout", text: "Logout", key: Qt.Key_E, letter: "E", glyph: "\u{f0343}" },
        { name: "suspend", text: "Suspend", key: Qt.Key_U, letter: "U", glyph: "\u{f0904}" },
        { name: "hibernate", text: "Hibernate", key: Qt.Key_H, letter: "H", glyph: "\u{f0717}" },
        { name: "reboot", text: "Reboot", key: Qt.Key_R, letter: "R", glyph: "\u{f0709}", pending: "Rebooting in", now: "reboots now" },
        { name: "shutdown", text: "Shutdown", key: Qt.Key_S, letter: "S", glyph: "\u{f0425}", pending: "Shutting down in", now: "shuts down now" }
    ]

    property int focusIndex: -1
    property int pendingIndex: -1
    property real pendingAt: 0
    readonly property real remaining: pendingIndex < 0 ? 3 : Math.max(0, 3 - (clock - pendingAt) / 1000)
    property bool closing: false
    property real closeAt: 0
    property bool finished: false
    property int firedIndex: -1
    property string firing: ""
    property real clock: 0
    property real openAt: 0
    property var springs: []
    property var xs: [0, 0, 0, 0, 0, 0]
    property real capW: capH
    // the drop moves its leading edge fast and its tail slow, so it stretches on the way
    property int travel: 1

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function wake() {
        ticker.running = true;
    }

    function advance(ms) {
        // an idle gap before a restarted frame does not count
        ms = Math.min(ms, 50);
        clock += ms;
        const dt = ms / 1000;
        let busy = pendingIndex >= 0 || closing;
        for (const s of springs) busy = s.step(dt) || busy;
        layout();
        if (pendingIndex >= 0 && remaining <= 0) fire(pendingIndex);
        if (closing && !finished && clock - closeAt > 420) finish();
        return busy;
    }

    function slot(i) {
        return slots.itemAt(i);
    }

    // centre-relative x of every slot, from the springs or from the targets
    function lefts(useTarget) {
        let w = 0;
        const ws = [];
        for (let i = 0; i < 6; i++) {
            const s = slot(i);
            if (!s) return { xs: [0, 0, 0, 0, 0, 0], total: capH, ws: [0, 0, 0, 0, 0, 0] };
            const a = useTarget ? 1 : Math.max(0, s.appear.value);
            const sw = (useTarget ? s.wide.target : s.wide.value) * a;
            ws.push(sw);
            w += sw + gap * Math.min(1, a);
        }
        const total = Math.max(capH, w - gap + 2 * pad);
        const out = [];
        let x = -total / 2 + pad;
        for (let i = 0; i < 6; i++) {
            out.push(x);
            x += ws[i] + gap * Math.min(1, useTarget ? 1 : Math.max(0, slot(i).appear.value));
        }
        return { xs: out, total, ws };
    }

    function layout() {
        const now = lefts(false);
        xs = now.xs;
        capW = now.total;
        if (focusIndex >= 0) {
            // closing, the drop shrinks with its lens
            const t = closing ? now : lefts(true);
            const l = t.xs[focusIndex], r = l + t.ws[focusIndex];
            dropL.target = l;
            dropR.target = r;
        }
    }

    function setFocus(i) {
        if (i === focusIndex || closing) return;
        const from = focusIndex;
        if (from < 0 && slot(i)) {
            // the drop blooms out of the lens itself
            const c = xs[i] + slot(i).wide.value / 2;
            dropL.value = c - lensD / 2;
            dropR.value = c + lensD / 2;
            dropL.v = dropR.v = 0;
        }
        travel = from < 0 || i > from ? 1 : -1;
        focusIndex = i;
        slot(i).pop.v += 2.4;
        layout();
    }

    function cancel() {
        pendingIndex = -1;
    }

    function activate(i) {
        if (closing) return;
        const guarded = actions[i].pending !== undefined;
        if (pendingIndex >= 0 && pendingIndex !== i) {
            cancel();
            return;
        }
        setFocus(i);
        if (!guarded || pendingIndex === i) {
            fire(i);
        } else {
            pendingIndex = i;
            pendingAt = clock;
        }
    }

    function fire(i) {
        firing = actions[i].name;
        // a confirmed reboot or shutdown fills solid red as it goes
        firedIndex = actions[i].pending !== undefined ? i : -1;
        if (slot(i)) slot(i).pop.v += 3;
        pendingIndex = -1;
        close();
    }

    function close() {
        if (closing) return;
        cancel();
        closing = true;
        closeAt = clock;
        wake();
    }

    function finish() {
        finished = true;
        const name = firing;
        firing = "";
        if (name) Power.run(name);
        Power.open = false;
    }

    function key(k, repeat) {
        const n = actions.length;
        const hit = actions.findIndex(a => a.key === k);
        if (k === Qt.Key_Escape) {
            if (pendingIndex >= 0) cancel();
            else close();
        } else if (hit >= 0) {
            // holding the key just lets the countdown run out
            if (!repeat) activate(hit);
        } else if (k === Qt.Key_Right || k === Qt.Key_Tab) {
            cancel();
            setFocus((focusIndex + 1) % n);
        } else if (k === Qt.Key_Left || k === Qt.Key_Backtab) {
            cancel();
            setFocus(focusIndex < 0 ? n - 1 : (focusIndex + n - 1) % n);
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (focusIndex >= 0 && !repeat) activate(focusIndex);
        } else {
            if (pendingIndex >= 0) cancel();
            else return false;
        }
        return true;
    }

    CapsuleSpring {
        id: shown

        engine: root

        target: root.closing ? 0 : 1
        stiffness: 170
        damping: root.closing ? 1 : 0.62
        eps: 0.001
    }

    CapsuleSpring {
        id: scrim

        engine: root

        target: root.closing ? 0 : 1
        stiffness: 120
        damping: 1
        eps: 0.002
    }

    CapsuleSpring {
        id: dropL

        engine: root

        stiffness: root.travel < 0 ? 520 : 150
        damping: root.travel < 0 ? 0.68 : 0.8
    }

    CapsuleSpring {
        id: dropR

        engine: root

        stiffness: root.travel > 0 ? 520 : 150
        damping: root.travel > 0 ? 0.68 : 0.8
    }

    CapsuleSpring {
        id: dropOn

        engine: root

        target: root.focusIndex >= 0 && !root.closing ? 1 : 0
        stiffness: 300
        damping: 0.8
        eps: 0.002
    }

    CapsuleSpring {
        id: alarmOn

        engine: root

        target: root.pendingIndex >= 0 || root.firedIndex >= 0 ? 1 : 0
        stiffness: 220
        damping: 0.9
        eps: 0.002
    }

    // the seconds digit pops on every whole second
    CapsuleSpring {
        id: tick

        engine: root

        stiffness: 420
        damping: 0.35
        eps: 0.001
    }

    property int second: Math.ceil(remaining)
    onSecondChanged: if (pendingIndex >= 0) tick.v += 4

    FrameAnimation {
        id: ticker

        onTriggered: if (!root.advance(frameTime * 1000)) running = false
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: clockText.now = new Date()
    }

    FileView {
        id: uptimeFile

        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)

        path: `${Tools.proc}/uptime`
        blockLoading: true
    }

    FileView {
        id: hostFile

        path: `${Tools.proc}/hostname`
        blockLoading: true
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = root.key(event.key, event.isAutoRepeat)

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base00, 0.3) : Qt.alpha(Theme.crust, 0.38)
            opacity: Math.max(0, Math.min(1, scrim.value))
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        readonly property real cx: width / 2
        readonly property real cy: Math.round(height * (root.wide ? 0.5 : 0.48))

        // a thin rod from each side piece to the capsule
        Repeater {
            model: [-1, 1]

            Rectangle {
                required property int modelData
                readonly property real inner: stage.cx + modelData * root.capW / 2
                readonly property real outer: modelData < 0 ? leftPiece.x + leftPiece.width : rightPiece.x

                x: Math.min(inner, outer) + 10
                y: stage.cy - 1
                width: Math.max(0, Math.abs(outer - inner) - 20)
                height: 2
                radius: 1
                color: Qt.alpha(Base16.base05, Theme.light ? 0.22 : 0.14)
                opacity: Math.max(0, side.value) * Math.max(0, shown.value)
            }
        }

        CapsuleSpring {
            id: side

            engine: root

            target: root.closing ? 0 : (root.clock - root.openAt > 120 ? 1 : 0)
            stiffness: 140
            damping: 0.62
            eps: 0.001
        }

        GlassPiece {
            id: leftPiece

            readonly property real reach: (root.wide ? 1420 : 600) * root.k
            readonly property real far: stage.cx - reach - width / 2
            readonly property real near: stage.cx - root.capW / 2 - 40 * root.k - width

            width: leftRow.implicitWidth + 2 * (sideH - 72 * root.k) / 2 + 28 * root.k
            height: root.sideH
            x: Math.min(near, stage.cx - width / 2 + (far - stage.cx + width / 2) * side.value)
            y: stage.cy - height / 2
            opacity: Math.max(0, Math.min(1, (side.value - 0.25) * 2))
            transform: Scale {
                origin.x: leftPiece.width
                origin.y: leftPiece.height / 2
                xScale: 1 + Math.min(0.18, Math.abs(side.v) * 0.05)
                yScale: 1 - Math.min(0.1, Math.abs(side.v) * 0.025)
            }

            Row {
                id: leftRow

                anchors.verticalCenter: parent.verticalCenter
                x: (root.sideH - 72 * root.k) / 2
                spacing: 18 * root.k

                Item {
                    width: 72 * root.k
                    height: width

                    Solid {
                        tone: dye(0.1)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "\u{f0004}"
                        color: root.accent
                        font.family: Theme.iconFamily
                        font.pixelSize: Math.round(32 * root.k)
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: Quickshell.env("USER") ?? ""
                        color: Base16.base05
                        font.family: root.sans
                        font.pixelSize: Math.round(20 * root.k)
                        font.weight: Font.Medium
                    }

                    Text {
                        readonly property real secs: parseFloat(uptimeFile.text()) || 0
                        readonly property int days: Math.floor(secs / 86400)
                        readonly property int hours: Math.floor(secs % 86400 / 3600)
                        readonly property int mins: Math.floor(secs % 3600 / 60)

                        text: `${hostFile.text().trim()} · up ${days > 0 ? days + " d " : ""}${days > 0 || hours > 0 ? hours + " h" : mins + " min"}`
                        color: Base16.subtext1
                        font.family: root.sans
                        font.pixelSize: Math.round(16 * root.k)
                    }
                }
            }
        }

        GlassPiece {
            id: rightPiece

            readonly property real reach: (root.wide ? 1420 : 600) * root.k
            readonly property real far: stage.cx + reach - width / 2
            readonly property real near: stage.cx + root.capW / 2 + 40 * root.k

            width: rightRow.implicitWidth + 2 * (root.sideH - 72 * root.k) / 2 + 28 * root.k
            height: root.sideH
            x: Math.max(near, stage.cx - width / 2 + (far - stage.cx + width / 2) * side.value)
            y: stage.cy - height / 2
            opacity: Math.max(0, Math.min(1, (side.value - 0.25) * 2))
            transform: Scale {
                origin.x: 0
                origin.y: rightPiece.height / 2
                xScale: 1 + Math.min(0.18, Math.abs(side.v) * 0.05)
                yScale: 1 - Math.min(0.1, Math.abs(side.v) * 0.025)
            }

            Row {
                id: rightRow

                anchors.verticalCenter: parent.verticalCenter
                x: parent.width - width - (root.sideH - 72 * root.k) / 2
                spacing: 18 * root.k
                layoutDirection: Qt.RightToLeft

                Item {
                    width: 72 * root.k
                    height: width

                    Solid {
                        tone: dye(0.1)
                    }

                    // the minute hand of a tiny dial
                    Rectangle {
                        x: parent.width / 2 - 1.5
                        y: parent.height / 2 - height + 1.5
                        width: 3
                        height: parent.height * 0.32
                        radius: 1.5
                        color: root.accent
                        antialiasing: true
                        transform: Rotation {
                            origin.x: 1.5
                            origin.y: 72 * root.k * 0.32 - 1.5
                            angle: clockText.now.getMinutes() * 6
                        }
                    }

                    Rectangle {
                        x: parent.width / 2 - 1.5
                        y: parent.height / 2 - height + 1.5
                        width: 3
                        height: parent.height * 0.22
                        radius: 1.5
                        color: Base16.base05
                        antialiasing: true
                        transform: Rotation {
                            origin.x: 1.5
                            origin.y: 72 * root.k * 0.22 - 1.5
                            angle: (clockText.now.getHours() % 12) * 30 + clockText.now.getMinutes() / 2
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 7
                        height: 7
                        radius: 3.5
                        color: root.accent
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        id: clockText

                        property date now: new Date()

                        anchors.right: parent.right
                        text: Qt.formatTime(now, "HH:mm")
                        color: Base16.base05
                        font.family: root.sans
                        font.pixelSize: Math.round(30 * root.k)
                        font.weight: Font.Light
                    }

                    Text {
                        anchors.right: parent.right
                        text: Qt.formatDate(clockText.now, "ddd d MMM")
                        color: Base16.subtext1
                        font.family: root.sans
                        font.pixelSize: Math.round(16 * root.k)
                    }
                }
            }
        }

        // the main capsule
        GlassPiece {
            id: capsule

            readonly property real squeeze: 1 - Math.max(0, shown.value)

            width: root.capW
            height: root.capH
            x: stage.cx - width / 2
            y: stage.cy - height / 2
            opacity: Math.max(0, Math.min(1, shown.value * 2))
            scale: 0.72 + 0.28 * shown.value
            ring: Qt.alpha(root.alarm, alarmOn.value)

            // the lens beads live here, under the drop, so none shows through it
            Item {
                id: beads

                anchors.fill: parent
            }

            // the accent drop, over the beads and under the glyphs
            Item {
                id: drop

                readonly property real w: Math.max(0, dropR.value - dropL.value)
                readonly property real natural: Math.max(1, dropR.target - dropL.target)
                // stretched, it gets thinner
                readonly property real thin: Math.max(0, Math.min(0.22, (w / natural - 1) * 0.35))

                x: root.capW / 2 + dropL.value
                width: w
                height: root.pillH * (1 - thin) * (0.55 + 0.45 * Math.max(0, dropOn.value))
                y: (root.capH - height) / 2
                opacity: Math.max(0, Math.min(1, dropOn.value)) * Math.pow(Math.max(0, Math.min(1, shown.value)), 6)

                RectangularShadow {
                    anchors.fill: parent
                    radius: height / 2
                    blur: 36 * root.k
                    spread: 2
                    color: Qt.alpha(root.mix(root.accent, root.alarm, alarmOn.value), Theme.light ? 0.35 : 0.42)
                }

                Solid {
                    tone: root.mix(root.accent, Qt.alpha(root.mix(Base16.base00, root.alarm, 0.32), 1), alarmOn.value)
                }
            }

            Repeater {
                id: slots

                model: root.actions

                Item {
                    id: cell

                    required property var modelData
                    required property int index
                    readonly property bool focused: root.focusIndex === index
                    readonly property bool armed: root.pendingIndex === index || root.firedIndex === index
                    readonly property bool fired: root.firedIndex === index
                    readonly property real s: Math.max(0, Math.min(1, sel.value))
                    readonly property real centreDist: Math.abs(index - 2.5)
                    // how much of the lens the accent drop is passing over
                    readonly property real covered: {
                        const l = root.xs[index] ?? 0;
                        const w = Math.max(1, width);
                        return Math.max(0, Math.min(1, (Math.min(dropR.value, l + w) - Math.max(dropL.value, l)) / w)) * Math.max(0, Math.min(1, dropOn.value));
                    }
                    readonly property string label: fired ? modelData.pending.replace(" in", "") : armed ? modelData.pending : modelData.text
                    readonly property real chipD: Math.round(44 * root.k)
                    readonly property real pillW: root.pillH * 0.9 + labelMetrics.advanceWidth + 22 * root.k + chipD + (root.pillH - chipD) / 2
                    property alias wide: wideS
                    property alias appear: appearS
                    property alias pop: popS

                    x: root.capW / 2 + (root.xs[index] ?? 0)
                    width: wideS.value * Math.max(0, appearS.value)
                    height: root.capH
                    opacity: Math.max(0, Math.min(1, appearS.value * 1.5))

                    TextMetrics {
                        id: labelMetrics

                        font.family: root.sans
                        font.pixelSize: Math.round(20 * root.k)
                        font.weight: Font.Medium
                        text: cell.label
                    }

                    CapsuleSpring {
                        id: wideS

                        engine: root

                        value: root.lensD
                        target: cell.focused ? cell.pillW : root.lensD
                        stiffness: 300
                        damping: 0.62
                    }

                    CapsuleSpring {
                        id: appearS

                        engine: root

                        // centre lenses come out first and go last
                        target: root.closing ? (root.clock - root.closeAt > (2.5 - cell.centreDist) * 34 ? 0 : 1)
                            : (root.clock - root.openAt > 60 + cell.centreDist * 46 ? 1 : 0)
                        stiffness: root.closing ? 420 : 240
                        damping: root.closing ? 1 : 0.58
                        eps: 0.002
                    }

                    CapsuleSpring {
                        id: sel

                        engine: root

                        target: cell.focused ? 1 : 0
                        stiffness: 320
                        damping: 0.78
                        eps: 0.002
                    }

                    // magnified next to the focus, and a pop when it takes it
                    CapsuleSpring {
                        id: popS

                        engine: root

                        target: root.focusIndex >= 0 && Math.abs(root.focusIndex - cell.index) === 1 ? 1.06 : 1
                        value: 1
                        stiffness: 380
                        damping: 0.4
                        eps: 0.0005
                    }

                    Item {
                        id: face

                        x: (cell.width - width) / 2
                        width: wideS.value
                        height: root.capH
                        scale: popS.value * Math.max(0, appearS.value)
                        transformOrigin: Item.Center

                        // the lens: a round bead that stretches with the slot
                        Item {
                            parent: beads
                            x: cell.x + face.x
                            width: face.width
                            height: root.lensD + (root.pillH - root.lensD) * cell.s
                            y: (root.capH - height) / 2
                            scale: face.scale
                            opacity: cell.opacity * (1 - Math.max(cell.s, cell.covered))

                            Solid {
                                tone: dye(0.1)
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            // the label grows in with the pill instead of spilling past it
                            clip: true
                            sourceComponent: contentComp
                            property color ink: root.mix(Base16.base05, Theme.onAccent, Math.max(cell.s, cell.covered) * (1 - alarmOn.value * (cell.armed ? 1 : 0)))
                        }

                        // the solid part of the alarm drains from the right, a round end first
                        Item {
                            readonly property real full: cell.fired ? 1 : cell.armed ? root.remaining / 3 : 0

                            visible: cell.armed
                            width: root.pillH + (parent.width - root.pillH) * full
                            height: root.pillH
                            y: (root.capH - height) / 2
                            opacity: Math.min(1, full * 12)

                            Solid {
                                tone: root.alarm
                            }

                            Item {
                                width: parent.width
                                height: root.capH
                                y: -parent.y
                                clip: true

                                Loader {
                                    property color ink: Theme.onAccent

                                    width: face.width
                                    height: face.height
                                    sourceComponent: contentComp
                                }
                            }
                        }
                    }

                    Component {
                        id: contentComp

                        Item {
                            readonly property color ink: parent ? parent.ink : "white"

                            Text {
                                x: root.lensD / 2 + (root.pillH * 0.48 - root.lensD / 2) * cell.s - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: -9 * root.k * (1 - cell.s)
                                text: cell.modelData.glyph
                                color: parent.ink
                                font.family: Theme.iconFamily
                                font.pixelSize: Math.round((32 + 4 * cell.s) * root.k)
                            }

                            // the key that runs it, until the chip on the pill says so
                            Text {
                                x: (root.lensD - width) / 2
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: 24 * root.k
                                text: cell.modelData.letter
                                color: parent.ink
                                opacity: 0.8 * (1 - Math.max(cell.s, cell.covered))
                                font.family: root.mono
                                font.pixelSize: Math.round(15 * root.k)
                                font.weight: Font.Bold
                            }

                            Text {
                                x: root.pillH * 0.9
                                anchors.verticalCenter: parent.verticalCenter
                                text: cell.label
                                color: parent.ink
                                opacity: cell.s * cell.s
                                font: labelMetrics.font
                            }

                            Rectangle {
                                x: face.width - cell.chipD - (root.pillH - cell.chipD) / 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: cell.chipD
                                height: width
                                radius: width / 2
                                opacity: cell.s
                                color: Qt.alpha(parent.ink, 0.16)
                                scale: cell.armed ? 1 + tick.value * 0.25 : 1

                                Text {
                                    anchors.centerIn: parent
                                    text: cell.armed && !cell.fired ? root.second : cell.modelData.letter
                                    color: parent.parent.ink
                                    font.family: cell.armed && !cell.fired ? root.sans : root.mono
                                    font.pixelSize: Math.round((cell.armed && !cell.fired ? 22 : 16) * root.k)
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: if (containsMouse && root.pendingIndex < 0) root.setFocus(cell.index)
                        onClicked: root.activate(cell.index)
                    }
                }
            }
        }

        // the keys, on a piece of their own: no colour reads on every wallpaper
        GlassPiece {
            id: foot

            readonly property var armed: root.pendingIndex >= 0 ? root.actions[root.pendingIndex] : null

            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.cy + root.capH / 2 + 22 * root.k
            width: hints.width + 48 * root.k
            height: Math.round(46 * root.k)
            opacity: Math.max(0, Math.min(1, shown.value))

            Row {
                id: hints

                anchors.centerIn: parent
                spacing: 26 * root.k

                Repeater {
                    model: foot.armed ? [[foot.armed.letter, `again ${foot.armed.now}`], ["Esc", "cancels"]] : [["← →", "move"], ["Enter", "run"], ["Esc", "close"]]

                    Row {
                        id: hint

                        required property var modelData

                        spacing: 9 * root.k

                        Text {
                            text: hint.modelData[0]
                            color: foot.armed ? root.alarm : root.accent
                            font.family: root.sans
                            font.pixelSize: Math.round(17 * root.k)
                            font.weight: Font.Bold
                        }

                        Text {
                            text: hint.modelData[1]
                            color: Base16.base05
                            font.family: root.sans
                            font.pixelSize: Math.round(17 * root.k)
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        openAt = clock;
        wake();
    }
}
