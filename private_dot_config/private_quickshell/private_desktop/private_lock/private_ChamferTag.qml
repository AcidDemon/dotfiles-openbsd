import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../notifications/styles/chamfer"

// The power menu's sibling: one plate hangs on two cables from a rail bolted to the top of the screen, swaying
// round the rail in a draught. Typing steadies it and tips its foot toward you, a wrong password jerks it on its
// cables, and unlocking pulls it up into the rail. Media and system plates hang beside it, power keys under it.
Item {
    id: root

    required property var ctx
    readonly property var now: clock.date

    readonly property real u: Math.min(height / 1440, width / 2304)
    readonly property real mid: Math.round(width / 2)
    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property color danger: Look.critical
    readonly property color warn: Theme.stWarning

    readonly property real headH: Math.round(Look.tall * u)
    readonly property real railY: Math.round(headH + 26 * u)
    readonly property real tagW: Math.round(700 * u)
    readonly property real tagH: Math.round(470 * u)
    // the laptop is taller for its width, so its cables are longer and the cluster sits in the middle
    readonly property real cable: Math.max(Math.round(120 * u), Math.round(height * (width / height < 2 ? 0.5 : 0.46) - tagH / 2 - railY))
    readonly property real cableIn: Math.round(44 * u)
    readonly property real sideGap: Math.round(72 * u)
    readonly property real sideH: Math.round(196 * u)
    readonly property real mediaW: Math.round(440 * u)
    readonly property real statW: Math.round(340 * u)
    readonly property real powW: Math.round(392 * u)
    readonly property real powH: Math.round(92 * u)
    readonly property real link: Math.round(40 * u)
    readonly property int hold: 2400

    property bool shown: false
    property bool checking: false
    property real lockedAt: 0
    property real lastActive: 0
    // nobody has touched anything for a while: the draught stops and nothing redraws
    property bool calm: false
    property string lastMinute: ""
    property string hover: ""
    property string winding: ""
    property real wind: 0
    property int lastLen: 0
    property int ghosts: 0
    property real flash: 0
    readonly property bool typing: ctx.password.length > 0 || checking
    readonly property color wireTone: flash > 0 ? danger : typing || ctx.unlocking ? Look.accent : Look.line

    readonly property var powers: [
        { name: "suspend", text: "Suspend", glyph: "\u{F04B2}", about: "sleep to RAM" },
        { name: "reboot", text: "Reboot", glyph: "\u{F0709}", about: "asks first", doing: "Restarting" },
        { name: "shutdown", text: "Shutdown", glyph: "\u{F0425}", about: "asks first", doing: "Shutting down" }
    ]
    readonly property var hot: powers.find(p => p.name === hover) ?? null
    readonly property var wound: powers.find(p => p.name === winding) ?? null

    function wake() {
        lastActive = now.getTime();
        calm = false;
    }

    function submitNow() {
        wake();
        if (ctx.password === "" || ctx.unlocking || checking) return;
        cancel();
        checking = true;
        ctx.submit();
    }

    function typed() {
        wake();
        cancel();
        checking = false;
        ghosts = 0;
    }

    function dismiss() {
        wake();
        if (winding !== "") cancel();
        else ctx.password = "";
    }

    function cancel() {
        if (winding === "") return;
        windUp.stop();
        winding = "";
        windDown.start();
    }

    function fire(name) {
        windUp.stop();
        winding = "";
        windDown.start();
        Power.run(name);
    }

    function act(name) {
        wake();
        if (ctx.unlocking) return;
        if (name === "suspend" || winding === name) return fire(name);
        cancel();
        windDown.stop();
        winding = name;
        windUp.from = wind;
        windUp.duration = hold * (1 - wind);
        windUp.start();
    }

    function setHover(name, on) {
        if (on) hover = name;
        else if (hover === name) hover = "";
        wake();
    }

    opacity: ctx.unlocking ? 0 : 1
    visible: opacity > 0

    Component.onCompleted: {
        lockedAt = now.getTime();
        wake();
        shown = true;
        input.forceActiveFocus();
    }

    onNowChanged: {
        const m = Qt.formatTime(now, "HH:mm");
        if (lastMinute !== "" && m !== lastMinute) nudge.restart();
        lastMinute = m;
    }

    // the cable pulls it up while the surface fades, inside lock.qml's 280 ms
    Behavior on opacity {
        NumberAnimation { duration: 280; easing.type: Easing.InQuad }
    }

    // one eye for every plate, a little below the screen's foot in the middle, so you look up at the plates'
    // undersides and in at their inner sides; in the stage's coordinates (it starts at the rail)
    SlabEye {
        id: camera

        u: root.u
        x: root.mid
        y: Math.round(root.height * 1.12) - root.railY
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Timer {
        interval: 1000
        repeat: true
        running: !root.calm
        onTriggered: if (root.now.getTime() - root.lastActive > 30000) root.calm = true
    }

    Connections {
        target: root.ctx

        function onPasswordChanged() {
            if (root.ctx.password.length > 0) root.lastLen = root.ctx.password.length;
        }

        function onAttemptsChanged() {
            root.checking = false;
            root.ghosts = 0;
            root.ghosts = root.lastLen;
            jerk.restart();
        }

        function onFailedChanged() {
            if (root.ctx.failed) root.checking = false;
        }
    }

    NumberAnimation {
        id: windUp

        target: root
        property: "wind"
        to: 1
        onFinished: if (root.winding !== "") root.fire(root.winding)
    }

    // the link lets go and the plate drops back onto its full length
    NumberAnimation {
        id: windDown

        target: root
        property: "wind"
        to: 0
        duration: 620
        easing.type: Easing.OutBack
        easing.overshoot: 2.2
    }

    SequentialAnimation {
        id: jerk

        PropertyAction { target: root; property: "flash"; value: 1 }
        ParallelAnimation {
            NumberAnimation { target: tag; property: "jy"; to: -30 * root.u; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { target: tag; property: "ja"; to: -9; duration: 80; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: tag; property: "jy"; to: 0; duration: 640; easing.type: Easing.OutBack; easing.overshoot: 3 }
            SequentialAnimation {
                PauseAnimation { duration: 480 }
                PropertyAction { target: root; property: "flash"; value: 0 }
            }
            SequentialAnimation {
                NumberAnimation { target: tag; property: "ja"; to: 6; duration: 220; easing.type: Easing.InOutSine }
                NumberAnimation { target: tag; property: "ja"; to: -3.4; duration: 250; easing.type: Easing.InOutSine }
                NumberAnimation { target: tag; property: "ja"; to: 1.6; duration: 270; easing.type: Easing.InOutSine }
                NumberAnimation { target: tag; property: "ja"; to: 0; duration: 300; easing.type: Easing.InOutSine }
            }
        }
    }

    // a small knock when the minute turns over, so a calm tag still shows it is alive
    SequentialAnimation {
        id: nudge

        NumberAnimation { target: tag; property: "na"; to: 1.6; duration: 160; easing.type: Easing.OutQuad }
        NumberAnimation { target: tag; property: "na"; to: -0.9; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: tag; property: "na"; to: 0.4; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: tag; property: "na"; to: 0; duration: 460; easing.type: Easing.InOutSine }
    }

    // a slab on two cables from the rail, swaying round it; drops in on open, goes up into the rail on unlock
    component Hanger: Slab {
        id: hanger

        property real plateX: 0
        property real amp: 2.6
        property int period: 3000
        // extra degrees: tip, jerk, knock; base: the angle of what it hangs from
        property real extra: 0
        property real base: 0
        property real lift: 0
        property int delay: 0
        property real drop: 0
        property real kick: 1
        property real sway: period % 2 ? 1 : -1
        readonly property real span: cableLen + plateH + 40

        eye: camera
        cableIn: root.cableIn
        angle: (amp + kick * 5) * sway + extra + base
        px: plateX
        py: -(1 - drop) * span - lift
        // swung back in its slot, the perspective would bring its foot down past the rail
        opacity: drop > 0 ? 1 : 0

        Behavior on amp {
            NumberAnimation { duration: root.calm ? 4000 : 1100; easing.type: Easing.InOutSine }
        }

        SequentialAnimation on sway {
            running: hanger.amp + hanger.kick > 0.01
            loops: Animation.Infinite

            NumberAnimation { to: hanger.period % 2 ? -1 : 1; duration: hanger.period / 2; easing.type: Easing.InOutSine }
            NumberAnimation { to: hanger.period % 2 ? 1 : -1; duration: hanger.period / 2; easing.type: Easing.InOutSine }
        }

        // once the rail is out
        SequentialAnimation {
            running: root.shown

            PauseAnimation { duration: 340 + hanger.delay }
            ParallelAnimation {
                NumberAnimation { target: hanger; property: "drop"; to: 1; duration: 720; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                NumberAnimation { target: hanger; property: "kick"; to: 0; duration: 2600; easing.type: Easing.OutCubic }
            }
        }

        // the cable takes up, the plate dips, then goes up into the rail
        SequentialAnimation {
            running: root.ctx.unlocking

            NumberAnimation { target: hanger; property: "drop"; to: 1.03; duration: 50; easing.type: Easing.OutQuad }
            NumberAnimation { target: hanger; property: "drop"; to: 0; duration: 220; easing.type: Easing.InCubic }
        }
    }

    component Caption: Text {
        color: Look.dim
        font.family: Theme.fontFamily
        font.pixelSize: Math.round(13 * root.u)
        font.weight: 600
        font.letterSpacing: 2
    }

    // the family's small cut-corner label; lock/Tag.qml takes the name Tag here
    component Chip: Item {
        id: chip

        property alias text: chipText.text
        property color ink: Look.soft
        property color fill: Look.seatFill
        property color stroke: Look.hairline

        implicitWidth: chipText.implicitWidth + 18 * root.u
        implicitHeight: 22

        Outline {
            anchors.fill: parent
            deep: 6
            light: 2
            fill: chip.fill
            stroke: chip.stroke
        }

        Text {
            id: chipText

            anchors.centerIn: parent
            color: chip.ink
            font.family: Theme.fontFamily
            font.pixelSize: Math.round(12 * root.u)
            font.weight: 700
            font.letterSpacing: 1
        }
    }

    component Fig: Text {
        color: Look.strong
        font.family: Theme.fontFamily
        font.weight: 640
        textFormat: Text.PlainText
    }

    // a key that the pointer lights: it grows a little and shows its brackets
    component HotKey: Key {
        id: hk

        property string name: ""
        readonly property bool hot: root.hover === name || hovered

        scale: hot ? 1.12 : 1
        onHoveredChanged: root.setHover(name, hovered)

        Behavior on scale {
            SpringAnimation { spring: 4; damping: 0.28; epsilon: 0.002 }
        }

        Brackets {
            anchors.fill: parent
            deep: 8
            arm: 6
            shown: hk.hot && !hk.on
        }
    }

    // past the edges, so the blur does not fade out at them
    Image {
        id: wallpaper

        anchors.fill: parent
        anchors.margins: -80
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: false
    }

    Item {
        anchors.fill: parent
        opacity: root.shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        MultiEffect {
            anchors.fill: parent
            anchors.margins: -80
            source: wallpaper
            blurEnabled: true
            blurMax: 64
            blurMultiplier: 0.6
            blur: 1
            brightness: -0.06
            contrast: -0.18
            saturation: 0.05
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.light ? Qt.alpha(Base16.base05, 0.3) : Qt.alpha(Theme.crust, 0.55)
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: root.wake()
        onClicked: input.forceActiveFocus()
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        echoMode: TextInput.Password
        text: root.ctx.password
        onTextEdited: {
            root.ctx.password = text;
            root.ctx.failed = false;
            root.typed();
        }
        onAccepted: root.submitNow()
        Keys.onPressed: event => {
            root.ctx.checkCapsLock(event);
            root.wake();
            if (event.key === Qt.Key_Escape) {
                root.dismiss();
                event.accepted = true;
            }
        }
    }

    Rig {
        id: rig

        anchors.fill: parent
        u: root.u
        mid: root.mid
        railY: root.railY
        // the same both sides, so the rail is symmetric round the middle
        half: root.tagW / 2 + root.sideGap + Math.max(root.mediaW, root.statW) - root.cableIn + root.sideGap
        grow: 0
        lit: root.typing || root.ctx.unlocking
        tone: root.wireTone
        contentWidth: headRow.implicitWidth

        Row {
            id: headRow

            anchors.centerIn: parent
            anchors.verticalCenterOffset: 1
            spacing: Math.round(10 * root.u)

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ctx.unlocking ? "\u{F033F}" : "\u{F033E}"
                size: Math.round(19 * root.u)
                renderType: Text.QtRendering
                color: Look.accent
            }

            Fig {
                anchors.verticalCenter: parent.verticalCenter
                text: "LOCKED"
                font.pixelSize: Math.round(15 * root.u)
                font.weight: 700
                font.letterSpacing: 3
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 2
                implicitHeight: Math.round(20 * root.u)
                rotation: -35
                antialiasing: true
                color: Look.line
            }

            Fig {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(new Date(root.lockedAt), "HH:mm")
                color: Look.soft
                font.pixelSize: Math.round(15 * root.u)
            }
        }
    }

    NumberAnimation {
        running: root.shown
        target: rig
        property: "grow"
        to: 1
        duration: 560
    }

    // inside lock.qml's 280 ms, with the plates going up into the rail
    NumberAnimation {
        running: root.ctx.unlocking
        target: rig
        property: "grow"
        to: 0
        duration: 250
    }

    // the tag's stretch of rail and a pin at every cable
    Item {
        anchors.fill: parent

        Wire {
            readonly property real reach: Math.min(rig.reach, root.tagW / 2 - root.cableIn)

            anchors.fill: parent
            visible: rig.reach > 0
            lit: root.typing || root.ctx.unlocking
            color: root.wireTone
            points: [[root.mid - reach, root.railY], [root.mid + reach, root.railY]]
        }

        Repeater {
            model: [
                root.mid - root.tagW / 2 + root.cableIn, root.mid + root.tagW / 2 - root.cableIn,
                media.plateX + root.cableIn, media.plateX + root.mediaW - root.cableIn,
                stat.plateX + root.cableIn, stat.plateX + root.statW - root.cableIn
            ]

            delegate: Rectangle {
                required property real modelData
                required property int index

                visible: (index < 2 || index > 3 || media.visible) && Math.abs(modelData - root.mid) <= rig.reach
                x: modelData - 3.5
                y: root.railY - 3.5
                width: 7
                height: 7
                color: index < 2 ? root.wireTone : Look.line
            }
        }
    }

    // nothing shows above the rail, so the plates come out of it and go back into it
    Item {
        x: 0
        y: root.railY
        width: parent.width
        height: parent.height - root.railY
        clip: true

        SlabCast { hang: pow }
        SlabCast { hang: media }
        SlabCast { hang: stat }
        SlabCast { hang: tag }

        Hanger {
            id: media

            plateX: root.mid - root.tagW / 2 - root.sideGap - root.mediaW
            visible: root.player !== null
            plateW: root.mediaW
            plateH: root.sideH
            cableLen: root.cable + Math.round((root.tagH - root.sideH) / 2)
            period: 2901
            amp: root.calm ? 0 : 2.4
            extra: tag.ja * 0.3
            delay: 170

            Caption {
                x: 30 * root.u
                y: 26 * root.u
                text: "NOW PLAYING"
            }

            Picture {
                x: 30 * root.u
                y: 58 * root.u
                width: Math.round(104 * root.u)
                height: width
                source: root.player?.trackArtUrl ?? ""
            }

            Column {
                x: 152 * root.u
                y: 62 * root.u
                width: root.mediaW - x - 30 * root.u
                spacing: 2 * root.u

                Word {
                    width: parent.width
                    text: root.player?.trackTitle ?? ""
                    font.pixelSize: Math.round(22 * root.u)
                }

                Text {
                    width: parent.width
                    text: root.player?.trackArtist ?? ""
                    color: Look.soft
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.family: "Archivo"
                    font.pixelSize: Math.round(16 * root.u)
                }
            }

            Row {
                x: 152 * root.u
                y: root.sideH - height - 30 * root.u
                spacing: Math.round(10 * root.u)

                HotKey {
                    name: "prev"
                    size: Math.round(40 * root.u)
                    glyph: "\u{F04AE}"
                    ink: Theme.accMedia
                    onClicked: root.player?.previous()
                }

                HotKey {
                    name: "play"
                    size: Math.round(40 * root.u)
                    glyph: root.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
                    ink: Theme.accMedia
                    on: root.player?.isPlaying ?? false
                    onClicked: root.player?.togglePlaying()
                }

                HotKey {
                    name: "next"
                    size: Math.round(40 * root.u)
                    glyph: "\u{F04AD}"
                    ink: Theme.accMedia
                    onClicked: root.player?.next()
                }
            }
        }

        Hanger {
            id: stat

            readonly property var rows: [
                { glyph: !Sys.netDevice ? "\u{F05AA}" : Sys.wifi ? "\u{F0928}" : "\u{F0200}", tone: Theme.accWifi, text: !Sys.netDevice ? "offline" : Sys.wifi?.name ?? Sys.netDevice.name, side: Sys.wifi ? `${Sys.wifiStrength} %` : "" },
                { glyph: "\u{F009A}", tone: root.ctx.unread > 0 ? Base16.base09 : Look.soft, text: root.ctx.unread > 0 ? `${root.ctx.unread} unread` : "all read", side: "" },
                { glyph: Sys.battery?.status === "Charging" ? "\u{F0084}" : "\u{F0079}", tone: Theme.accBattery, text: "", side: `${Sys.battery?.capacity ?? 0} %`, meter: true, hidden: !Sys.battery }
            ].filter(row => !row.hidden)

            plateX: root.mid + root.tagW / 2 + root.sideGap
            plateW: root.statW
            plateH: root.sideH
            cableLen: root.cable + Math.round((root.tagH - root.sideH) / 2)
            period: 3150
            amp: root.calm ? 0 : 2.4
            extra: tag.ja * 0.3
            delay: 230

            Caption {
                x: 30 * root.u
                y: 26 * root.u
                text: "SYSTEM"
            }

            Column {
                x: 30 * root.u
                y: 56 * root.u
                width: root.statW - 60 * root.u
                spacing: Math.round(4 * root.u)

                Repeater {
                    model: stat.rows

                    delegate: Item {
                        required property var modelData

                        width: parent.width
                        height: Math.round(36 * root.u)

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.glyph
                            size: Math.round(21 * root.u)
                            renderType: Text.QtRendering
                            color: modelData.tone
                        }

                        Word {
                            x: 38 * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - side.width - 8
                            text: modelData.text
                            font.pixelSize: Math.round(18 * root.u)
                        }

                        Meter {
                            x: 38 * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            visible: modelData.meter ?? false
                            width: parent.width - x - side.width - 14 * root.u
                            height: 26
                            enabled: false
                            tint: Theme.accBattery
                            value: (Sys.battery?.capacity ?? 0) / 100
                        }

                        Fig {
                            id: side

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.side
                            color: Look.soft
                            font.pixelSize: Math.round(16 * root.u)
                        }
                    }
                }
            }
        }

        // the power keys hang under the tag on two short links
        Hanger {
            id: pow

            // hung from the tag's foot, so it rides the tag's swing
            readonly property real hook: tag.cableLen + root.tagH - (1 - drop) * span - lift

            plateX: tag.plateX + (root.tagW - root.powW) / 2
            py: tag.py + hook * tag.c
            pz: tag.pz + hook * tag.s
            base: tag.angle
            opacity: Math.min(1, drop * 1.5)
            plateW: root.powW
            plateH: root.powH
            cableLen: root.link
            cableIn: Math.round(36 * root.u)
            period: 2301
            amp: root.calm || root.winding !== "" ? 0 : 1.2
            lift: root.wind * root.link * 0.75
            lit: root.winding !== ""
            extra: (root.winding !== "" ? 5 : 0) + tag.ja * -0.4
            delay: 380

            Row {
                id: powKeys

                x: 24 * root.u
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3 * root.u
                spacing: Math.round(12 * root.u)

                Repeater {
                    model: root.powers

                    delegate: HotKey {
                        required property var modelData

                        name: modelData.name
                        size: Math.round(46 * root.u)
                        glyph: modelData.glyph
                        glyphSize: Math.round(22 * root.u)
                        ink: hot ? (modelData.name === "suspend" ? Look.accent : root.danger) : Look.soft
                        on: root.winding === modelData.name
                        onClicked: root.act(modelData.name)
                    }
                }
            }

            Column {
                x: powKeys.x + powKeys.width + 18 * root.u
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3 * root.u
                width: root.powW - x - 24 * root.u
                spacing: Math.round(3 * root.u)

                Word {
                    width: parent.width
                    text: root.wound ? `${root.wound.doing} in ${Math.max(1, Math.ceil((1 - root.wind) * root.hold / 1000))}` : root.hot?.text ?? "Power"
                    color: root.wound || root.hot ? Look.strong : Look.soft
                    font.pixelSize: Math.round(18 * root.u)
                }

                Caption {
                    text: root.wound ? "esc stops" : root.hot?.about ?? "click to run"
                    color: root.wound ? root.danger : Look.dim
                    font.letterSpacing: 1
                }

                Meter {
                    visible: root.wound !== null
                    height: Math.round(18 * root.u)
                    width: parent.width
                    enabled: false
                    tint: root.danger
                    value: root.wind
                }
            }
        }

        Hanger {
            id: tag

            // jerk height and angle, the minute's knock
            property real jy: 0
            property real ja: 0
            property real na: 0

            plateX: root.mid - root.tagW / 2
            plateW: root.tagW
            plateH: root.tagH
            cableLen: root.cable
            period: 3400
            amp: root.typing || root.calm ? 0 : 2
            lift: -jy
            lit: root.typing || root.ctx.unlocking
            wireColor: root.wireTone
            extra: tip + ja + na
            delay: 60
            z: 1

            property real tip: root.typing ? 7 : 0

            // overshoots once and settles, like a sign caught by the hand
            Behavior on tip {
                SpringAnimation { spring: 2.4; damping: 0.2; epsilon: 0.02 }
            }

            // time and date, the bar's clock grown up
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34 * root.u
                spacing: Math.round(40 * root.u)

                Fig {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(root.now, "HH:mm")
                    font.pixelSize: Math.round(128 * root.u)
                    font.weight: 700
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 3
                    implicitHeight: Math.round(96 * root.u)
                    rotation: -35
                    antialiasing: true
                    color: Look.line
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(-4 * root.u)

                    Fig {
                        text: root.locale.toString(root.now, "dddd").toUpperCase()
                        color: Look.accent
                        font.pixelSize: Math.round(22 * root.u)
                        font.weight: 700
                        font.letterSpacing: 3
                    }

                    Fig {
                        text: root.locale.toString(root.now, "dd.MM")
                        color: Look.soft
                        font.pixelSize: Math.round(46 * root.u)
                        font.weight: 560
                    }
                }
            }

            Wire {
                anchors.fill: parent
                points: [[44 * root.u, 210 * root.u], [root.tagW - 44 * root.u, 210 * root.u]]
                color: Qt.alpha(Look.line, 0.6)
            }

            Picture {
                id: avatar

                x: 44 * root.u
                y: 236 * root.u
                width: Math.round(68 * root.u)
                height: width
                deep: 12 * root.u
                source: Qt.resolvedUrl("avatar.png")
            }

            Word {
                x: avatar.x + avatar.width + 20 * root.u
                y: avatar.y + 4 * root.u
                text: `Hello, ${Quickshell.env("USER")}`
                font.pixelSize: Math.round(28 * root.u)
                verticalAlignment: Text.AlignTop
            }

            Caption {
                readonly property int minutes: Math.floor((root.now.getTime() - root.lockedAt) / 60000)

                x: avatar.x + avatar.width + 20 * root.u
                y: avatar.y + avatar.height - height - 2 * root.u
                text: `LOCKED SINCE ${Qt.formatTime(new Date(root.lockedAt), "HH:mm")}${minutes > 0 ? ` · ${minutes} MIN` : ""}`
            }

            // the field: a slot of slanted segments, one per key, like the bar's meters
            Outline {
                id: slot

                x: 44 * root.u
                y: 330 * root.u
                width: root.tagW - 88 * root.u - unlock.width - 14 * root.u
                height: Math.round(64 * root.u)
                deep: 12 * root.u
                light: 4 * root.u
                fill: Look.slotFill
                stroke: root.ctx.failed || root.flash > 0 ? root.danger : root.ctx.capsLock ? root.warn : root.typing ? Qt.alpha(Look.accent, 0.8) : Look.slotStroke
                strokeWidth: root.typing || root.ctx.failed || root.ctx.capsLock ? 1.5 : 1

                Glyph {
                    x: 20 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F0306}"
                    size: Math.round(20 * root.u)
                    renderType: Text.QtRendering
                    color: root.ctx.capsLock ? root.warn : root.typing ? Look.accent : Look.dim
                }

                Text {
                    x: 58 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.ctx.password === "" && !root.checking && root.ghosts === 0 || (root.ctx.failed && root.ctx.password === "")
                    text: root.ctx.failed ? (root.ctx.status.startsWith("Authentication error") ? root.ctx.status : "Wrong password") : "Password"
                    color: root.ctx.failed ? root.danger : Look.dim
                    font.family: "Archivo"
                    font.pixelSize: Math.round(19 * root.u)
                    font.weight: root.ctx.failed ? 600 : 400
                    // waits for the red segments to fall out first
                    opacity: root.flash > 0 ? 0 : root.ctx.failed ? 1 : 0.8

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animNormal }
                    }
                }

                Item {
                    id: lane

                    readonly property real pitch: Math.round(15 * root.u)
                    readonly property real bar: Math.round(6 * root.u)
                    readonly property real high: Math.round(28 * root.u)
                    readonly property real slant: Math.round(high * 0.6)

                    x: 58 * root.u
                    width: layoutTag.x - x - 14 * root.u
                    height: parent.height
                    clip: true

                    property real scan: 0

                    NumberAnimation on scan {
                        running: root.checking
                        from: 0
                        to: 1
                        duration: 700
                        loops: Animation.Infinite
                    }

                    Item {
                        x: Math.min(0, lane.width - root.ctx.password.length * lane.pitch)
                        width: root.ctx.password.length * lane.pitch
                        height: parent.height

                        Behavior on x {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }

                        Repeater {
                            model: root.ctx.password.length

                            delegate: Shape {
                                id: seg

                                required property int index
                                readonly property int n: root.ctx.password.length
                                readonly property real glow: root.checking ? Math.max(0, 1 - Math.abs(lane.scan * (n + 4) - 2 - index) / 2.2) : 0

                                x: index * lane.pitch
                                y: (lane.height - lane.high) / 2
                                width: lane.slant + lane.bar
                                height: lane.high
                                transformOrigin: Item.Bottom
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    strokeColor: "transparent"
                                    fillColor: root.checking || root.ctx.unlocking ? Qt.tint(Look.strong, Qt.alpha(Look.accent, 0.35 + 0.65 * seg.glow)) : Look.strong

                                    PathSvg { path: `M${lane.slant} ${lane.high} L0 0 H${lane.bar} L${lane.slant + lane.bar} ${lane.high} Z` }
                                }

                                NumberAnimation on scale {
                                    from: 0
                                    to: 1
                                    duration: 260
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.6
                                }

                                NumberAnimation on y {
                                    from: (lane.height - lane.high) / 2 - 14 * root.u
                                    to: (lane.height - lane.high) / 2
                                    duration: 260
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2
                                }
                            }
                        }
                    }

                    // a wrong password: the segments turn red and fall out of the slot
                    Repeater {
                        model: root.ghosts

                        delegate: Shape {
                            id: ghost

                            required property int index

                            x: Math.min(0, lane.width - root.ghosts * lane.pitch) + index * lane.pitch
                            y: (lane.height - lane.high) / 2
                            width: lane.slant + lane.bar
                            height: lane.high
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                strokeColor: "transparent"
                                fillColor: root.danger

                                PathSvg { path: `M${lane.slant} ${lane.high} L0 0 H${lane.bar} L${lane.slant + lane.bar} ${lane.high} Z` }
                            }

                            SequentialAnimation {
                                running: true

                                PauseAnimation { duration: 90 + ghost.index * 22 }
                                ParallelAnimation {
                                    NumberAnimation { target: ghost; property: "y"; to: lane.height; duration: 420; easing.type: Easing.InQuad }
                                    NumberAnimation { target: ghost; property: "rotation"; to: ghost.index % 2 ? 24 : -18; duration: 420 }
                                    NumberAnimation { target: ghost; property: "opacity"; to: 0; duration: 420; easing.type: Easing.InQuad }
                                }
                            }
                        }
                    }
                }

                Chip {
                    id: layoutTag

                    anchors.right: parent.right
                    anchors.rightMargin: 16 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.ctx.layoutCode !== ""
                    text: root.ctx.layoutCode.toUpperCase()
                    implicitHeight: Math.round(26 * root.u)
                }
            }

            Outline {
                anchors.fill: unlock
                deep: 12 * root.u
                light: 4 * root.u
                fill: Look.slotFill
                stroke: Look.slotStroke
                scale: unlock.scale
            }

            HotKey {
                id: unlock

                name: "unlock"
                x: root.tagW - 44 * root.u - width
                y: slot.y
                size: slot.height
                glyph: root.ctx.unlocking ? "\u{F033F}" : root.ctx.capsLock && root.ctx.password === "" ? "\u{F0632}" : "\u{F0054}"
                glyphSize: Math.round(26 * root.u)
                ink: root.ctx.capsLock ? root.warn : Look.soft
                on: root.ctx.password !== "" || root.ctx.unlocking
                onClicked: root.submitNow()
            }

            Caption {
                x: 44 * root.u
                y: 416 * root.u
                text: root.ctx.unlocking ? "WELCOME BACK"
                    : root.checking ? "CHECKING"
                    : root.ctx.attempts > 0 && root.ctx.password === "" ? `${root.ctx.attempts} FAILED ATTEMPT${root.ctx.attempts > 1 ? "S" : ""}`
                    : root.ctx.password === "" ? "TYPE TO UNLOCK" : "↵ TO UNLOCK · ESC CLEARS"
                color: root.checking || root.ctx.unlocking ? Look.accent : root.ctx.attempts > 0 && root.ctx.password === "" ? root.danger : Look.dim
            }

            Chip {
                id: caps

                anchors.right: parent.right
                anchors.rightMargin: 44 * root.u
                y: 410 * root.u
                text: "CAPS LOCK"
                implicitHeight: Math.round(26 * root.u)
                ink: Theme.light ? Base16.base05 : Base16.base00
                fill: root.warn
                stroke: root.warn
                opacity: root.ctx.capsLock ? 1 : 0
                scale: root.ctx.capsLock ? 1 : 0.6

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                Behavior on scale {
                    SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.002 }
                }
            }
        }
    }
}
