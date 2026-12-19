import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.bar
import qs.theme
import "../switcher/Ring.js" as Ring
import "Reels.js" as Reels

// One desktop dressed in the chosen styles; the alternatives for each part stand on a ring at the part's own place.
PanelWindow {
    id: root

    required property var machine

    // a 32:9 screen has its own layout; the desktop in the middle always has the shape of the screen
    readonly property bool wide: width > height * 2.9
    readonly property real unit: (wide ? height / 1440 : Math.min(width / 2048, height / 1280)) || 1
    readonly property real textSize: Math.max(14, 15 * unit)
    // the pictures are only held while the machine is open; it has the size of the screen a moment later
    readonly property bool loaded: machine.open && width > 200

    // where the front pictures stand: middle and size, in units of a 5120x1440 or a 2048x1280 screen
    readonly property var plan: {
        const w = width / unit, middle = w / 2, deskHeight = wide ? 675 : 625;
        const deskWidth = deskHeight * width / Math.max(1, height);
        // the launcher and the notifications stand in the middle of the room beside the desktop
        const side = (w - deskWidth) / 4, sideWidth = wide ? 780 : 2 * side - 80;
        return wide ? {
            desk: [middle, 150 + deskHeight / 2, deskWidth, deskHeight],
            launcher: [side, 800, sideWidth, 540],
            notifications: [w - side, 800, sideWidth - 140, 540],
            lock: [middle - 780, 1090, 400, 250],
            power: [middle + 780, 1090, 400, 250]
        } : {
            desk: [middle, 100 + deskHeight / 2, deskWidth, deskHeight],
            launcher: [side, 545, sideWidth, 400],
            notifications: [w - side, 545, sideWidth, 400],
            lock: [middle - 440, 1045, 360, 225],
            power: [middle + 440, 1045, 360, 225]
        };
    }

    function spotOf(name) {
        return Qt.point(plan[name][0] * unit, plan[name][1] * unit);
    }

    function sizeOf(name) {
        return Qt.size(plan[name][2] * unit, plan[name][3] * unit);
    }

    // the switcher's light and material
    readonly property real gloss: 0.45
    readonly property real edge: 0.5
    readonly property real shadow: 0.43
    readonly property real reflect: 0.21
    readonly property real floorOpacity: 0.62
    readonly property real floorAt: lockWheel.spot.y + lockWheel.focal * lockWheel.across * lockWheel.grow * 0.56 / (1 + lockWheel.back)
    readonly property alias behind: behindAll

    readonly property var wheels: [barWheel, launcherWheel, notificationsWheel, lockWheel, powerWheel]
    readonly property var look: wheels.map(w => w.style)
    readonly property bool turning: wheels.some(w => w.turning)
    readonly property var built: [BarStyle.styles, machine.launcher.styles, Notifs.styles, SessionStyle.lockFiles, SessionStyle.powerFiles].map(s => Object.keys(s))
    property int base: 0
    // -1 turns all of them together
    property int selected: -1
    readonly property int matching: Reels.matches(look, base)

    property bool spinning: false
    property int nextBase: 0
    property bool keepAfterSpin: false

    // the theme a spin landed on, applied with the rest
    property string theme: ""
    property string nextTheme: ""
    readonly property string activeTheme: Themes.list.find(t => t.name === Base16.scheme)?.id ?? ""
    readonly property var spunTheme: Themes.list.find(t => t.id === theme) ?? null
    readonly property var frame: (spunTheme ?? Themes.list.find(t => t.id === activeTheme))?.colors
        ?? ({ borderFrom: Base16.base0D, borderTo: Base16.base0E, base02: Base16.base02, base05: Base16.base05, crust: Base16.crust })
    property string wallpaper: ""

    // everything that moves follows this clock, in milliseconds
    property real now: 0
    property real openedAt: 0
    property real calmAt: 0
    // the drawings are made in these colours; what is in sight comes first, the rest a moment later
    property var drawColors
    property bool warm: false
    readonly property real entered: Reels.travel((now - openedAt) / 650, 0.05)
    // the desktop shows the notifications while their ring is chosen, else the launcher
    property real notificationsShown: 0
    property real lockShown: 0
    property real powerShown: 0

    readonly property var colors: {
        const b = spunTheme?.colors ?? Base16;
        const light = (spunTheme ?? Base16).polarity === "light", muted = (spunTheme ?? Base16).muted;
        const mix = (a, c, amount) => Qt.tint(a, Qt.alpha(c, amount));
        return {
            light: light,
            muted: muted,
            b00: b.base00,
            b02: b.base02,
            b03: b.base03,
            b04: b.base04,
            mantle: b.mantle,
            crust: b.crust,
            text: b.base05,
            dim: b.subtext0,
            red: b.base08,
            orange: b.base09,
            yellow: b.base0A,
            green: b.base0B,
            acc: b.base0D,
            // some themes use their accent for both
            blueA: Qt.colorEqual(b.sapphire, b.base0D) ? b.pink : b.sapphire,
            purple: b.base0E,
            onacc: light || muted ? "white" : b.crust,
            glass: Qt.alpha(b.base00, 0.93),
            rail: Qt.alpha(b.crust, 0.78),
            sheet: mix(b.crust, b.base00, 0.96),
            well: Qt.alpha(b.base02, 0.6),
            well2: b.base02,
            dial: mix(b.base00, b.base02, 0.7),
            line: mix(b.base00, b.subtext0, 0.62),
            edge: Qt.alpha(b.base04, 0.75),
            tick: Qt.alpha(b.base04, 0.85),
            tick2: Qt.alpha(b.subtext0, 0.45),
            island: light ? b.base02 : Qt.darker(b.crust, 1.5),
            islandtext: b.base05,
            idim: light ? b.subtext0 : b.overlay1,
            iwell: light ? b.base04 : b.base02,
            ired: mix(b.base02, b.base08, 0.2),
            redwell: mix(b.base02, b.base08, 0.3),
            nowband: mix(b.base00, b.base0D, 0.25),
            knob: "white",
            slab: Qt.alpha(mix(b.base00, muted ? b.base03 : b.base0E, 0.12), 0.9)
        };
    }

    // eases towards the target and lands on it, so nothing that follows it is worked out again on every frame
    function ease(value, target, ms) {
        return Math.abs(target - value) < 0.002 ? target : value + (target - value) * (1 - Math.exp(-ms / 90));
    }

    function advance(ms) {
        now += ms;
        notificationsShown = ease(notificationsShown, selected === 2 ? 1 : 0, ms);
        lockShown = ease(lockShown, selected === 3 ? 1 : 0, ms);
        powerShown = ease(powerShown, selected === 4 ? 1 : 0, ms);
        wheels.forEach(w => w.step(now, ms));
    }

    function physical(width, height) {
        return Qt.size(Math.round(width * devicePixelRatio), Math.round(height * devicePixelRatio));
    }

    function findWallpaper() {
        lister.exec([Tools.wallpaper, "list", "focused", theme || activeTheme]);
    }

    function begin() {
        const saved = [BarStyle.style, machine.launcher.style, Notifs.style, SessionStyle.lock, SessionStyle.power];
        wheels.forEach((w, i) => {
            w.held = false;
            w.reset(saved[i]);
        });
        base = Reels.baseOf(look);
        selected = -1;
        theme = "";
        spinning = false;
        keepAfterSpin = false;
        notificationsShown = lockShown = powerShown = 0;
        warm = false;
        warmer.restart();
        openedAt = now;
        calmAt = now + 900;
        findWallpaper();
    }

    function end() {
        wheels.forEach(w => w.reset(w.style));
        spinning = false;
        BarStyle.preview = "";
    }

    function wake() {
        calmAt = now + 700;
    }

    function turnTo(family, dir) {
        if (spinning || wheels.every(w => w.held)) return;
        base = family;
        wheels.filter(w => !w.held).forEach((w, i) => w.turn(Reels.families[family].styles[w.part], dir, 0, i * 70, 620));
    }

    function turnAll(dir) {
        turnTo(Reels.mod(base + dir, Reels.families.length), dir);
    }

    function turnOne(wheel, by) {
        if (!spinning) wheel.turn(wheel.list[Reels.mod(wheel.slot + by, wheel.count)], Math.sign(by), 0, 0, 620);
    }

    function turn(dir) {
        if (selected < 0) turnAll(dir);
        else turnOne(wheels[selected], dir);
    }

    function choose(index) {
        if (selected < 0) turnTo(index, 0);
        else if (!spinning) wheels[selected].turn(wheels[selected].list[index], 0, 0, 0, 620);
    }

    // round all of them and "all together", which is -1
    function pick(dir) {
        if (spinning) return;
        selected = Reels.mod(selected + 1 + dir, wheels.length + 1) - 1;
        wake();
    }

    function pickPart(part) {
        if (spinning) return;
        selected = selected === part ? -1 : part;
        wake();
    }

    function hold() {
        if (!spinning) wheels[selected].held = !wheels[selected].held;
    }

    function toggleDaily() {
        machine.saved.daily = !machine.saved.daily;
        machine.save();
    }

    function toggleTheme() {
        machine.saved.spinTheme = !machine.saved.spinTheme;
        machine.save();
        if (!machine.saved.spinTheme) theme = nextTheme = "";
    }

    function spin(wild) {
        if (spinning || wheels.every(w => w.held)) return;
        nextBase = Reels.otherFamily(base, Math.random);
        const landing = wild ? Reels.wildMix(built, Math.random) : Reels.families[nextBase].styles;
        if (wild) nextBase = -1;
        const others = Themes.list.filter(t => t.id !== activeTheme && t.id !== theme);
        nextTheme = machine.saved.spinTheme && others.length > 0 ? others[Math.floor(Math.random() * others.length)].id : "";
        selected = -1;
        spinning = true;
        wheels.filter(w => !w.held).forEach((w, i) => w.turn(landing[w.part], 1, 2 + Math.ceil(i / 2), i * 90, 1700 + i * 380));
    }

    function settle() {
        if (spinning) {
            spinning = false;
            base = nextBase < 0 ? Reels.baseOf(look) : nextBase;
            // saved before the theme it landed on redraws anything
            if (keepAfterSpin) return keep(nextTheme);
            theme = nextTheme;
        } else if (matching === 0) {
            base = Reels.baseOf(look);
        }
        BarStyle.preview = look[0];
    }

    function keep(spun = theme) {
        if (spinning) {
            keepAfterSpin = true;
            return;
        }
        BarStyle.setStyle(look[0]);
        machine.launcher.setStyle(look[1]);
        Notifs.setStyle(look[2]);
        SessionStyle.save(look[3], look[4]);
        if (spun !== "") Quickshell.execDetached([Tools.systemdRun, "--user", "--collect", "--quiet", "--", Tools.themeSwitch, spun]);
        machine.open = false;
    }

    // touchpads send many small deltas; returns what is left below a full step
    function scroll(rest, event, step) {
        rest += event.angleDelta.y || event.angleDelta.x;
        const steps = Math.trunc(rest / 120);
        for (let i = Math.abs(steps); i > 0; i--) step(-Math.sign(steps));
        return rest - steps * 120;
    }

    visible: machine.open
    onVisibleChanged: {
        stage.opacity = visible ? 1 : 0;
        if (visible) stage.forceActiveFocus();
        // the compositor closes it when its output goes away
        if (!visible) machine.open = false;
    }
    onTurningChanged: if (!turning && machine.open) settle()
    onColorsChanged: {
        warm = false;
        drawColors = colors;
        if (machine.open) warmer.restart();
    }
    onActiveThemeChanged: if (machine.open) findWallpaper()
    onThemeChanged: if (machine.open) findWallpaper()

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-styles"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Component.onCompleted: {
        drawColors = colors;
        if (machine.open) begin();
    }

    Connections {
        target: root.machine

        function onOpenChanged() {
            if (root.machine.open) root.begin();
            else root.end();
        }
    }

    Process {
        id: lister

        stdout: StdioCollector {
            onStreamFinished: {
                const rows = text.split("\n").map(line => line.split("\t")).filter(row => row.length === 3);
                root.wallpaper = (rows.find(row => row[1] === "1") ?? rows[0])?.[2] ?? "";
            }
        }
    }

    Timer {
        id: warmer

        interval: 900
        onTriggered: root.warm = true
    }

    FrameAnimation {
        running: root.visible && (root.turning || root.now < root.calmAt)
        onTriggered: root.advance(Math.min(50, frameTime * 1000))
    }

    component Hint: Row {
        id: hint

        property alias key: keyText.text
        property alias text: hintText.text
        property bool on: false

        signal clicked

        spacing: 8 * root.unit

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, keyText.implicitWidth + 16 * root.unit)
            height: Math.max(root.textSize + 12, 30 * root.unit)
            radius: height / 4
            color: hint.on ? root.colors.acc : Qt.alpha(root.colors.text, 0.12)

            Text {
                id: keyText

                anchors.centerIn: parent
                color: hint.on ? root.colors.onacc : root.colors.text
                font.family: Theme.fontFamily
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
            }

            MouseArea {
                anchors.fill: parent
                onClicked: hint.clicked()
            }
        }

        Txt {
            id: hintText

            anchors.verticalCenter: parent.verticalCenter
            color: root.colors.text
            font.pixelSize: root.textSize
        }
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true
        opacity: 0

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Keys.onPressed: event => {
            const families = Reels.families.length;
            if (event.key === Qt.Key_Escape) root.machine.open = false;
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.keep();
            else if (event.key === Qt.Key_Space) {
                if (!event.isAutoRepeat) root.spin(event.modifiers & Qt.ShiftModifier);
            } else if (root.spinning) return;
            else if ([Qt.Key_Up, Qt.Key_Left, Qt.Key_K, Qt.Key_H].includes(event.key)) root.turn(-1);
            else if ([Qt.Key_Down, Qt.Key_Right, Qt.Key_J, Qt.Key_L].includes(event.key)) root.turn(1);
            else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + families) root.choose(event.key - Qt.Key_1);
            else if (event.key === Qt.Key_Tab) root.pick(1);
            else if (event.key === Qt.Key_Backtab) root.pick(-1);
            else if (event.key === Qt.Key_M) root.turnTo(root.base, 0);
            else if (event.key === Qt.Key_F && root.selected >= 0) root.hold();
            else if (event.key === Qt.Key_D) root.toggleDaily();
            else if (event.key === Qt.Key_T) root.toggleTheme();
            else return;
            event.accepted = true;
        }

        Rectangle {
            anchors.fill: parent
            color: root.colors.crust
        }

        Image {
            id: backdrop

            anchors.fill: parent
            visible: false
            source: root.loaded && root.wallpaper !== "" ? "file://" + root.wallpaper : ""
            sourceSize.width: 480
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }

        MultiEffect {
            anchors.fill: parent
            source: backdrop
            blurEnabled: true
            blur: 1
            blurMax: 64
            autoPaddingEnabled: false
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(root.colors.crust, 0.45)
        }

        // the floor the reflections sit under
        Rectangle {
            y: root.floorAt
            width: parent.width
            height: Math.max(0, parent.height - y)
            color: root.colors.crust
            opacity: root.floorOpacity
        }

        Item {
            id: behindAll

            anchors.fill: parent
        }

        MouseArea {
            property real rest: 0

            anchors.fill: parent
            onClicked: root.pickPart(-1)
            onWheel: event => rest = root.scroll(rest, event, root.turnAll)
        }

        // the desktop in the middle, bent like the switcher's preview
        RingCard {
            id: desk

            property real rest: 0

            z: 30
            flatWidth: root.sizeOf("desk").width
            flatHeight: root.sizeOf("desk").height
            source: root.loaded ? root.wallpaper : ""
            arc: Ring.frontArc(flatWidth / Math.max(1, root.width), 57, 0.2)
            across: arc * flatHeight / flatWidth
            focal: Ring.focal(root.width, 57)
            back: 0.2
            centreX: root.spotOf("desk").x
            centreY: root.spotOf("desk").y
            selected: root.selected < 0
            colors: root.frame
            fade: root.entered
            gloss: root.gloss
            edge: root.edge
            shadow: root.shadow
            under: behindAll
            onClicked: root.pickPart(-1)
            onWheel: event => rest = root.scroll(rest, event, root.turnAll)

            Desk {
                anchors.fill: parent
                host: root
                cover: barWheel.front.height
            }
        }

        // on the same ring as the desktop, lying on its top edge; its front picture is the desktop's bar
        Wheel {
            id: barWheel

            part: 0
            host: root
            z: 31
            spot: Qt.point(desk.centreX, desk.centreY)
            // a little wider than the desktop, and the bar as high as it is on the screen with a strip of wallpaper below
            front: Qt.size(desk.flatWidth * 1.1, drawingHeight + 14 * root.unit)
            drawingHeight: desk.flatWidth * 1.1 * 64 / root.width
            focal: desk.focal
            arc: Ring.frontArc(front.width / Math.max(1, root.width), 57, 0.2)
            // over the desktop's border too
            rise: (desk.across - across) / 2 + 2 * desk.pad
            grow: 1
            // a lock screen has no bar
            shown: 1 - 0.75 * root.lockShown
            // its wallpaper continues the desktop's under it
            wallpaperArea: {
                const k = arc / front.width / (desk.arc / desk.flatWidth);
                return Qt.rect((front.width - desk.flatWidth / k) / 2, 2 * desk.pad * front.width / arc, desk.flatWidth / k, desk.flatHeight / k);
            }
            // small and close, so its neighbours stay on the screen
            scales: [1, 0.3, 0.2, 0.15]
            gap: 0.03
            reach: 1.5
            under: null
            labelAt: Qt.point(0.5, -0.25)
        }

        Wheel {
            id: launcherWheel

            part: 1
            host: root
            upright: true
            reach: 1.5
            spot: root.spotOf("launcher")
            front: root.sizeOf("launcher")
            labelAt: Qt.point(0.97, 0.96)
            labelCorner: Qt.point(1, 1)
        }

        Wheel {
            id: notificationsWheel

            part: 2
            host: root
            upright: true
            reach: 1.5
            spot: root.spotOf("notifications")
            front: root.sizeOf("notifications")
            labelAt: Qt.point(0.03, 0.96)
            labelCorner: Qt.point(0, 1)
        }

        Wheel {
            id: lockWheel

            part: 3
            host: root
            spot: root.spotOf("lock")
            front: root.sizeOf("lock")
            reflect: root.reflect
            reach: 1.9
            scales: root.wide ? [1, 0.56, 0.38, 0.3] : [1, 0.46, 0.32, 0.26]
            floorY: -across * grow * 0.56
            labelAt: Qt.point(0.5, 1.06)
            labelCorner: Qt.point(0.5, 0)
        }

        Wheel {
            id: powerWheel

            part: 4
            host: root
            spot: root.spotOf("power")
            front: root.sizeOf("power")
            reflect: root.reflect
            reach: 1.9
            scales: root.wide ? [1, 0.56, 0.38, 0.3] : [1, 0.46, 0.32, 0.26]
            floorY: -across * grow * 0.56
            labelAt: Qt.point(0.5, 1.06)
            labelCorner: Qt.point(0.5, 0)
        }

        // the families, or the styles of the chosen part; one click away
        Row {
            readonly property var names: root.selected < 0 ? Reels.families.map(f => f.name) : root.wheels[root.selected].list.map(s => Reels.label(root.selected, s))

            x: (root.width - width) / 2
            y: root.spotOf("desk").y + root.sizeOf("desk").height / 2 + 36 * root.unit
            z: 40
            spacing: 4 * root.unit
            opacity: root.entered

            Repeater {
                model: parent.names

                Rectangle {
                    id: choice

                    required property string modelData
                    required property int index
                    readonly property bool current: !root.spinning && (root.selected < 0 ? index === root.base && root.matching === 5
                        : index === Reels.mod(root.wheels[root.selected].slot, root.wheels[root.selected].count))
                    readonly property bool near: root.selected < 0 && !root.spinning && index === root.base && root.matching < 5

                    width: choiceText.implicitWidth + 24 * root.unit
                    height: 32 * root.unit
                    radius: height / 2
                    color: current ? Qt.alpha(root.colors.crust, 0.75) : choiceMouse.containsMouse ? Qt.alpha(root.colors.crust, 0.4) : "transparent"
                    border.width: current ? 1 : 0
                    border.color: Qt.alpha(root.colors.text, 0.12)

                    Txt {
                        id: choiceText

                        anchors.centerIn: parent
                        text: choice.modelData + (choice.near ? " ·" : "")
                        color: root.colors.text
                        font.pixelSize: root.textSize
                    }

                    MouseArea {
                        id: choiceMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.choose(choice.index)
                    }
                }
            }
        }

        Row {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 26 * root.unit
            }
            z: 40
            spacing: 18 * root.unit
            opacity: root.entered

            Hint {
                key: "Tab"
                text: root.selected < 0 ? "all parts" : Reels.parts[root.selected].toLowerCase()
                on: root.selected >= 0
                onClicked: root.pick(1)
            }

            Hint {
                key: root.selected === 1 || root.selected === 2 ? "↑↓" : "←→"
                text: "turn"
                onClicked: root.turn(1)
            }

            Hint {
                key: `1–${Reels.families.length}`
                text: root.selected < 0 ? "family" : "style"
            }

            Hint {
                visible: root.selected >= 0
                key: "F"
                text: "hold"
                on: root.wheels[root.selected]?.held ?? false
                onClicked: root.hold()
            }

            Hint {
                visible: root.matching < 5 && !root.spinning
                key: "M"
                text: "match all"
                onClicked: root.turnTo(root.base, 0)
            }

            Hint {
                key: "Space"
                text: "spin"
                onClicked: root.spin(false)
            }

            Hint {
                key: "⇧ Space"
                text: "wild mix"
                onClicked: root.spin(true)
            }

            Hint {
                key: "D"
                text: "daily"
                on: root.machine.saved.daily
                onClicked: root.toggleDaily()
            }

            Hint {
                key: "T"
                text: root.spinning ? "theme too" : root.spunTheme?.name ?? "theme too"
                on: root.machine.saved.spinTheme
                onClicked: root.toggleTheme()
            }

            Hint {
                key: "⏎"
                text: "keep"
                onClicked: root.keep()
            }

            Hint {
                key: "Esc"
                text: "close"
                onClicked: root.machine.open = false
            }
        }
    }
}
