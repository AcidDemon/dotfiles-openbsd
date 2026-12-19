import QtQuick
import QtQuick.Effects
import Quickshell
import qs.bar
import qs.theme
import "../launcher/styles/sidecar"

Item {
    id: root

    required property var ctx
    readonly property var g: {
        const compact = width < 3000;
        const m = compact
            ? { rail: 74, list: 520, stage: 940, pad: 44, head: 100, foot: 72, row: 88, R: 16, clock: 188, avatar: 104, cap: 46, art: 380, title: 76, cardH: 236, value: 64, gap: 20, subs: 17 }
            : { rail: 88, list: 640, stage: 3260, pad: 72, head: 116, foot: 84, row: 104, R: 20, clock: 236, avatar: 128, cap: 54, art: 760, title: 150, cardH: 300, cardW: 780, value: 104, gap: 28, subs: 23 };
        m.compact = compact;
        // the ultrawide gets most of its width as stage, the cards standing in a column beside the hero
        m.stage = Math.max(400, Math.min(m.stage, Math.floor(width * (compact ? 0.75 : 0.8)) - m.rail - m.list));
        m.sheet = m.rail + m.list + m.stage;
        return m;
    }
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color stageBg: Base16.base00
    readonly property color card: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02
    readonly property color accent: Theme.accClock
    readonly property color good: Base16.muted ? Theme.muteTone : Base16.base0B
    readonly property color warn: Base16.base0A
    readonly property color danger: Base16.base08
    readonly property color dangerText: Theme.light ? Base16.base08 : Qt.hsla(Base16.base08.hslHue, 0.63, 0.73, 1)
    readonly property color dangerInk: Theme.light ? Qt.rgba(1, 1, 1, 1) : Base16.base06
    readonly property color dim: Theme.fgDim
    readonly property color faint: Base16.overlay0
    readonly property var player: Sys.player
    readonly property var keys: [
        { name: "suspend", text: "Suspend", glyph: "\u{F04B2}", hue: Theme.sky, about: "Sleep, stays locked" },
        { name: "reboot", text: "Reboot", glyph: "\u{F0709}", hue: Base16.base0A, about: "Click again or wait 3 s", guarded: true },
        { name: "shutdown", text: "Shut down", glyph: "\u{F0425}", hue: Base16.base08, about: "Click again or wait 3 s", guarded: true }
    ]
    readonly property int hold: 3000

    readonly property date lockedAt: new Date()
    readonly property string clockText: Qt.formatTime(clock.date, "HH:mm")
    // "English (US)" shows as "us"; without a code in brackets the first word, so "German" stays "German"
    readonly property string layout: ctx.layoutCode
    property bool checking: false
    // red after a wrong password, back to the accent once it has been seen
    property real alarm: 0
    property real done: 0
    property int ghost: 0
    property real fall: 0
    property real kick: 0
    property real recoil: 0
    property real reach: 0
    property real breathe: 0
    property real wave: 0
    property int powerHover: -1
    property int mediaHover: -1
    property int armed: -1
    property real remaining: hold

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function hue(c) {
        return Base16.muted ? Theme.muteTone : c;
    }

    function submit() {
        if (checking || ctx.password === "" || ctx.unlocking) return;
        checking = true;
        ctx.submit();
    }

    function press(i) {
        const key = keys[i];
        if (!key.guarded) return Power.run(key.name);
        if (armed === i) return fire();
        armed = i;
        countdown.restart();
    }

    function fire() {
        const name = keys[armed].name;
        disarm();
        Power.run(name);
    }

    function disarm() {
        armed = -1;
        countdown.stop();
        remaining = hold;
    }

    function time(seconds) {
        const s = Math.max(0, Math.round(seconds));
        return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
    }

    onPowerHoverChanged: if (armed >= 0 && powerHover !== armed) disarm()

    Component.onCompleted: {
        input.forceActiveFocus();
        appear.start();
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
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
            root.ghost = root.ctx.password.length;
            failAnim.restart();
        }

        function onUnlockingChanged() {
            if (!root.ctx.unlocking) return;
            root.checking = false;
            root.disarm();
            appear.stop();
            leave.start();
        }

        function onPasswordChanged() {
            if (root.ctx.password.length === 0) return;
            kickAnim.restart();
            // typing again calms the red at once
            if (root.alarm > 0) {
                failAnim.stop();
                root.ghost = 0;
                root.fall = 0;
                root.recoil = 0;
                calm.restart();
            }
        }
    }

    NumberAnimation on breathe {
        from: 0
        to: 1
        duration: 3200
        loops: Animation.Infinite
        easing.type: Easing.SineCurve
    }

    NumberAnimation on wave {
        running: root.checking
        from: 0
        to: 1
        duration: 720
        loops: Animation.Infinite
    }

    NumberAnimation {
        id: countdown

        target: root
        property: "remaining"
        from: root.hold
        to: 0
        duration: root.hold
        onFinished: if (root.armed >= 0) root.fire()
    }

    component Sym: Text {
        property real size: 22

        color: Theme.fg
        font.family: Theme.iconFamily
        font.pixelSize: size
        renderType: Text.NativeRendering
        verticalAlignment: Text.AlignVCenter
    }

    component Label: Txt {
        textFormat: Text.PlainText
        font.weight: Font.Normal
    }

    component Hint: Row {
        id: hint

        property var keys: []
        property string label

        spacing: 8

        Repeater {
            model: hint.keys

            delegate: Kbd {
                required property string modelData

                y: (hint.height - height) / 2
                text: modelData
                fill: root.raised
            }
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
            font.pixelSize: 13
            color: root.dim
        }
    }

    component Roller: Item {
        id: roller

        required property int index
        readonly property string ch: root.clockText[index] ?? ""
        property string old: ""
        property real roll: 1
        property real rise: 0

        width: cur.implicitWidth
        height: root.g.clock * 0.9
        clip: true

        onChChanged: {
            if (old === "") {
                old = ch;
                return;
            }
            rollAnim.restart();
        }
        Component.onCompleted: old = ch

        SequentialAnimation {
            running: true

            PauseAnimation { duration: 160 + roller.index * 45 }
            NumberAnimation { target: roller; property: "rise"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        }

        SequentialAnimation {
            id: rollAnim

            NumberAnimation { target: roller; property: "roll"; from: 0; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
            ScriptAction { script: roller.old = roller.ch }
        }

        Title {
            id: prev

            y: -root.g.clock * 0.135 - roller.roll * roller.height
            visible: roller.roll < 1
            text: roller.old
            opacity: 1 - roller.roll
            font.pixelSize: root.g.clock
            font.features: ({ "tnum": 1 })
        }

        Title {
            id: cur

            y: -root.g.clock * 0.135 + (1 - roller.roll) * roller.height + (1 - roller.rise) * roller.height * 0.6
            text: roller.ch
            opacity: roller.rise
            color: roller.index > 2 ? root.accent : Theme.fg
            font.pixelSize: root.g.clock
            font.features: ({ "tnum": 1 })
        }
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

        // larger than the screen, so the blur's faded rim stays off screen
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
            brightness: Theme.light ? 0 : -0.1
            saturation: -0.1
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base00, 0.55) : Qt.alpha(Theme.crust, 0.35)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: input.forceActiveFocus()
        }
    }

    Item {
        id: sheet

        width: root.g.sheet
        height: parent.height

        Rectangle {
            id: stage

            x: root.g.rail + root.g.list
            z: 1
            width: root.g.stage
            height: parent.height
            color: root.stageBg
            topRightRadius: root.g.R
            bottomRightRadius: root.g.R
            transform: Translate {
                id: stageShift

                x: -(root.g.sheet + 140)
            }

            Rectangle {
                x: parent.width
                width: 120
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop { position: 0; color: Qt.alpha(Theme.crust, Theme.light ? 0.25 : 0.5) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.crust, 0) }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: input.forceActiveFocus()
            }

            Item {
                id: content

                property real drift: 14

                anchors.fill: parent
                opacity: 0
                transform: Translate { x: content.drift }

                Grid {
                    id: hero

                    readonly property real room: parent.height - root.g.pad - root.g.foot - (root.g.compact ? 2 * root.g.gap + root.g.cardH : root.g.gap)
                    readonly property real art: Math.min(root.g.art, root.g.compact ? parent.width - 2 * root.g.pad : room)

                    x: root.g.pad
                    y: root.g.pad + Math.max(0, (room - height) / 2)
                    columns: root.g.compact ? 1 : 2
                    columnSpacing: 48
                    verticalItemAlignment: Grid.AlignVCenter
                    rowSpacing: 28
                    visible: root.player !== null

                    Rectangle {
                        width: hero.art
                        height: hero.art
                        radius: root.g.R + 8
                        color: root.card

                        Sym {
                            anchors.centerIn: parent
                            text: "\u{F075A}"
                            size: hero.art * 0.3
                            color: root.faint
                        }

                        Image {
                            id: art

                            anchors.fill: parent
                            source: root.player?.trackArtUrl ?? ""
                            sourceSize: Qt.size(hero.art * 2, hero.art * 2)
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: art
                            visible: art.status === Image.Ready
                            maskEnabled: true
                            maskSource: artMask
                        }

                        Rectangle {
                            id: artMask

                            anchors.fill: parent
                            radius: parent.radius
                            visible: false
                            layer.enabled: true
                        }
                    }

                    Column {
                        readonly property real w: root.g.compact ? hero.art + 200 : content.width - 2 * root.g.pad - hero.art - hero.columnSpacing - root.g.cardW - 2 * root.g.gap

                        width: Math.min(w, content.width - 2 * root.g.pad)
                        spacing: 10

                        Row {
                            spacing: 10

                            Sym {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.player?.isPlaying ? "\u{F075A}" : "\u{F03E4}"
                                size: 18
                                color: root.hue(Theme.accMedia)
                            }

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.player?.isPlaying ? `Playing in ${root.player?.identity ?? "a player"}` : `Paused in ${root.player?.identity ?? "a player"}`
                                font.pixelSize: root.g.subs - 3
                                color: root.dim
                            }
                        }

                        Title {
                            width: parent.width
                            height: implicitHeight
                            topPadding: -root.g.title * 0.12
                            text: root.player?.trackTitle ?? ""
                            font.pixelSize: root.g.title
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                        }

                        Label {
                            width: parent.width
                            text: [root.player?.trackArtist, root.player?.trackAlbum].filter(s => s).join("  ·  ")
                            elide: Text.ElideRight
                            font.pixelSize: root.g.subs
                            color: root.dim
                        }

                        Item {
                            width: 1
                            height: root.g.compact ? 10 : 22
                        }

                        Row {
                            spacing: 14

                            Repeater {
                                model: [
                                    { glyph: "\u{F04AE}", run: () => root.player.previous() },
                                    { glyph: root.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}", run: () => root.player.togglePlaying(), main: true },
                                    { glyph: "\u{F04AD}", run: () => root.player.next() }
                                ]

                                delegate: Rectangle {
                                    id: control

                                    required property var modelData
                                    required property int index
                                    readonly property bool hot: root.mediaHover === index
                                    readonly property real s: root.g.compact ? 52 : 60

                                    width: modelData.main ? s * 1.5 : s
                                    height: s
                                    radius: 14
                                    color: hot ? root.accent : modelData.main ? (Theme.light ? Base16.base02 : root.raised) : root.card
                                    scale: hot ? 1.08 : 1

                                    Behavior on color {
                                        ColorAnimation { duration: 140 }
                                    }

                                    Behavior on scale {
                                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2 }
                                    }

                                    Sym {
                                        anchors.centerIn: parent
                                        text: control.modelData.glyph
                                        size: control.s * 0.46
                                        color: control.hot ? Theme.onAccent : Theme.fg
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onEntered: root.mediaHover = control.index
                                        onExited: if (root.mediaHover === control.index) root.mediaHover = -1
                                        onClicked: control.modelData.run()
                                    }
                                }
                            }

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                leftPadding: 12
                                visible: (root.player?.length ?? 0) > 0
                                text: `${root.time(root.player?.position ?? 0)} / ${root.time(root.player?.length ?? 0)}`
                                font.pixelSize: root.g.subs - 4
                                font.features: ({ "tnum": 1 })
                                color: root.dim
                            }
                        }

                        Rectangle {
                            width: parent.width * 0.8
                            height: 6
                            radius: 3
                            color: root.card
                            visible: (root.player?.length ?? 0) > 0

                            Rectangle {
                                width: parent.width * Math.min(1, (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 1))
                                height: parent.height
                                radius: 3
                                color: root.hue(Theme.accMedia)

                                Behavior on width {
                                    NumberAnimation { duration: 900 }
                                }
                            }
                        }
                    }
                }

                Column {
                    x: root.g.pad
                    y: root.g.pad
                    visible: root.player === null
                    spacing: 12

                    Sym {
                        text: "\u{F075A}"
                        size: 40
                        color: root.faint
                    }

                    Label {
                        text: "Nothing playing"
                        font.pixelSize: root.g.subs
                        color: root.dim
                    }
                }

                // what waits; counts and names only, nothing from inside the session
                Grid {
                    id: cards

                    readonly property var list: {
                        const net = !Sys.netDevice
                            ? { glyph: "\u{F05AA}", label: "Network", value: "Offline", sub: "No connection", hue: root.dangerText }
                            : Sys.wifi
                            ? { glyph: "\u{F05A9}", label: "Wi-Fi", value: Sys.wifi.name, sub: `${Sys.wifiStrength} % signal`, hue: Theme.accWifi }
                            : { glyph: "\u{F0200}", label: "Ethernet", value: Sys.netDevice.name, sub: "Wired", hue: Theme.accWifi };
                        const out = [
                            { glyph: "\u{F009A}", label: "Notifications", value: `${root.ctx.unread}`, sub: "unread, shown after unlock", hue: Theme.accPower },
                            net
                        ];
                        const b = Sys.battery;
                        if (b) out.push({ glyph: b.status === "Charging" ? "\u{F0084}" : "\u{F0079}", label: "Battery", value: `${b.capacity} %`, sub: b.status === "Charging" ? "Charging" : b.timeTo, hue: b.capacity <= 15 ? root.danger : b.capacity <= 30 ? root.warn : Theme.accBattery, level: b.capacity / 100 });
                        return out;
                    }

                    columns: root.g.compact ? cards.list.length : 1
                    x: root.g.compact ? root.g.pad : parent.width - root.g.pad - root.g.cardW
                    y: root.g.compact ? parent.height - root.g.foot - root.g.gap - root.g.cardH : root.g.pad + (hero.room - height) / 2
                    spacing: root.g.gap

                    Repeater {
                        model: cards.list

                        delegate: Rectangle {
                            id: cardItem

                            required property var modelData
                            required property int index

                            width: root.g.compact ? (content.width - 2 * root.g.pad - (cards.list.length - 1) * cards.spacing) / cards.list.length : root.g.cardW
                            height: root.g.cardH
                            radius: 22
                            color: root.card

                            Row {
                                x: 24
                                y: 22
                                spacing: 10

                                Sym {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: cardItem.modelData.glyph
                                    size: 22
                                    color: root.hue(cardItem.modelData.hue)
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: cardItem.modelData.label
                                    font.pixelSize: root.g.subs - 4
                                    color: root.dim
                                }
                            }

                            Column {
                                x: 24
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 22
                                width: parent.width - 48
                                spacing: 6

                                Title {
                                    width: parent.width
                                    height: root.g.value * 0.9
                                    topPadding: -root.g.value * 0.135
                                    text: cardItem.modelData.value
                                    font.pixelSize: root.g.value
                                    font.features: ({ "tnum": 1 })
                                }

                                Label {
                                    width: parent.width
                                    text: cardItem.modelData.sub
                                    elide: Text.ElideRight
                                    font.pixelSize: root.g.subs - 4
                                    color: root.dim
                                }

                                Rectangle {
                                    visible: cardItem.modelData.level !== undefined
                                    width: parent.width
                                    height: 6
                                    radius: 3
                                    color: root.raised

                                    Rectangle {
                                        width: parent.width * (cardItem.modelData.level ?? 0)
                                        height: parent.height
                                        radius: 3
                                        color: root.hue(cardItem.modelData.hue)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                x: root.g.pad
                y: parent.height - root.g.foot
                width: parent.width - 2 * root.g.pad
                height: root.g.foot
                opacity: content.opacity

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0209}"
                        size: 16
                        color: root.faint
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Windows and notifications stay hidden until you unlock"
                        font.pixelSize: 14
                        color: root.dim
                    }
                }
            }
        }

        Rectangle {
            id: list

            x: root.g.rail
            z: 2
            width: root.g.list
            height: parent.height
            color: root.listBg
            transform: Translate {
                id: listShift

                x: -(root.g.rail + root.g.list)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: input.forceActiveFocus()
            }

            Item {
                x: 30
                width: parent.width - 60
                height: root.g.head

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F033E}"
                        color: root.dim
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Locked"
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.compact ? 26 : 30
                    }
                }

                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: `since ${Qt.formatTime(root.lockedAt, "HH:mm")}`
                    font.pixelSize: 15
                    color: root.dim
                }
            }

            Column {
                id: ident

                readonly property real room: parent.height - root.g.head - root.g.foot

                y: root.g.head + (room - height) / 2 - (root.g.compact ? 10 : 30)
                width: parent.width

                Row {
                    x: 26
                    Repeater {
                        model: 5

                        delegate: Roller {}
                    }
                }

                Label {
                    x: 32
                    topPadding: 14
                    text: Qt.locale("en_GB").toString(clock.date, "dddd, d MMMM")
                    font.pixelSize: root.g.subs + 3
                    color: root.dim
                }

                Item {
                    width: 1
                    height: root.g.compact ? 64 : 96
                }

                Row {
                    id: face

                    property real pop: 0

                    x: 30
                    spacing: 22

                    Item {
                        width: root.g.avatar
                        height: root.g.avatar
                        scale: 0.6 + 0.4 * face.pop
                        opacity: face.pop

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: root.mix(root.accent, root.danger, root.alarm)
                        }

                        Image {
                            id: avatar

                            anchors.centerIn: parent
                            width: parent.width - 8
                            height: width
                            source: "avatar.png"
                            sourceSize: Qt.size(width * 2, width * 2)
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: avatar
                            source: avatar
                            maskEnabled: true
                            maskSource: avatarMask
                        }

                        Rectangle {
                            id: avatarMask

                            anchors.fill: avatar
                            radius: width / 2
                            visible: false
                            layer.enabled: true
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        opacity: face.pop

                        Txt {
                            text: `Hello, ${Quickshell.env("USER") ?? ""}`
                            textFormat: Text.PlainText
                            font.pixelSize: root.g.compact ? 24 : 28
                            font.weight: Font.DemiBold
                        }

                        Label {
                            text: "Type your password to unlock"
                            font.pixelSize: 15
                            color: root.dim
                        }
                    }
                }

                Item {
                    width: 1
                    height: root.g.compact ? 40 : 56
                }

                Item {
                    id: field

                    readonly property color fill: root.mix(root.mix(root.accent, root.danger, root.alarm), root.good, root.done)
                    readonly property color ink: root.alarm > 0.5 ? root.dangerInk : Theme.onAccent
                    readonly property real start: plug.inset + 22

                    width: parent.width
                    height: root.g.row
                    transform: Translate { x: root.recoil }

                    Plug {
                        id: plug

                        width: parent.width
                        height: parent.height
                        inset: 14 + (1 - root.reach) * (parent.width - 60) - root.kick
                        visible: root.reach > 0
                        color: field.fill
                        spine: true
                        spineColor: Qt.alpha(root.mix(field.fill, Theme.fg, 0.1), 0.45 + 0.55 * root.breathe)
                    }

                    Item {
                        x: field.start
                        width: parent.width - x - 4
                        height: parent.height
                        opacity: Math.max(0, root.reach * 1.4 - 0.4)

                        Kbd {
                            id: layoutKey

                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.layout !== ""
                            text: root.layout
                            lip: false
                            fill: Qt.alpha(Theme.onAccent, 0.16)
                            ink: field.ink
                        }

                        Item {
                            id: dotArea

                            x: layoutKey.visible ? layoutKey.width + 20 : 0
                            width: tail.x - x - 16
                            height: parent.height
                            clip: true

                            Row {
                                id: dots

                                x: Math.min(0, dotArea.width - width)
                                anchors.verticalCenter: parent.verticalCenter
                                opacity: 1 - root.done
                                spacing: 10

                                Behavior on x {
                                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                }

                                Repeater {
                                    model: root.ctx.password.length

                                    delegate: Rectangle {
                                        id: dot

                                        required property int index
                                        property real arrive: 1

                                        width: 14
                                        height: 14
                                        radius: 7
                                        color: field.ink
                                        scale: (1 - 0.8 * arrive) * (1 + (root.checking ? 0.45 * Math.max(0, Math.sin(root.wave * 6.283 - index * 0.55)) : 0))
                                        transform: Translate { x: 34 * dot.arrive }

                                        NumberAnimation on arrive {
                                            from: 1
                                            to: 0
                                            duration: 300
                                            easing.type: Easing.OutBack
                                            easing.overshoot: 2.2
                                        }
                                    }
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10
                                visible: root.ghost > 0

                                Repeater {
                                    model: root.ghost

                                    delegate: Rectangle {
                                        required property int index

                                        width: 14
                                        height: 14
                                        radius: 7
                                        color: field.ink
                                        opacity: 1 - root.fall
                                        rotation: root.fall * (index % 2 ? 40 : -40)
                                        transform: Translate { y: root.fall * root.fall * (50 + index * 9) }
                                    }
                                }
                            }

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.ctx.password === "" && root.ghost === 0 && root.done === 0
                                text: "Password"
                                font.pixelSize: root.g.compact ? 18 : 20
                                color: Qt.alpha(field.ink, 0.72)
                            }

                            Sym {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\u{F012C}"
                                size: 34
                                color: Theme.onAccent
                                scale: root.done
                                visible: root.done > 0
                            }
                        }

                        Row {
                            id: tail

                            x: parent.width - width - 26
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Kbd {
                                id: caps

                                property real on: root.ctx.capsLock ? 1 : 0

                                anchors.verticalCenter: parent.verticalCenter
                                visible: on > 0.01
                                scale: on
                                text: "\u{F0632} Caps"
                                lip: false
                                fill: root.warn
                                ink: Theme.light ? Qt.rgba(1, 1, 1, 1) : Theme.crust

                                Behavior on on {
                                    NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                                }
                            }

                            Kbd {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "↵"
                                lip: false
                                fill: Qt.alpha(Theme.onAccent, root.ctx.password === "" ? 0.1 : 0.22)
                                ink: field.ink
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: input.forceActiveFocus()
                    }
                }

                Item {
                    width: 1
                    height: 18
                }

                Row {
                    id: message

                    readonly property bool failed: root.ctx.failed && root.ctx.password === ""
                    readonly property var line: failed
                        ? ["\u{F0026}", root.ctx.status.startsWith("Authentication failed") || root.ctx.status === "" ? "Wrong password" : root.ctx.status, root.dangerText]
                        : root.ctx.capsLock ? ["\u{F0632}", "Caps Lock is on", root.warn]
                        : root.checking ? ["\u{F0150}", "Checking…", root.dim]
                        : root.layout ? ["\u{F030C}", `Layout ${root.ctx.layout}  ·  Esc clears the field`, root.dim]
                        : ["\u{F030C}", "Esc clears the field", root.dim]

                    x: 32
                    height: 30
                    spacing: 10

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: message.line[0]
                        size: 18
                        color: message.line[2]
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: message.line[1]
                        font.pixelSize: 16
                        color: message.line[2]
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: message.failed && root.ctx.attempts > 0
                        width: count.implicitWidth + 16
                        height: 24
                        radius: 12
                        color: Qt.alpha(root.danger, 0.18)

                        Label {
                            id: count

                            anchors.centerIn: parent
                            text: root.ctx.attempts === 1 ? "1 failed attempt" : `${root.ctx.attempts} failed attempts`
                            font.pixelSize: 13
                            color: root.dangerText
                        }
                    }
                }
            }

            Item {
                x: 30
                y: parent.height - root.g.foot
                width: parent.width - 60
                height: root.g.foot

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 18

                    Hint {
                        keys: ["↵"]
                        label: "unlock"
                    }

                    Hint {
                        keys: ["Esc"]
                        label: "clear"
                    }
                }
            }
        }

        Repeater {
            model: root.keys

            delegate: Item {
                id: tab

                required property var modelData
                required property int index
                readonly property bool hot: root.powerHover === index
                readonly property bool live: root.armed === index
                readonly property real full: root.g.compact ? 300 : 340
                readonly property color ink: modelData.name === "shutdown" || live ? root.dangerInk : Theme.light ? Qt.rgba(1, 1, 1, 1) : Theme.crust
                property real out: hot ? 1 : 0

                x: root.g.rail - 1
                y: railKeys.y + index * (root.g.cap + 14) + root.g.cap / 2 - height / 2
                z: 3
                width: 18 + out * (full - 18)
                height: root.g.cap + 18
                visible: out > 0.01
                transform: Translate { x: railShift.x }

                Behavior on out {
                    NumberAnimation { duration: tab.hot ? 380 : 160; easing.type: tab.hot ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.5 }
                }

                Plug {
                    width: parent.width
                    height: parent.height
                    inset: 0
                    radius: height / 2
                    fillet: 14
                    color: tab.live ? root.danger : root.hue(tab.modelData.hue)
                    transform: Scale {
                        origin.x: tab.width / 2
                        xScale: -1
                    }
                }

                Column {
                    x: 34
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0, tab.out * 2 - 1)

                    Txt {
                        text: tab.live ? `${tab.modelData.text} in ${(root.remaining / 1000).toFixed(1)} s` : tab.modelData.text
                        textFormat: Text.PlainText
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        color: tab.ink
                    }

                    Label {
                        text: tab.live ? "Click again now, move away to cancel" : tab.modelData.about
                        font.pixelSize: 13
                        color: Qt.alpha(tab.ink, 0.8)
                    }
                }

                Rectangle {
                    x: 30
                    y: parent.height - 12
                    width: (parent.width - 60) * root.remaining / root.hold
                    height: 4
                    radius: 2
                    visible: tab.live
                    color: Qt.alpha(root.dangerInk, 0.85)
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.powerHover = tab.index
                    onExited: if (root.powerHover === tab.index) root.powerHover = -1
                    onClicked: root.press(tab.index)
                }
            }
        }

        Rectangle {
            id: rail

            z: 4
            width: root.g.rail
            height: parent.height
            color: root.railBg
            transform: Translate {
                id: railShift

                x: -root.g.rail
            }

            MouseArea {
                anchors.fill: parent
                onClicked: input.forceActiveFocus()
            }

            Sym {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.g.head / 2 - height / 2
                text: "\u{F033E}"
                color: root.mix(root.mix(root.accent, root.dangerText, root.alarm), root.good, root.done)
            }

            Sym {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.g.head + 10
                visible: root.player !== null
                text: "\u{F075A}"
                size: 20
                color: root.player?.isPlaying ? root.hue(Theme.accMedia) : root.dim
            }

            Column {
                id: railKeys

                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - root.g.foot - height
                spacing: 14

                Repeater {
                    model: root.keys

                    delegate: Rectangle {
                        id: key

                        required property var modelData
                        required property int index
                        readonly property bool hot: root.powerHover === index

                        width: root.g.cap
                        height: root.g.cap
                        radius: 14
                        color: hot ? (root.armed === index ? root.danger : root.hue(modelData.hue)) : root.raised
                        scale: hot ? 1.1 : 1

                        Behavior on scale {
                            NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                        }

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }

                        Sym {
                            anchors.centerIn: parent
                            text: key.modelData.glyph
                            size: root.g.cap * 0.46
                            color: key.hot ? (key.modelData.name === "shutdown" || root.armed === key.index ? root.dangerInk : Theme.light ? Qt.rgba(1, 1, 1, 1) : Theme.crust) : root.hue(key.modelData.hue)
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.powerHover = key.index
                            onExited: if (root.powerHover === key.index) root.powerHover = -1
                            onClicked: root.press(key.index)
                        }
                    }
                }
            }

            Sym {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - root.g.foot / 2 - height / 2
                text: "\u{F0425}"
                size: 18
                color: root.faint
            }
        }
    }

    ParallelAnimation {
        id: appear

        NumberAnimation { target: backdrop; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }

        SequentialAnimation {
            PauseAnimation { duration: 40 }
            NumberAnimation { target: railShift; property: "x"; to: 0; duration: 220; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 80 }
            NumberAnimation { target: listShift; property: "x"; to: 0; duration: 260; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 110 }
            NumberAnimation { target: stageShift; property: "x"; to: 0; duration: 300; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 200 }

            ParallelAnimation {
                NumberAnimation { target: content; property: "opacity"; to: 1; duration: 220 }
                NumberAnimation { target: content; property: "drift"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            }
        }

        SequentialAnimation {
            PauseAnimation { duration: 220 }
            NumberAnimation { target: face; property: "pop"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
        }

        SequentialAnimation {
            PauseAnimation { duration: 320 }
            NumberAnimation { target: root; property: "reach"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
        }
    }

    SequentialAnimation {
        id: kickAnim

        NumberAnimation { target: root; property: "kick"; to: 7; duration: 50; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "kick"; to: 0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3 }
    }

    ParallelAnimation {
        id: failAnim

        SequentialAnimation {
            NumberAnimation { target: root; property: "alarm"; to: 1; duration: 90 }
            PauseAnimation { duration: 900 }
            NumberAnimation { target: root; property: "alarm"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        }

        SequentialAnimation {
            NumberAnimation { target: root; property: "recoil"; to: -46; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "recoil"; to: 0; duration: 620; easing.type: Easing.OutElastic; easing.amplitude: 1.2; easing.period: 0.32 }
        }

        SequentialAnimation {
            NumberAnimation { target: root; property: "fall"; from: 0; to: 1; duration: 520; easing.type: Easing.InQuad }
            ScriptAction { script: root.ghost = 0 }
            PropertyAction { target: root; property: "fall"; value: 0 }
        }
    }

    NumberAnimation {
        id: calm

        target: root
        property: "alarm"
        to: 0
        duration: 200
        easing.type: Easing.OutCubic
    }

    // lock.qml releases the lock 280 ms after unlocking, so all of this ends by then
    SequentialAnimation {
        id: leave

        ParallelAnimation {
            NumberAnimation { target: root; property: "done"; to: 1; duration: 140; easing.type: Easing.OutBack; easing.overshoot: 2 }

            SequentialAnimation {
                PauseAnimation { duration: 60 }

                ParallelAnimation {
                    NumberAnimation { target: stageShift; property: "x"; to: -(root.g.sheet + 140); duration: 170; easing.type: Easing.InCubic }

                    SequentialAnimation {
                        PauseAnimation { duration: 30 }
                        NumberAnimation { target: listShift; property: "x"; to: -(root.g.rail + root.g.list); duration: 160; easing.type: Easing.InCubic }
                    }

                    SequentialAnimation {
                        PauseAnimation { duration: 60 }
                        NumberAnimation { target: railShift; property: "x"; to: -root.g.rail; duration: 150; easing.type: Easing.InCubic }
                    }
                }
            }

            SequentialAnimation {
                PauseAnimation { duration: 30 }
                NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InCubic }
            }
        }

        PropertyAction { target: root; property: "opacity"; value: 0 }
    }
}
