import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../notifications/styles/capsule"
import "../charts"

// Four floating capsules: session and machine on the left, the clock in the exact middle between
// music and date, controls on the right.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property real cardRadius: 28
    readonly property real cardGap: 14
    readonly property Region mask: Region {
        Region { item: session; radius: session.radius }
        Region { item: machine; radius: machine.radius }
        Region { item: centre; radius: centre.radius }
        Region { item: controls; radius: controls.radius }
    }
    readonly property Region blurRegion: mask

    readonly property real edge: (compact ? 20 : 24) - Theme.railMarginSide
    readonly property real gap: compact ? 14 : 20
    readonly property var locale: Qt.locale("de_DE")
    readonly property color level: Theme.accClock

    readonly property var player: Sys.player
    readonly property bool playing: Readout.playing
    property real position: 0
    readonly property var note: Readout.note

    // a tray icon with its menu open keeps the tray from folding under it
    property Item menuHolder: null
    // the notification panel hangs below in the same look, so the controls become as wide as its column
    readonly property bool docked: Notifs.panelOpen && Notifs.style === "capsule" && Notifs.panelScreen === host.screen?.name
    property real dock: docked ? 1 : 0

    Behavior on dock {
        NumberAnimation { duration: Theme.animDrawer; easing.type: Easing.OutCubic }
    }

    // the position only changes when asked for
    Timer {
        interval: 2000
        repeat: true
        running: root.player !== null
        triggeredOnStart: true
        onTriggered: root.position = root.player.length > 0 ? root.player.position / root.player.length : 0
    }

    component Glass: Item {
        id: glass

        property bool lit: false
        readonly property real radius: height / 2

        height: Theme.railHeight

        RectangularShadow {
            anchors.fill: parent
            radius: glass.radius
            blur: 12
            spread: -5
            offset.y: 7
            color: Theme.light ? Qt.alpha(Base16.base05, 0.34) : Qt.alpha(Theme.crust, 0.6)
        }

        Rectangle {
            anchors.fill: parent
            radius: glass.radius
            color: Qt.alpha(Base16.base00, 0.9)
            border.width: glass.lit ? 1.5 : 1
            // nothing is painted under a border: fainter, the rim is only as visible as the wallpaper is bright
            border.color: Qt.alpha(root.level, glass.lit ? 0.7 : 0.45)
        }
    }

    // red outline and tint: the only alarm there is
    component Alarm: Rectangle {
        z: -1
        radius: height / 2
        color: Qt.alpha(Theme.stCritical, 0.24)
        border.width: 1.5
        border.color: Theme.stCritical
    }

    // a ring around an icon, and the number or a word behind it
    component Gauge: Cell {
        id: gauge

        property string glyph: ""
        property color tint: Theme.fg
        property color ink: Theme.fg
        property real value: 0
        property string unit: "%"
        property string word: ""
        property bool plain: false
        property bool alarm: false

        // the hover pill reaches into the gap to the next one, the alarm doesn't
        Layout.rightMargin: alarm ? 0 : -padRight
        implicitHeight: 36
        padLeft: 0
        padRight: alarm ? 14 : plain ? 0 : 10
        spacing: 8
        data: Alarm {
            anchors.fill: parent
            visible: gauge.alarm
        }

        ProgressRing {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            thickness: 2.8
            progress: gauge.value / 100

            Sym {
                anchors.centerIn: parent
                text: gauge.glyph
                font.pixelSize: 18
                color: gauge.alarm ? Theme.fg : gauge.tint
            }
        }

        // wide enough for two digits, so a changing load doesn't push its neighbours around
        Row {
            visible: !gauge.plain && gauge.word === ""
            Layout.minimumWidth: 30
            spacing: 1

            Mono {
                id: number

                text: Math.round(gauge.value)
                color: gauge.alarm ? Theme.fg : gauge.ink
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }

            Mono {
                anchors.baseline: number.baseline
                text: gauge.unit
                color: Base16.subtext0
                font.pixelSize: 14
            }
        }

        Label {
            visible: gauge.word !== ""
            text: gauge.word
            color: Base16.subtext0
            font.pixelSize: 16
        }
    }

    // a round key; `on` fills it with the accent
    component Lens: Cell {
        id: lens

        property string glyph: ""
        property real size: 19
        property color ink: Base16.subtext0
        property color fill: "transparent"
        property bool rim: false
        property bool on: false

        implicitHeight: 36
        padLeft: 0
        padRight: 0
        hoverable: !on
        data: Rectangle {
            z: -1
            anchors.fill: parent
            radius: height / 2
            color: lens.on ? root.level : lens.fill
            border.width: lens.rim ? 1 : 0
            border.color: Qt.alpha(Base16.base05, 0.14)
        }

        Sym {
            Layout.preferredWidth: 36
            text: lens.glyph
            font.pixelSize: lens.size
            color: lens.on ? Theme.onAccent : lens.ink
        }
    }

    component Sep: Item {
        Layout.fillWidth: true
        implicitWidth: 2 * root.gap + 1
        implicitHeight: 22

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: parent.height
            color: Qt.alpha(Base16.base05, 0.16)
        }
    }

    component Space: Cell {
        id: space

        required property var modelData
        readonly property bool active: modelData.active
        readonly property bool urgent: modelData.urgent
        readonly property string number: Spaces.number(modelData)
        readonly property color ink: active ? Theme.onAccent : Theme.fg

        implicitHeight: 36
        padLeft: active ? 14 : 12
        padRight: active ? 17 : urgent ? 14 : 12
        spacing: 7
        hoverable: !active && !urgent
        opacity: active || urgent || !Niri.isEmpty(root.host.screen?.name, modelData.name) ? 1 : 0.58
        clip: true
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)
        data: [
            Rectangle {
                z: -1
                anchors.fill: parent
                visible: space.active
                radius: height / 2
                color: root.level
            },
            Alarm {
                id: alarm

                anchors.fill: parent
                visible: space.urgent && !space.active

                SequentialAnimation on opacity {
                    running: alarm.visible
                    loops: Animation.Infinite

                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }
        ]

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Sym {
            text: Spaces.icon(space.modelData)
            font.pixelSize: 21
            color: space.active || space.urgent ? space.ink : Base16.subtext0
        }

        Mono {
            text: space.number
            color: space.ink
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }

        Label {
            Layout.maximumWidth: 180
            visible: space.modelData.name !== space.number && (space.urgent || space.active && !root.compact)
            text: space.modelData.name
            elide: Text.ElideRight
            color: space.ink
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
    }

    Glass {
        id: session

        x: root.edge
        width: sessionRow.implicitWidth + 10

        RowLayout {
            id: sessionRow

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Lens {
                Layout.rightMargin: 6
                glyph: "󰐥"
                ink: Theme.accPower
                fill: Qt.alpha(root.level, 0.17)
                onClicked: Power.open = !Power.open
            }

            Repeater {
                model: ScriptModel {
                    values: Spaces.of(root.host.screen)
                }

                delegate: Space {}
            }
        }
    }

    Glass {
        id: machine

        readonly property string heat: Sys.temp?.cls ?? ""
        // ten workspaces on the laptop: the rings have to do, or they would reach the clock
        readonly property bool tight: root.width / 2 - session.width < 380

        x: session.x + session.width + 12
        width: machineRow.implicitWidth + (heat === "critical" || tight ? 10 : 25)
        lit: cpu.hovered

        RowLayout {
            id: machineRow

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18

            Gauge {
                id: cpu

                readonly property bool holdsCard: true

                glyph: "󰻠"
                tint: Theme.accCpu
                value: Sys.cpu
                plain: machine.tight
                panel: cards.cpu
            }

            Gauge {
                readonly property bool holdsCard: true

                glyph: "󰍛"
                tint: Theme.accMemory
                value: Sys.mem.pct
                plain: machine.tight
                panel: cards.ram
            }

            Gauge {
                readonly property bool holdsCard: true
                readonly property bool warm: machine.heat === "warning"

                visible: Sys.temp !== null
                glyph: warm || alarm ? "󰸁" : "󰔏"
                tint: warm ? Theme.stWarning : Theme.accTemp
                ink: warm ? Theme.stWarning : Theme.fg
                value: Sys.temp?.value ?? 0
                unit: "°"
                plain: machine.tight && !alarm
                alarm: machine.heat === "critical"
                panel: cards.temp
            }
        }
    }

    Glass {
        id: centre

        // both halves give way alike, so the clock stays where it is; what no longer fits into them goes
        readonly property real half: Math.max(0, Math.min(root.compact ? 262 : 400, root.width / 2 - time.width / 2 - 8 - Math.max(machine.x + machine.width, root.width - controls.x)))
        readonly property real room: half - 5 - 48

        anchors.horizontalCenter: parent.horizontalCenter
        width: time.width + 2 * half
        lit: time.hovered || root.note !== null

        Cell {
            id: track

            readonly property string title: root.note ? root.note.summary : Readout.title
            readonly property bool holdsCard: true

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            visible: (root.note !== null || root.player !== null) && centre.room > 0
            implicitHeight: 36
            padLeft: 0
            padRight: 14
            spacing: 12
            panel: root.note || !root.player ? null : cards.media
            onClicked: {
                if (root.note) Notifs.panelOpen = true;
                else root.player.togglePlaying();
            }
            onScrolled: steps => {
                if (!root.note) Readout.trackScrolled(steps);
            }

            Item {
                implicitWidth: 36
                implicitHeight: 36

                SenderIcon {
                    anchors.centerIn: parent
                    visible: root.note !== null
                    width: 28
                    height: 28
                    notification: root.note
                }

                ProgressRing {
                    anchors.fill: parent
                    visible: root.note === null
                    thickness: 2.8
                    progress: root.position

                    Sym {
                        anchors.centerIn: parent
                        visible: art.status !== Image.Ready
                        text: Readout.playerIcon
                        font.pixelSize: 18
                        color: Theme.accMedia
                    }

                    ClippingRectangle {
                        anchors.centerIn: parent
                        visible: art.status === Image.Ready
                        width: 28
                        height: 28
                        radius: 14
                        color: "transparent"

                        Image {
                            id: art

                            anchors.fill: parent
                            source: root.player?.trackArtUrl ?? ""
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                }
            }

            Marquee {
                visible: centre.room > 60
                Layout.preferredWidth: Math.min(implicitWidth, centre.room)
                room: root.compact ? centre.room : Infinity
                text: track.title
                detail: root.note ? root.note.appName : root.player?.trackArtist ?? ""
                family: "NotoSans Nerd Font"
                pixelSize: 19
                weight: Font.Normal
                fade: true
                fadeOut: true
                rolling: root.playing || root.note !== null
            }
        }

        Label {
            anchors {
                right: time.left
                verticalCenter: parent.verticalCenter
            }
            visible: root.note === null && root.player === null && implicitWidth + 16 < centre.half
            text: root.locale.toString(time.date, "dddd")
            color: Base16.subtext0
            font.pixelSize: 19
        }

        ClockCell {
            id: time

            anchors.centerIn: parent
            implicitHeight: 36
            padLeft: 22
            padRight: 22

            Label {
                text: Qt.formatTime(time.date, "HH:mm")
                font.pixelSize: 30
                font.weight: Font.Light
            }
        }

        Label {
            anchors {
                left: time.right
                verticalCenter: parent.verticalCenter
            }
            visible: x + implicitWidth + 8 < (media.visible ? media.x : centre.width - 8)
            // "So. 6. Dez." without the dots of the abbreviations
            text: root.player ? root.locale.toString(time.date, "ddd d. MMM").replace(/\.(?= \d|$)/g, "") : root.locale.toString(time.date, "d. MMMM")
            color: Base16.subtext0
            font.pixelSize: root.player ? 16 : 19
        }

        RowLayout {
            id: media

            anchors {
                right: parent.right
                rightMargin: 5
                verticalCenter: parent.verticalCenter
            }
            visible: root.player !== null && centre.half > 112
            spacing: 0

            LevelMeter {
                visible: centre.half > 150
                Layout.rightMargin: 10
                playing: root.playing
                color: root.level
            }

            Lens {
                glyph: "󰒮"
                size: 21
                ink: Theme.accMedia
                onClicked: root.player.previous()
            }

            Lens {
                glyph: root.playing ? "󰏤" : "󰐊"
                size: 21
                ink: Theme.accMedia
                fill: Qt.alpha(Base16.base02, 0.9)
                rim: true
                onClicked: root.player.togglePlaying()
            }

            Lens {
                glyph: "󰒭"
                size: 21
                ink: Theme.accMedia
                onClicked: root.player.next()
            }
        }
    }

    Glass {
        id: controls

        readonly property real natural: controlsRow.implicitWidth + 10

        x: root.width - root.edge - width
        width: natural + Math.max(0, (root.compact ? 540 : 680) - natural) * root.dock
        lit: root.docked || audio.hovered

        RowLayout {
            id: controlsRow

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            width: controls.width - 10
            spacing: 0

            RowLayout {
                id: audio

                // also while the levels card is up, or the drawer would close under it
                readonly property bool hovered: audioHover.hovered || root.host.card.wanted && root.host.card.panel === cards.levels

                spacing: 0

                HoverHandler {
                    id: audioHover
                }

                Drawer {
                    open: Sys.backlight !== null && (audio.hovered || !root.compact)

                    Gauge {
                        readonly property bool holdsCard: true

                        Layout.rightMargin: root.gap - padRight
                        glyph: Readout.brightnessIcon
                        tint: Theme.accBacklight
                        value: Readout.brightness
                        panel: cards.levels
                        onScrolled: steps => Sys.stepBacklight(steps)
                    }
                }

                Drawer {
                    // on the laptop only a muted microphone stays in sight
                    open: audio.hovered || Readout.source !== null && (!root.compact || Readout.micOff)

                    Gauge {
                        readonly property bool holdsCard: true

                        Layout.rightMargin: root.gap - padRight
                        glyph: Readout.micIcon
                        tint: Readout.micOff ? Theme.matchOnDark : Theme.accMic
                        value: Readout.micOff ? 0 : Readout.micVolume
                        word: Readout.micOff ? "off" : ""
                        panel: cards.levels
                        onClicked: Readout.micClicked()
                    }
                }

                Gauge {
                    readonly property bool holdsCard: true

                    glyph: Readout.volumeIcon
                    tint: Readout.muted ? Theme.matchOnDark : Theme.accVolume
                    value: Readout.muted ? 0 : Readout.volume
                    word: Readout.muted ? "off" : ""
                    panel: cards.levels
                    onClicked: button => Readout.volumeClicked(button)
                    onScrolled: steps => Readout.volumeScrolled(steps)
                }
            }

            Gauge {
                readonly property bool holdsCard: true

                Layout.leftMargin: root.gap
                visible: Sys.battery !== null
                glyph: Readout.charging ? "󱐋" : alarm ? "󰂃" : Readout.batteryIcon
                tint: Readout.charging ? Theme.stCharging : Readout.batteryLow ? Theme.stWarning : Theme.accBattery
                ink: Readout.batteryLow ? Theme.stWarning : Theme.fg
                value: Readout.charge
                alarm: Readout.batteryCritical
                panel: cards.battery
            }

            Sep {}

            Gauge {
                readonly property bool holdsCard: true

                glyph: Readout.netIcon
                tint: Sys.netDevice ? Theme.accWifi : Base16.subtext0
                value: Sys.wifi ? Sys.wifiStrength : Sys.netDevice ? 100 : 0
                plain: Sys.netDevice !== null && !Sys.wifi
                word: Sys.netDevice ? "" : "offline"
                panel: cards.net
            }

            Cell {
                readonly property bool holdsCard: true

                Layout.leftMargin: root.gap - padLeft
                Layout.rightMargin: -padRight
                implicitHeight: 36
                spacing: 8
                panel: cards.vpn

                Sym {
                    text: Readout.vpnKind === "down" ? "󰦞" : "󰖂"
                    font.pixelSize: 20
                    color: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : Base16.subtext0
                }

                Label {
                    Layout.maximumWidth: 180
                    visible: text !== "" && !root.compact
                    text: Vpn.label
                    elide: Text.ElideRight
                    font.pixelSize: 17
                }
            }

            Sep {}

            Lens {
                glyph: Sys.idleInhibited ? "󰅶" : "󰾪"
                size: 21
                on: Sys.idleInhibited
                tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                onClicked: Sys.idleInhibited = !Sys.idleInhibited
            }

            RowLayout {
                Layout.leftMargin: root.compact ? 4 : 8
                Layout.rightMargin: 10
                spacing: 0

                HoverHandler {
                    id: trayHover
                }

                Sym {
                    Layout.preferredWidth: 18
                    visible: root.compact && Readout.trayItems.length > 3
                    text: "󰅁"
                    rotation: tray.open ? 180 : 0
                    font.pixelSize: 20
                    color: Base16.subtext0
                }

                Drawer {
                    id: tray

                    // three fit beside the open audio drawer. folding them only then would move the volume
                    // away from under the pointer
                    open: !root.compact || Readout.trayItems.length <= 3 || trayHover.hovered || root.menuHolder !== null

                    Repeater {
                        model: ScriptModel {
                            values: Readout.trayItems
                        }

                        delegate: TrayIcon {
                            id: icon

                            padLeft: 6
                            padRight: 6
                            iconSize: 22
                            colorful: true
                            roomyMenu: true
                            onMenuOpenChanged: {
                                if (menuOpen) root.menuHolder = this;
                                else if (root.menuHolder === this) root.menuHolder = null;
                            }
                            data: Rectangle {
                                z: -1
                                anchors.centerIn: parent
                                visible: icon.menuOpen
                                width: 34
                                height: 34
                                radius: 17
                                color: Qt.alpha(Base16.base05, 0.14)
                            }
                        }
                    }
                }
            }

            Lens {
                glyph: Notifs.dnd ? "󰽥" : Notifs.count > 0 ? "󰂚" : "󰂜"
                ink: Notifs.dnd ? root.level : Notifs.count > 0 ? Theme.accWindow : Base16.subtext0
                fill: Notifs.dnd || Notifs.count > 0 ? Qt.alpha(root.level, 0.17) : Qt.alpha(Base16.base05, 0.08)
                on: Notifs.panelOpen
                tip: Readout.bellTip
                onClicked: button => Readout.bellClicked(button)
                data: Rectangle {
                    x: 25
                    y: -1
                    visible: Notifs.count > 0 && !Notifs.panelOpen
                    width: 12
                    height: 12
                    radius: 6
                    color: Theme.fg
                    border.width: 2
                    border.color: Base16.base00
                }
            }
        }
    }

    Cards {
        id: cards

        host: root.host.card
        look: ({ card: Base16.base00, display: "NotoSans Nerd Font", strong: Theme.fg })
    }
}
