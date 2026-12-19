import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../launcher/styles/sidecar"
import "../../notifications/styles/sidecar"
import "../charts"

// The Sidecar launcher's rail led around the corner: three sheets hang from a strip along the screen's edge,
// the outer ones with a head above the rails of launcher and notifications. The hovered cell flows into a sheet below.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property bool flush: true
    readonly property real cardGap: 56 * k - Theme.railMarginTop - Theme.railHeight
    readonly property color cardColor: listBg
    readonly property var cardSheets: [
        { left: 0, right: leftEnd * k },
        { left: midFrom * k, right: midTo * k },
        { left: rightFrom * k, right: width }
    ]
    readonly property Region blurRegion: null
    // only the lower corners are round: the upper ones lie above the screen
    readonly property Region mask: Region {
        Part { to: root.leftEnd }
        Part { from: root.midFrom; to: root.midTo }
        Part { from: root.rightFrom; to: stage.width }
    }

    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property var note: Readout.note
    // drawn 56 high, shown 48 high
    readonly property real k: 6 / 7
    readonly property real iconSize: 22 / k
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02
    readonly property color groove: Theme.light ? Base16.base04 : Base16.base02
    readonly property color soft: Theme.muteTone
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.3) : Qt.alpha(Theme.crust, 0.6)

    readonly property real hem: 7
    readonly property real bend: 21
    // between two sheets
    readonly property real gap: 56
    readonly property real leftEnd: machine.width + 23
    readonly property real rightFrom: controls.x - 23
    readonly property real midFrom: spaces.x - (compact ? 40 : 33 + Math.max(0, spaces.half - spaces.width))
    readonly property real midTo: media.x + media.width

    // the notification panel's rail goes on from the bell
    readonly property bool docked: Notifs.panelOpen && Notifs.style === "sidecar" && Notifs.panelScreen === host.screen?.name
    property real neck: docked ? 64 / k - 56 : 0
    readonly property string outline: {
        const r = bend, w = stage.width, arc = (size, sweep, x, y) => ` A${size} ${size} 0 0 ${sweep} ${x} ${y}`;
        const side = (x, from) => from
            ? ` H${x + r}${arc(r, 1, x, 56 - r)} V${hem + r}${arc(r, 0, x - r, hem)}`
            : ` H${x + r}${arc(r, 0, x, hem + r)} V${56 - r}${arc(r, 1, x - r, 56)}`;
        // the corner of the screen is round below the laptop's lower bar
        const foot = compact ? 64 / 7 : 0;
        const turn = Math.min(8, neck);
        return `M0 0 H${w}` + (neck > 0 ? ` V${56 + neck} H${w - bell.width} V${56 + turn}${arc(turn, 0, w - bell.width - turn, 56)}` : ` V${56 + foot}${arc(foot, 0, w - foot, 56)}`)
            + side(rightFrom, true) + side(midTo, false) + side(midFrom, true) + side(leftEnd, false)
            + ` H${foot}${arc(foot, 0, 0, 56 + foot)} Z`;
    }

    Behavior on neck {
        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    function flat(text) {
        return (text ?? "").replace(/\s+/g, " ").trim();
    }

    component Part: Region {
        property real from: -root.bend
        property real to: 0

        x: from * root.k
        y: -root.bend * root.k
        width: (to - from + (to === stage.width ? root.bend : 0)) * root.k
        height: (56 + root.bend) * root.k
        radius: root.bend * root.k
    }

    component Outline: Shape {
        property alias color: path.fillColor

        width: stage.width
        height: stage.height
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: path

            strokeColor: "transparent"

            PathSvg { path: root.outline }
        }
    }

    component Word: Title {
        stretch: 74
        weight: 680
        lineHeight: 1
        font.pixelSize: 23
        font.features: ({ tnum: 1 })
    }

    component Sym: Glyph {
        size: root.iconSize
        renderType: Text.CurveRendering
        horizontalAlignment: Text.AlignHCenter
    }

    component Mono: Txt {
        color: root.soft
        textFormat: Text.PlainText
        font.pixelSize: 15
        font.weight: Font.Normal
        renderType: Text.QtRendering
    }

    // rises from the sheet's lower edge, with fillets where it does
    component Tongue: Rectangle {
        id: tongue

        property real lift: 0
        property alias leftFillet: leftFillet.visible

        topLeftRadius: 16
        topRightRadius: 16

        Fillet {
            id: leftFillet

            x: -size
            y: parent.height - size - tongue.lift
            size: 16
            color: tongue.color
        }

        Fillet {
            x: parent.width
            y: parent.height - size - tongue.lift
            size: 16
            rotation: 90
            color: tongue.color
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }
    }

    component Tab: Tongue {
        property bool open: parent.hovered || root.host.card.wanted && root.host.card.target === parent

        z: -1
        y: root.hem
        width: parent.width
        height: 56 - root.hem
        color: root.listBg
        opacity: open ? 1 : 0
    }

    component Stub: Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 9
            rightMargin: 9
        }
        height: 8
        topLeftRadius: 8
        topRightRadius: 8
        color: Theme.stCritical

        SequentialAnimation on opacity {
            running: visible
            loops: Animation.Infinite

            NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
        }
    }

    component Key: Cell {
        id: key

        property string glyph: ""

        implicitHeight: 40
        padLeft: 0
        padRight: 0
        hoverable: false
        data: Rectangle {
            z: -1
            anchors.fill: parent
            radius: 12
            color: key.hovered ? Qt.tint(root.raised, Qt.alpha(Theme.accMedia, 0.14)) : root.raised
        }

        Sym {
            Layout.preferredWidth: 40
            text: key.glyph
            size: 18 / root.k
            color: Theme.accMedia
        }
    }

    component Gauge: Cell {
        id: gauge

        property string glyph: ""
        property color tint: Theme.fg
        property string word: ""
        property color ink: Theme.fg
        property real maxWidth: Infinity
        // a line along the lower edge, from 0 to 100
        property real level: -1
        property bool red: false
        property bool alarm: false

        implicitHeight: 56
        padLeft: 16
        padRight: 16
        hoverable: false
        data: [
            Tab {
                id: tab
            },
            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: 14
                    rightMargin: 14
                }
                visible: gauge.level >= 0 && !gauge.alarm && !tab.open
                height: 5
                topLeftRadius: 2
                topRightRadius: 2
                color: root.groove

                Rectangle {
                    visible: gauge.level > 0
                    width: parent.width * Math.min(1, gauge.level / 100)
                    height: parent.height
                    topLeftRadius: 2
                    topRightRadius: 2
                    color: Theme.accClock
                }
            },
            Stub {
                visible: gauge.alarm && !tab.open
            }
        ]

        Sym {
            text: gauge.glyph
            color: gauge.red || gauge.alarm ? Theme.matchOnDark : gauge.tint
        }

        // wide enough for two digits, so a changing load doesn't push its neighbours around
        Word {
            Layout.minimumWidth: /^\d+ %$/.test(text) ? twoDigits.implicitWidth : 0
            Layout.maximumWidth: gauge.maxWidth
            visible: text !== ""
            text: gauge.word
            color: gauge.red || gauge.alarm ? Theme.matchOnDark : gauge.ink
        }
    }

    // reaches the corner of the screen, with its glyph above those of the rail
    component Head: Cell {
        id: head

        property string glyph: ""
        property color ink: Theme.fg
        property real shift: 0

        implicitHeight: 56
        hoverable: false
        data: [
            Tab {},
            Sym {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: head.shift
                text: head.glyph
                size: 24 / root.k
                color: head.ink
            }
        ]
    }

    component Space: Cell {
        id: space

        required property var modelData
        readonly property bool active: modelData.active
        readonly property bool urgent: modelData.urgent && !active
        readonly property bool empty: !active && !urgent && Niri.isEmpty(root.host.screen?.name, modelData.name)
        readonly property string number: Spaces.number(modelData)
        readonly property bool named: modelData.name !== number && modelData.name !== ""
        readonly property color ink: active ? Theme.onAccent : urgent ? Theme.matchOnDark : empty ? Theme.fgDim : Theme.fg

        // 0 shows all there is, 1 only the active one's name, 2 no icons but its own, 3 not even its name
        function shows(part, step) {
            return part === "name" ? named && (step === 0 || active && step < 3) : active || step < 2;
        }

        function need(step) {
            return 2 * padLeft + digits.implicitWidth + (shows("icon", step) ? icon.implicitWidth + spacing : 0)
                + (shows("name", step) ? Math.min(185, name.implicitWidth) + spacing : 0);
        }

        implicitHeight: 56
        padLeft: active ? 28 : 17
        padRight: padLeft
        spacing: 9
        hoverable: false
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)
        data: [
            Tongue {
                z: -1
                x: 5
                y: root.hem
                width: parent.width - 10
                height: 56 - root.hem
                lift: 5
                color: Theme.accClock
                opacity: space.active ? 1 : 0
            },
            Rectangle {
                z: -1
                x: 3
                y: 11
                visible: space.hovered && !space.active
                width: parent.width - 6
                height: 40
                radius: 12
                color: root.raised
            },
            Stub {
                visible: space.urgent
            }
        ]

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Sym {
            id: icon

            visible: space.shows("icon", spaces.step)
            text: Spaces.icon(space.modelData)
            color: space.active || space.urgent || space.empty ? space.ink : root.soft
        }

        Word {
            id: digits

            text: space.number
            color: space.ink
            font.pixelSize: 24
        }

        Word {
            id: name

            Layout.maximumWidth: 185
            visible: space.shows("name", spaces.step)
            text: space.modelData.name
            color: space.ink
            font.pixelSize: 24
        }
    }

    Item {
        id: stage

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        Outline {
            y: 3
            opacity: root.shade.a
            color: Qt.alpha(root.shade, 1)
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 8
                blur: 1
            }
        }

        Outline {
            y: 1
            color: Qt.alpha(Base16.base03, 0.7)
        }

        Outline {
            color: root.railBg
        }

        Word {
            id: twoDigits

            visible: false
            text: "00 %"
        }

        Word {
            id: titleSize

            visible: false
            text: root.flat(Readout.title)
            font.pixelSize: 24
        }

        Mono {
            id: artistSize

            visible: false
            text: root.flat(root.player?.trackArtist)
            font.pixelSize: 16
        }

        RowLayout {
            id: machine

            spacing: 0

            Head {
                implicitWidth: (root.compact ? 74 : 88) / root.k
                glyph: "󰐥"
                ink: Power.counting ? Theme.stCritical : Theme.accPower
                shift: 5
                onClicked: Power.open = !Power.open
            }

            Gauge {
                readonly property bool holdsCard: true

                glyph: "󰻠"
                tint: Theme.accCpu
                word: `${Math.round(Sys.cpu)} %`
                panel: cards.cpu
            }

            Gauge {
                readonly property bool holdsCard: true

                glyph: "󰍛"
                tint: Theme.accMemory
                word: `${Sys.mem.pct} %`
                panel: cards.ram
            }

            Gauge {
                readonly property bool holdsCard: true
                readonly property bool warm: Sys.temp?.cls === "warning"

                visible: Sys.temp !== null
                glyph: alarm || warm ? "󰸁" : "󰔏"
                tint: warm ? Theme.stWarning : Theme.accTemp
                word: `${Sys.temp?.value ?? 0}°`
                ink: warm ? Theme.stWarning : Theme.fg
                alarm: Sys.temp?.cls === "critical"
                panel: cards.temp
            }
        }

        // the accent runs on along the lower edge
        Rectangle {
            id: spine

            readonly property Item plug: spaces.activeIndex < 0 || spaceRepeater.count === 0 ? null : spaceRepeater.itemAt(spaces.activeIndex)
            readonly property real plugFrom: spaces.x + (plug?.x ?? 0) + 5
            readonly property real plugTo: plugFrom + (plug?.width ?? 0) - 10

            visible: plug !== null
            x: Math.max(root.midFrom + root.bend, plugFrom - 110)
            y: 51
            width: Math.min(root.midTo - root.bend, plugTo + 198) - x
            height: 5
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.accClock, 0) }
                GradientStop { position: (spine.plugFrom - spine.x) / spine.width; color: Theme.accClock }
                GradientStop { position: (spine.plugTo + 16 - spine.x) / spine.width; color: Theme.accClock }
                GradientStop { position: 1; color: Qt.alpha(Theme.accClock, 0) }
            }
        }

        Row {
            id: spaces

            readonly property var all: Spaces.of(root.host.screen)
            // up to the sheets at the sides, and no wider than what fits on the clock's other side
            readonly property real roomLeft: time.x - (root.compact ? 40 : 33) - root.gap - root.leftEnd
            readonly property real room: root.compact ? roomLeft : Math.min(roomLeft, media.room)
            readonly property int step: {
                for (let step = root.compact ? 1 : 0; step < 3; step++) if (widthAt(step) <= room) return step;
                return 3;
            }
            readonly property int most: Math.max(1, Math.floor((room - 130) / (all.length > 9 ? 62 : 48)) + 1)
            readonly property int from: Math.max(0, Math.min(all.findIndex(s => s.active) - Math.floor(most / 2), all.length - most))
            readonly property var shown: all.slice(from, from + most)
            readonly property int activeIndex: shown.findIndex(s => s.active)
            // how wide both halves are on the ultrawide
            readonly property real half: Math.min(room, Math.max(width, 560))

            function widthAt(step) {
                let sum = 0;
                for (const item of children) if (item.need) sum += item.need(step);
                return sum;
            }

            x: time.x - width

            Repeater {
                id: spaceRepeater

                model: ScriptModel {
                    values: spaces.shown
                }

                delegate: Space {}
            }
        }

        ClockCell {
            id: time

            anchors.horizontalCenter: parent.horizontalCenter
            implicitHeight: 56
            padLeft: 35
            padRight: 35
            spacing: 14
            panel: month
            data: Tab {
                // the plug beside it has its own there
                leftFillet: spaces.activeIndex !== spaces.shown.length - 1
            }

            Word {
                Layout.alignment: Qt.AlignBaseline
                text: Qt.formatTime(time.date, "HH:mm")
                stretch: 70
                weight: 760
                font.pixelSize: 38
            }

            Word {
                Layout.alignment: Qt.AlignBaseline
                visible: !root.compact
                text: root.locale.toString(time.date, "ddd dd.MM").replace(". ", " ")
                color: root.soft
                weight: 560
                font.pixelSize: 21
            }
        }

        // cut off at the sheet's end while that moves
        Item {
            id: media

            readonly property real room: root.rightFrom - root.gap - x - pad
            readonly property real pad: root.compact ? 26 : 33
            readonly property real keysWidth: root.player ? keys.width + 15 : 0
            // beside the text; the level meter comes on top
            readonly property real chrome: 31 + track.iconWidth + keysWidth + 9
            // with a player that of the track, also while a notification takes its place: the keys stay
            readonly property real textNeed: root.player ? Math.max(titleSize.implicitWidth, artistSize.implicitWidth) : Math.max(song.implicitWidth, detail.implicitWidth)
            readonly property bool metered: root.player !== null && chrome + textNeed + 43 <= need
            readonly property real need: {
                if (!root.player && !root.note) return 0;
                if (!root.compact) return spaces.half;
                return Math.min(room, chrome + Math.max(textNeed, 120) + (root.player ? 43 : 0));
            }

            x: time.x + time.width
            width: need + pad
            height: 56
            clip: true

            Behavior on width {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Cell {
                id: track

                readonly property real iconWidth: art.status === Image.Ready && !root.compact && !root.note ? 42 : root.iconSize
                readonly property real textRoom: media.need - media.chrome - (media.metered && !root.note ? 43 : 0)
                readonly property bool holdsCard: true

                x: 6
                visible: (root.player !== null || root.note !== null) && textRoom > 40
                implicitHeight: 56
                padLeft: 10
                padRight: 8
                spacing: 15
                hoverable: false
                panel: root.note || !root.player ? null : cards.media
                onClicked: {
                    if (root.note) Notifs.panelOpen = true;
                    else root.player.togglePlaying();
                }
                onScrolled: steps => {
                    if (root.player) Readout.trackScrolled(steps);
                }
                data: Tab {}

                Item {
                    implicitWidth: track.iconWidth
                    implicitHeight: 42

                    Sym {
                        anchors.centerIn: parent
                        visible: !cover.visible
                        text: root.note ? "󰂚" : Readout.playerIcon
                        color: root.note ? Theme.accWindow : Theme.accMedia
                    }

                    ClippingRectangle {
                        id: cover

                        anchors.fill: parent
                        visible: track.iconWidth === 42
                        radius: 10
                        color: "transparent"

                        Image {
                            id: art

                            anchors.fill: parent
                            source: root.compact ? "" : root.player?.trackArtUrl ?? ""
                            sourceSize: Qt.size(84, 84)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                }

                Column {
                    Layout.preferredWidth: track.textRoom

                    Marquee {
                        id: song

                        width: Math.min(implicitWidth, track.textRoom)
                        text: root.note ? root.flat(root.note.summary) || root.flat(root.note.appName) : Readout.title
                        family: "Archivo"
                        axes: ({ wdth: 74, wght: 680 })
                        pixelSize: 22
                        renderType: Text.CurveRendering
                        fade: true
                        fadeOut: true
                        rolling: Readout.playing && !root.note
                    }

                    Mono {
                        id: detail

                        width: Math.min(implicitWidth, track.textRoom)
                        visible: text !== "" && text !== song.text
                        text: root.flat(root.note ? root.note.appName : root.player?.trackArtist)
                        elide: Text.ElideRight
                        font.pixelSize: 16
                    }
                }

                LevelMeter {
                    visible: media.metered && !root.note
                    playing: Readout.playing
                    color: Theme.accClock
                }
            }

            Row {
                id: keys

                x: media.need - width - 9
                y: 9
                visible: root.player !== null
                spacing: 6

                Key {
                    glyph: "󰒮"
                    onClicked: root.player.previous()
                }

                Key {
                    glyph: Readout.playing ? "󰏤" : "󰐊"
                    onClicked: root.player.togglePlaying()
                }

                Key {
                    glyph: "󰒭"
                    onClicked: root.player.next()
                }
            }
        }

        RowLayout {
            id: controls

            x: stage.width - width
            spacing: 0

            Gauge {
                readonly property bool holdsCard: true

                glyph: Readout.netIcon
                tint: Sys.netDevice ? Theme.accWifi : Theme.fgDim
                word: !Sys.netDevice ? "off" : Sys.wifi ? `${Sys.wifiStrength} %` : ""
                ink: Sys.netDevice ? Theme.fg : Theme.fgDim
                panel: cards.net
            }

            Gauge {
                readonly property bool down: Readout.vpnKind === "down"
                readonly property bool holdsCard: true

                glyph: down ? "󰦜" : "󰕥"
                tint: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : Theme.fgDim
                word: root.compact ? "" : down ? "off" : Vpn.label
                ink: down ? Theme.fgDim : Theme.fg
                maxWidth: 210
                panel: cards.vpn
            }

            // a muted microphone stays in sight
            Gauge {
                readonly property bool holdsCard: true

                visible: Readout.source !== null && Readout.micOff
                glyph: Readout.micIcon
                red: true
                panel: cards.levels
                onClicked: Readout.micClicked()
            }

            Gauge {
                readonly property bool holdsCard: true
                // the sheet with the dials stays where it is when the number gets a third digit
                readonly property real hang: width - 45 - twoDigits.implicitWidth / 2

                glyph: Readout.volumeIcon
                tint: Theme.accVolume
                word: `${Readout.volume} %`
                level: Readout.muted ? 0 : Readout.volume
                red: Readout.muted
                panel: cards.levels
                onClicked: button => Readout.volumeClicked(button)
                onScrolled: steps => Readout.volumeScrolled(steps)
            }

            Gauge {
                readonly property bool holdsCard: true

                visible: Sys.battery !== null
                glyph: Readout.charging ? "󰂄" : alarm ? "󱃍" : Readout.batteryLow ? "󰂃" : Readout.batteryIcon
                tint: Readout.charging ? Theme.stCharging : Readout.batteryLow ? Theme.stWarning : Theme.accBattery
                word: `${Readout.charge} %`
                ink: Readout.batteryLow ? Theme.stWarning : Theme.fg
                level: Readout.charge
                alarm: Readout.batteryCritical
                panel: cards.battery
            }

            Rectangle {
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                implicitWidth: 1
                implicitHeight: 26
                color: Base16.base03
            }

            Cell {
                id: chevron

                readonly property bool holdsCard: true
                // the icon in its sheet that has its menu open here
                property Item menuHolder: null
                readonly property bool busy: menuHolder !== null

                visible: tray.folds && Readout.trayItems.length > 0
                implicitHeight: 56
                padLeft: 12
                padRight: 12
                hoverable: false
                panel: trayList
                data: Tab {
                    Binding on open {
                        when: chevron.busy
                        value: true
                    }
                }

                Sym {
                    text: "󰅀"
                    color: root.soft
                }
            }

            Row {
                id: tray

                readonly property bool folds: root.compact || Readout.trayItems.length > 12

                visible: !folds

                Repeater {
                    model: ScriptModel {
                        values: tray.folds ? [] : Readout.trayItems
                    }

                    delegate: TrayIcon {
                        id: icon

                        readonly property bool busy: menuOpen

                        implicitHeight: 56
                        padLeft: 8
                        padRight: 8
                        iconSize: 23 / root.k
                        colorful: true
                        roomyMenu: true
                        onMenuOpenChanged: if (menuOpen) root.host.card.leave(icon)
                        data: Tab {
                            Binding on open {
                                when: icon.menuOpen
                                value: true
                            }
                        }
                    }
                }
            }

            Cell {
                id: idle

                implicitHeight: 56
                padLeft: 7
                padRight: 7
                hoverable: false
                tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                onClicked: Sys.idleInhibited = !Sys.idleInhibited
                data: Tab {}

                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 40
                    radius: 12
                    color: Sys.idleInhibited ? Theme.accClock : "transparent"

                    Sym {
                        anchors.centerIn: parent
                        text: Sys.idleInhibited ? "󰅶" : "󰛊"
                        color: Sys.idleInhibited ? Theme.onAccent : root.soft
                    }
                }
            }

            Head {
                id: bell

                implicitWidth: (root.compact ? 68 : 88) / root.k
                glyph: Notifs.dnd ? (Notifs.count > 0 ? "󰂛" : "󰪑") : Notifs.count > 0 ? "󰂚" : "󰂜"
                ink: Notifs.count === 0 ? root.soft : Notifs.dnd ? Theme.fg : Theme.accWindow
                shift: root.compact ? -3 : -5
                tip: Readout.bellTip
                onClicked: button => Readout.bellClicked(button)
            }
        }
    }

    // what hangs below
    component Page: Item {
        default property alias content: column.data

        implicitWidth: column.implicitWidth
        implicitHeight: column.implicitHeight

        Column {
            id: column

            padding: 28
            topPadding: 22
            bottomPadding: 24
            spacing: 20
        }
    }

    component Heading: Item {
        property alias text: headline.text
        property alias fact: fact.text

        height: 48

        Title {
            id: headline

            anchors.bottom: parent.bottom
            font.pixelSize: 56
            lineHeight: 1
            anchors.bottomMargin: -10
        }

        Mono {
            id: fact

            anchors {
                right: parent.right
                bottom: parent.bottom
            }
        }
    }

    component Hint: Mono {
        topPadding: 14
        font.pixelSize: 14

        Rectangle {
            width: parent.width
            height: 1
            color: Base16.base02
        }
    }

    Component {
        id: month

        Page {
            Heading {
                readonly property date shown: new Date(time.date.getFullYear(), time.date.getMonth() + time.offset, 1)

                width: calendar.width
                text: time.mode === 1 ? calendar.shownYear : root.locale.toString(time.date, "ddd dd.MM").replace(". ", " ")
                fact: time.mode === 1 ? "" : root.locale.toString(shown, "MMMM yyyy")
            }

            Calendar {
                id: calendar

                width: implicitWidth
                height: implicitHeight
                mode: time.mode
                offset: time.offset
                today: time.date
                roomy: true
                bare: true
            }

            Hint {
                width: calendar.width
                text: time.mode === 0 ? "Scroll: month, right click: year" : "Scroll: year, right click: month"
            }
        }
    }

    Component {
        id: trayList

        Item {
            implicitWidth: trayGrid.implicitWidth + 28
            implicitHeight: trayGrid.implicitHeight + 32

            Grid {
                id: trayGrid

                x: 14
                y: 14
                columns: Math.ceil(Readout.trayItems.length / 12)

                Repeater {
                    model: ScriptModel {
                        values: Readout.trayItems
                    }

                    delegate: TrayIcon {
                        id: row

                        width: 212
                        implicitHeight: 46
                        padLeft: 16
                        spacing: 14
                        iconSize: 28
                        colorful: true
                        roomyMenu: true
                        menuAnchor: chevron
                        // the menu takes the place of this sheet
                        onMenuOpenChanged: {
                            if (menuOpen) {
                                chevron.menuHolder = this;
                                root.host.card.leave(chevron);
                            } else if (chevron.menuHolder === this) {
                                chevron.menuHolder = null;
                            }
                        }
                        data: Rectangle {
                            z: -1
                            anchors.fill: parent
                            visible: row.hovered
                            radius: 13
                            color: Theme.accClock
                        }

                        Mono {
                            Layout.maximumWidth: 138
                            text: root.flat(row.tip)
                            elide: Text.ElideRight
                            color: row.hovered ? Theme.onAccent : Theme.fg
                            font.pixelSize: 16
                        }
                    }
                }
            }
        }
    }

    Cards {
        id: cards

        host: root.host.card
        look: ({ card: root.cardColor, display: "Archivo", radius: 12, raised: root.raised, stretch: 74, weight: 760 })
    }
}
