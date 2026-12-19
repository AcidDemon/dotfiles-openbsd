import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.bar
import qs.theme
import "../launcher/styles/launchpad"

// The launcher's look: a clock where the query goes, the actions as app tiles, the Day Board's zones beside them.
PanelWindow {
    id: root

    required property ShellScreen modelData
    readonly property bool big: width >= 3400 && height >= 1300
    readonly property real k: big ? 1 : 0.68
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Theme.light ? Base16.subtext1 : Base16.subtext0
    readonly property color alarm: Base16.base08
    // what is left of a tile that sank back; light themes need more of it to stay legible
    readonly property real faded: Theme.light ? 0.4 : 0.22
    readonly property var actions: [
        { name: "lock", text: "Lock", key: Qt.Key_L, letter: "L", glyph: 0xF033E, tone: Base16.base0C, detail: "screen only" },
        { name: "logout", text: "Log out", key: Qt.Key_E, letter: "E", glyph: 0xF0343, tone: Base16.base0E, detail: "windows close" },
        { name: "suspend", text: "Suspend", key: Qt.Key_U, letter: "U", glyph: 0xF0594, tone: Base16.base0D, detail: "to memory" },
        { name: "hibernate", text: "Hibernate", key: Qt.Key_H, letter: "H", glyph: 0xF0717, tone: Base16.sapphire, detail: "to disk" },
        { name: "reboot", text: "Reboot", key: Qt.Key_R, letter: "R", glyph: 0xF0709, tone: Base16.base09, detail: "and come back", guarded: true },
        { name: "shutdown", text: "Shut down", key: Qt.Key_S, letter: "S", glyph: 0xF0425, tone: Base16.base08, detail: "everything off", guarded: true }
    ]
    readonly property var sections: [
        { title: "Session", note: "you come back to it" },
        { title: "Sleep", note: "the session stays" },
        { title: "Power", note: "waits 3 s, press again for now" }
    ]
    // tiles, gaps and how far the neighbours step aside
    readonly property real tw: 400 * k
    readonly property real th: 340 * k
    readonly property real tg: 24 * k
    readonly property real sg: 120 * k
    readonly property real push: 26 * k
    readonly property real ic: 168 * k
    readonly property real sectionW: 2 * tw + tg
    readonly property real bandW: 3 * sectionW + 2 * sg
    readonly property real zoneW: big ? 800 : (bandW - sg) / 2
    readonly property real zoneH: big ? th + 50 * k : 250

    property int focusIndex: 0
    property int armed: -1
    // the countdown, 1 down to 0 over three seconds
    property real left: 1
    property int pressed: -1
    property bool opened: false
    property bool closing: false
    property string after: ""

    property date now: clock.date
    property real uptime: 0
    property string host: ""
    property string kernel: ""
    property string load: ""
    readonly property int windows: Niri.windows.length

    function px(size) {
        return Math.max(13, Math.round(size * k));
    }

    function span(seconds) {
        const d = Math.floor(seconds / 86400), h = Math.floor(seconds % 86400 / 3600), m = Math.floor(seconds % 3600 / 60);
        return d > 0 ? `${d}d ${h}h` : h > 0 ? `${h}h ${m}m` : `${m}m`;
    }

    function close(then) {
        if (closing) return;
        after = then ?? "";
        closing = true;
        shut.start();
    }

    // a guarded tile stays red while the stage leaves
    function fire(i) {
        drain.stop();
        pressed = i;
        close(actions[i].name);
    }

    function arm(i) {
        armed = i;
        focusIndex = i;
        left = 1;
        drain.restart();
    }

    function cancel() {
        armed = -1;
        drain.stop();
        left = 1;
    }

    function activate(i) {
        if (closing) return;
        if (armed >= 0 && armed !== i) cancel();
        if (!actions[i].guarded) fire(i);
        else if (armed === i) fire(i);
        else arm(i);
    }

    // one key, autorepeat already left out; true when it was ours
    function press(key) {
        if (closing) return true;
        const hit = actions.findIndex(a => a.key === key);
        if (hit >= 0) {
            activate(hit);
            return true;
        }
        // during a countdown every other key only cancels; Enter would otherwise arm it again
        if (armed >= 0) {
            cancel();
            return true;
        }
        const n = actions.length;
        if (key === Qt.Key_Escape) close("");
        else if (key === Qt.Key_Right || key === Qt.Key_Tab) focusIndex = (focusIndex + 1) % n;
        else if (key === Qt.Key_Left || key === Qt.Key_Backtab) focusIndex = (focusIndex + n - 1) % n;
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) activate(focusIndex);
        else return false;
        return true;
    }

    function tileX(i) {
        return Math.floor(i / 2) * (sectionW + sg) + (i % 2) * (tw + tg);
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

    NumberAnimation {
        id: drain

        target: root
        property: "left"
        from: 1
        to: 0
        duration: 3000
        onFinished: if (root.armed >= 0 && root.left <= 0.001) root.fire(root.armed)
    }

    Timer {
        id: shut

        // the chosen tile dips first, then the stage leaves
        interval: root.pressed >= 0 ? 260 : 160
        onTriggered: {
            const name = root.after;
            Power.open = false;
            if (name !== "") Power.run(name);
        }
    }

    FileView {
        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)
        path: `${Tools.proc}/uptime`
        onLoaded: root.uptime = parseFloat(text())
    }

    FileView {
        path: `${Tools.proc}/hostname`
        onLoaded: root.host = text().trim()
    }

    FileView {
        path: `${Tools.proc}/loadavg`
        onLoaded: root.load = text().split(" ").slice(0, 3).join("  ")
    }

    FileView {
        path: `${Tools.proc}/osrelease`
        onLoaded: root.kernel = text().trim()
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Item {
        id: scene

        anchors.fill: parent

        // the dim over the blurred desktop
        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base00, 0.64) : Qt.alpha(Theme.crust, 0.77)
            opacity: root.opened && !root.closing ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.closing ? 160 : 240
                    easing.type: root.closing ? Easing.InCubic : Easing.OutCubic
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.armed >= 0 ? root.cancel() : root.close("")
            }
        }

        Item {
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                // holding a guarded key lets its countdown run out
                if (event.isAutoRepeat || root.press(event.key)) event.accepted = true;
            }
        }

        // closing scales the whole stage towards you while it fades, as the launcher does
        Item {
            id: stage

            anchors.fill: parent
            opacity: root.closing ? 0 : 1
            transform: Scale {
                origin.x: stage.width / 2
                origin.y: stage.height * 0.45
                xScale: root.closing ? 1.045 : 1
                yScale: xScale

                Behavior on xScale {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: root.pressed >= 0 ? 100 : 0 }
                    NumberAnimation { duration: 160; easing.type: Easing.InCubic }
                }
            }

            Item {
                id: header

                readonly property real q: root.big ? 128 : 84
                readonly property bool counting: root.armed >= 0
                readonly property var act: root.actions[counting ? root.armed : root.focusIndex]

                y: root.big ? 116 : 84
                width: parent.width
                height: q * 1.3
                opacity: root.opened ? 1 : 0
                transform: Translate {
                    y: root.opened ? 0 : -14

                    Behavior on y {
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }
                }

                Behavior on opacity {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }

                Row {
                    id: line

                    anchors.centerIn: parent

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 2
                        text: String.fromCodePoint(header.counting ? header.act.glyph : 0xF0425)
                        size: header.q * 0.42
                        color: header.counting ? root.alarm : Theme.accClock
                    }

                    Item {
                        width: header.q * 0.32
                        height: 1
                    }

                    // the clock and the countdown share the place of the query and cross-fade
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: header.counting ? count.implicitWidth : time.implicitWidth
                        height: header.q * 1.2

                        Behavior on width {
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }

                        Text {
                            id: time

                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatTime(root.now, "hh:mm")
                            opacity: header.counting ? 0 : 1
                            scale: header.counting ? 0.94 : 1
                            transformOrigin: Item.Left
                            color: root.ink
                            font.family: Theme.fontFamily
                            font.pixelSize: header.q
                            font.weight: Font.Thin
                            font.letterSpacing: -header.q * 0.02

                            Behavior on opacity {
                                NumberAnimation { duration: 180 }
                            }

                            Behavior on scale {
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }
                        }

                        Row {
                            id: count

                            anchors.verticalCenter: parent.verticalCenter
                            opacity: header.counting ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 180 }
                            }

                            Text {
                                text: `${header.act.text} in `
                                color: root.ink
                                font.family: Theme.fontFamily
                                font.pixelSize: header.q
                                font.weight: Font.Thin
                                font.letterSpacing: -header.q * 0.02
                            }

                            Text {
                                text: (root.left * 3).toFixed(1)
                                color: root.alarm
                                font.family: Theme.fontFamily
                                font.pixelSize: header.q
                                font.weight: Font.Thin
                                font.letterSpacing: -header.q * 0.02
                            }
                        }
                    }
                }

                Column {
                    anchors {
                        left: line.right
                        leftMargin: header.q * 0.4
                        verticalCenter: line.verticalCenter
                    }
                    spacing: 10 * root.k

                    Row {
                        spacing: header.q * 0.08

                        Txt {
                            text: header.counting ? (root.windows > 0 ? `${root.windows} windows` : "the session") : `up ${root.span(root.uptime)}`
                            font.pixelSize: header.q * 0.19
                        }

                        Txt {
                            text: header.counting ? "will close" : root.windows > 0 ? `· ${root.windows} windows` : `· ${root.host}`
                            font.pixelSize: header.q * 0.19
                            font.weight: Font.Normal
                            color: Theme.fgDim
                        }
                    }

                    Row {
                        spacing: header.q * 0.11

                        Kbd {
                            key: header.counting ? header.act.letter : "↵"
                            label: header.counting ? "now" : header.act.text.toLowerCase()
                            size: header.q * 0.12
                        }

                        Kbd {
                            key: "Esc"
                            label: header.counting ? "cancel" : "close"
                            size: header.q * 0.12
                        }
                    }
                }
            }

            // the band, and on the ultrawide the two zones either side of it
            Item {
                id: row

                readonly property real tilesTop: 50 * root.k

                x: (parent.width - width) / 2
                y: root.big ? 640 : 300
                width: root.big ? root.bandW + 2 * (root.zoneW + 150) : root.bandW
                height: tilesTop + root.th

                Item {
                    id: band

                    x: root.big ? root.zoneW + 150 : 0
                    width: root.bandW
                    height: parent.height

                    Repeater {
                        model: root.sections

                        delegate: Item {
                            id: head

                            required property var modelData
                            required property int index
                            readonly property bool hot: root.armed >= 0 && Math.floor(root.armed / 2) === index
                            property real intro: 0

                            x: index * (root.sectionW + root.sg)
                            width: root.sectionW
                            height: row.tilesTop
                            opacity: intro * (root.armed >= 0 && !hot ? 0.45 : 1)

                            Behavior on opacity {
                                NumberAnimation { duration: 200 }
                            }

                            SequentialAnimation on intro {
                                PauseAnimation { duration: 80 + head.index * 110 }
                                NumberAnimation { to: 1; duration: 420; easing.type: Easing.OutCubic }
                            }

                            Txt {
                                id: title

                                x: 18 * root.k
                                text: head.modelData.title
                                font.pixelSize: root.px(20)
                                font.weight: Font.DemiBold
                                color: head.hot ? root.alarm : Theme.fg
                            }

                            Txt {
                                anchors {
                                    left: title.right
                                    leftMargin: 12 * root.k
                                    baseline: title.baseline
                                }
                                text: head.modelData.note
                                font.pixelSize: root.px(16)
                                font.weight: Font.Normal
                                color: Theme.fgDim
                            }

                            // the rule draws itself in from the left
                            Rectangle {
                                y: title.height + 12 * root.k
                                width: parent.width * head.intro
                                height: 1
                                color: head.hot ? Qt.alpha(root.alarm, 0.6) : Qt.alpha(Theme.fg, 0.14)
                            }
                        }
                    }

                    Repeater {
                        model: root.actions

                        delegate: Tile {}
                    }
                }

                Zone {
                    visible: root.big
                    x: 0
                    y: 0
                    from: -1
                    title: "Signed in"
                    note: root.host
                    body: who
                }

                Zone {
                    visible: root.big
                    x: parent.width - width
                    y: 0
                    from: 1
                    title: "This machine"
                    note: root.kernel
                    body: machine
                }
            }

            // the laptop has no room at the ends, so the zones sit under the band
            Row {
                visible: !root.big
                x: (parent.width - width) / 2
                y: row.y + row.height + 150 * root.k
                spacing: root.sg

                Zone {
                    from: -1
                    title: "Signed in"
                    note: root.host
                    body: who
                }

                Zone {
                    from: 1
                    title: "This machine"
                    note: root.kernel
                    body: machine
                }
            }
        }
    }

    Component {
        id: who

        Item {
            Rectangle {
                id: avatar

                x: 24 * root.k
                y: 24 * root.k
                width: 64 * root.k
                height: width
                radius: width / 2
                color: Theme.accClock

                Txt {
                    anchors.centerIn: parent
                    text: (Quickshell.env("USER") ?? "?").charAt(0)
                    font.pixelSize: root.px(30)
                    font.weight: Font.Normal
                    color: Theme.onAccent
                }
            }

            Column {
                anchors {
                    left: avatar.right
                    leftMargin: 18 * root.k
                    verticalCenter: avatar.verticalCenter
                }

                Text {
                    text: Quickshell.env("USER") ?? ""
                    color: root.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(48)
                    font.weight: Font.Thin
                }

                Txt {
                    text: `on ${root.host} · ${Niri.active ? "niri" : "wayland"}`
                    font.pixelSize: root.px(14)
                    font.weight: Font.Normal
                    color: root.soft
                }
            }

            Rows {
                anchors.bottom: parent.bottom
                rows: [
                    [0xF05B5, "Open windows", root.windows > 0 ? `${root.windows}` : "none", root.armed >= 0 && root.windows > 0],
                    [0xF0386, "Playing", Mpris.players.values[0]?.trackTitle || "nothing", false],
                    [0xF0E6E, "Signed in", root.span(root.uptime) + " ago", false],
                    [0xF033E, "Lock", "L, then back with your key", false]
                ]
            }
        }
    }

    Component {
        id: machine

        Item {
            Row {
                x: 24 * root.k
                y: 18 * root.k
                spacing: 12 * root.k

                Text {
                    text: root.span(root.uptime)
                    color: root.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(72)
                    font.weight: Font.Thin
                }

                Txt {
                    anchors.baseline: parent.children[0].baseline
                    text: "up"
                    font.pixelSize: root.px(26)
                    font.weight: Font.Light
                    color: root.soft
                }
            }

            Rows {
                anchors.bottom: parent.bottom
                rows: [
                    [0xF0E6E, "Booted", Qt.formatDateTime(new Date(root.now.getTime() - root.uptime * 1000), "ddd hh:mm"), false],
                    [0xF0EB2, "Kernel", root.kernel, false],
                    [0xF0EE0, "Load", root.load, false],
                    [0xF0709, "Reboot", root.armed === 4 ? "in " + (root.left * 3).toFixed(1) + " s" : "waits 3 s", root.armed === 4]
                ]
            }
        }
    }

    // icon, label, value; a hot row turns red
    component Rows: Column {
        property var rows: []

        x: 24 * root.k
        width: parent.width - 48 * root.k
        bottomPadding: 22 * root.k
        spacing: 8 * root.k

        Repeater {
            model: parent.rows

            delegate: Item {
                required property var modelData

                width: parent.width
                height: root.px(16) * 1.5

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(parent.modelData[0])
                    size: root.px(15)
                    color: parent.modelData[3] ? root.alarm : root.soft
                }

                Txt {
                    x: 30 * root.k
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    font.pixelSize: root.px(15)
                    font.weight: Font.Normal
                    color: root.soft
                }

                Txt {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[2]
                    font.pixelSize: root.px(15)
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
        property real intro: 0

        width: root.zoneW
        height: row.tilesTop + root.zoneH
        opacity: intro
        transform: Translate { x: zone.from * 70 * root.k * (1 - zone.intro) }

        SequentialAnimation on intro {
            PauseAnimation { duration: 260 }
            NumberAnimation { to: 1; duration: 520; easing.type: Easing.OutCubic }
        }

        Txt {
            id: label

            x: 18 * root.k
            text: zone.title
            font.pixelSize: root.px(20)
            font.weight: Font.DemiBold
        }

        Txt {
            anchors {
                left: label.right
                leftMargin: 12 * root.k
                baseline: label.baseline
            }
            text: zone.note
            font.pixelSize: root.px(16)
            font.weight: Font.Normal
            color: Theme.fgDim
        }

        Rectangle {
            y: label.height + 12 * root.k
            width: parent.width
            height: 1
            color: Qt.alpha(Theme.fg, 0.14)
        }

        Rectangle {
            y: row.tilesTop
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

    component Tile: Item {
        id: tile

        required property var modelData
        required property int index
        readonly property bool selected: root.focusIndex === index
        readonly property bool hot: root.armed === index
        readonly property color tone: hot ? root.alarm : Theme.accClock
        // springs, as in the classic menu: the plate grows, the icon pops a little later and further
        property real grow: selected ? 1 : 0
        property real pop: selected ? 1 : 0
        property real shift: root.focusIndex < 0 || selected ? 0 : index < root.focusIndex ? -root.push : root.push
        property real sink: root.armed >= 0 && !hot ? 1 : 0
        property real dip: root.pressed === index ? 1 : 0
        property real beat: 0
        property real intro: 0

        x: root.tileX(index) + shift
        y: row.tilesTop + 50 * root.k * (1 - intro) + 34 * root.k * sink
        z: selected ? 2 : 0
        width: root.tw
        height: root.th
        opacity: Math.min(1, intro) * (1 - (1 - root.faded) * sink)
        scale: (0.72 + 0.28 * intro) * (1 + 0.1 * grow + 0.035 * beat) * (1 - 0.14 * sink) * (1 - 0.06 * dip)

        Behavior on grow {
            NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }

        Behavior on pop {
            NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
        }

        Behavior on shift {
            NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }

        Behavior on sink {
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }

        Behavior on dip {
            NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
        }

        // the cascade on open: left to right, each tile springing up into place
        SequentialAnimation on intro {
            PauseAnimation { duration: 120 + tile.index * 55 }
            NumberAnimation { to: 1; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        }

        // a heartbeat a second while the countdown runs
        SequentialAnimation on beat {
            running: tile.hot
            loops: Animation.Infinite

            NumberAnimation { to: 1; duration: 130; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 420; easing.type: Easing.InOutSine }
            PauseAnimation { duration: 450 }
        }

        onHotChanged: if (!hot) beat = 0
        onSelectedChanged: if (selected && intro >= 1) wobble.restart()

        // the icon shakes itself awake when focus lands on it
        SequentialAnimation {
            id: wobble

            NumberAnimation { target: icon; property: "rotation"; to: -9; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: 6; duration: 120; easing.type: Easing.InOutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: -3; duration: 110; easing.type: Easing.InOutQuad }
            NumberAnimation { target: icon; property: "rotation"; to: 0; duration: 130; easing.type: Easing.OutQuad }
        }

        // a pool of light on the floor under the tile in focus
        RectangularShadow {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.8
            width: parent.width * 0.78
            height: parent.height * 0.36
            radius: height / 2
            offset.y: 26 * root.k
            blur: 70 * root.k
            spread: 0
            color: Qt.alpha(tile.tone, Theme.light ? 0.35 : 0.5)
            opacity: Math.max(0, Math.min(1, tile.grow)) * (0.75 + 0.25 * tile.beat)
            visible: opacity > 0.01
        }

        Rectangle {
            id: plate

            anchors.fill: parent
            radius: (26 + 14 * tile.grow) * root.k
            color: Qt.alpha(tile.tone, 0.16)
            border.width: 3
            border.color: tile.tone
            opacity: Math.max(0, Math.min(1, tile.grow))

            Behavior on color {
                ColorAnimation { duration: 200 }
            }

            // what is left of the countdown, draining towards the floor
            Item {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * (tile.hot ? root.left : 0)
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
            id: well

            anchors.horizontalCenter: parent.horizontalCenter
            y: 34 * root.k - 4 * root.k * tile.pop
            width: root.ic
            height: root.ic
            radius: root.ic * 0.26
            color: Qt.alpha(Theme.fg, Theme.light ? 0.07 : 0.09)
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.08)

            Glyph {
                id: icon

                anchors.centerIn: parent
                text: String.fromCodePoint(tile.modelData.glyph)
                size: root.ic * 0.42
                color: tile.hot ? root.alarm : tile.modelData.tone
                scale: 1 + 0.2 * tile.pop
            }

            Rectangle {
                id: badge

                x: -width * 0.3
                y: -width * 0.3
                width: Math.max(24, 44 * root.k)
                height: width
                radius: width / 2
                color: tile.selected ? tile.tone : Theme.light ? Base16.base00 : Base16.base02
                border.width: tile.selected ? 0 : 1
                border.color: Qt.alpha(Theme.fg, 0.25)
                scale: 1 + 0.15 * tile.pop

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Txt {
                    anchors.centerIn: parent
                    text: tile.modelData.letter
                    font.pixelSize: parent.width * 0.5
                    font.weight: Font.Bold
                    color: tile.selected ? Theme.onAccent : Theme.fg
                }
            }
        }

        Rectangle {
            id: chip

            anchors.horizontalCenter: parent.horizontalCenter
            y: well.y + root.ic + 22 * root.k
            width: name.implicitWidth + root.px(20) * 1.2
            height: name.implicitHeight + root.px(20) * 0.3
            radius: height / 2
            color: tile.selected ? tile.tone : "transparent"

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            Txt {
                id: name

                anchors.centerIn: parent
                text: tile.modelData.text
                font.pixelSize: root.px(20)
                font.weight: tile.selected ? Font.Bold : Font.Medium
                color: tile.selected ? Theme.onAccent : root.ink
            }
        }

        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: chip.y + chip.height + 6 * root.k
            text: tile.hot ? `${(root.left * 3).toFixed(1)} s · ${tile.modelData.letter} again now` : tile.modelData.name === "logout" && root.windows > 0 ? `${root.windows} windows close` : tile.modelData.detail
            font.pixelSize: root.px(16)
            font.weight: Font.Normal
            color: tile.hot ? root.alarm : tile.selected ? Theme.fg : Theme.fgDim
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: if (root.armed < 0) root.focusIndex = tile.index
            onClicked: root.activate(tile.index)
        }
    }
}
