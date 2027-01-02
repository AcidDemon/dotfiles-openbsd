import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.bar
import qs.theme
import "../../notifications/styles/capsule" as Capsules
import "../../notifications/styles/dayboard"
import "../charts"

// The Launchpad launcher's dock as a bar: one plate with the clock on the screen's centre line.
// Every group lies in its own well; the clock stands free, with one line for what happens now beside it.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property real cardRadius: 20
    readonly property real cardGap: 8
    readonly property Region mask: Region {
        item: plate
        radius: plate.radius
    }
    readonly property Region blurRegion: mask

    readonly property color off: Qt.tint(Base16.mantle, Qt.alpha(Theme.fg, Theme.light ? 0.74 : 0.54))
    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property real wellGap: compact ? 10 : 26
    // a tray icon with its menu open keeps the tray from folding under it
    property Item menuHolder: null

    // what the parts of a row would take with everything shown, or without the icons of workspaces
    function widthOf(row, slim) {
        let sum = 0;
        for (const item of row.children) if (item.visible && item.full) sum += row.spacing + (slim ? item.slim : item.full);
        return sum;
    }

    Look {
        id: look
    }

    component Well: Rectangle {
        default property alias content: row.data

        implicitWidth: row.implicitWidth + 6
        implicitHeight: 36
        radius: 12
        color: Theme.light ? Qt.alpha(Theme.fg, 0.07) : Qt.alpha(Theme.crust, 0.55)
        border.width: 1
        border.color: Qt.alpha(Theme.fg, 0.07)

        RowLayout {
            id: row

            x: 3
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
        }
    }

    component Tile: Cell {
        id: tile

        property real radius: 9
        property bool on: false
        property color fill: on ? Theme.accClock : Qt.alpha(Theme.fg, hovered ? 0.18 : 0.09)

        implicitHeight: 30
        padLeft: 11
        padRight: 11
        spacing: 8
        hoverable: false
        data: Rectangle {
            z: -1
            anchors.fill: parent
            radius: tile.radius
            color: tile.fill

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
        }
    }

    // a square tile that is only an icon
    component IconTile: Tile {
        id: iconTile

        property string glyph: ""
        property color ink: look.soft
        property real side: 38

        padLeft: 0
        padRight: 0

        Glyph {
            Layout.preferredWidth: iconTile.side
            horizontalAlignment: Text.AlignHCenter
            text: iconTile.glyph
            size: 21
            color: iconTile.on ? Theme.onAccent : iconTile.ink
        }
    }

    // without a tile: it only tells
    component Reading: Tile {
        id: reading

        property string glyph: ""
        property color tint: Theme.fg
        property color ink: Theme.fg
        property string value: ""
        property real maxWidth: Infinity
        property bool bare: false
        property bool alarm: false
        // a fine line to the value before it
        property bool ruled: false
        readonly property real pad: root.compact ? 8 : 15
        property real full: 21 + 2 * pad + (value === "" ? 0 : label.implicitWidth + spacing)

        padLeft: pad
        padRight: pad
        spacing: 7
        fill: alarm ? Theme.stCritical : Qt.alpha(Theme.fg, hovered ? 0.12 : 0)

        Rectangle {
            parent: reading
            visible: reading.ruled
            y: 6
            width: 1
            height: parent.height - 12
            color: Qt.alpha(Theme.fg, 0.16)
        }

        Glyph {
            Layout.preferredWidth: 21
            horizontalAlignment: Text.AlignHCenter
            text: reading.glyph
            size: 21
            color: reading.alarm ? look.onCritical : reading.tint
            pulsing: reading.alarm
        }

        Txt {
            id: label

            Layout.maximumWidth: reading.maxWidth
            visible: text !== "" && (reading.alarm || !reading.bare)
            text: reading.value
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: reading.alarm ? look.onCritical : reading.ink
            font.pixelSize: 17
            font.weight: reading.alarm ? Font.Bold : Font.Medium
        }
    }

    // a level to scroll on; blue, and empty when muted
    component Level: Tile {
        id: level

        property string glyph: ""
        property color tint: Theme.fg
        property int value: 0
        property bool muted: false
        property string word: "Mute"
        property bool track: !root.compact

        Glyph {
            Layout.preferredWidth: 21
            horizontalAlignment: Text.AlignHCenter
            text: level.glyph
            size: 21
            color: level.muted ? Theme.matchOnDark : level.tint
        }

        Track {
            visible: level.track
            Layout.preferredWidth: 52
            implicitHeight: 6
            value: level.muted ? 0 : level.value / 100
        }

        Txt {
            text: level.muted ? level.word : `${level.value}%`.padStart(3)
            font.pixelSize: 17
        }
    }

    component Space: Tile {
        id: space

        required property var modelData
        readonly property bool urgent: modelData.urgent && !modelData.active
        readonly property bool open: modelData.active || urgent
        readonly property bool empty: !open && Niri.isEmpty(root.host.screen?.name, modelData.name)
        readonly property string number: Spaces.number(modelData)
        readonly property bool named: open && modelData.name !== number && modelData.name !== ""
        readonly property color ink: urgent ? look.onCritical : modelData.active ? Theme.onAccent : empty ? root.off : Theme.fg
        readonly property real full: padLeft + Math.max(21, icon.implicitWidth) + spacing + key.implicitWidth + padRight + (named ? Math.min(160, name.implicitWidth) + spacing : 0)
        readonly property real slim: open ? full : padLeft + key.implicitWidth + padRight

        padLeft: open ? 13 : 11
        padRight: open ? 8 : 11
        spacing: open ? 9 : 7
        radius: 15
        on: modelData.active
        fill: urgent ? Theme.stCritical : on ? Theme.accClock : Qt.alpha(Theme.fg, hovered ? 0.18 : 0)
        clip: true
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Glyph {
            id: icon

            Layout.minimumWidth: 21
            horizontalAlignment: Text.AlignHCenter
            visible: space.open || !session.tight
            text: Spaces.icon(space.modelData)
            size: 21
            color: space.open || space.empty ? space.ink : look.soft
            pulsing: space.urgent
        }

        Txt {
            id: name

            Layout.maximumWidth: 160
            visible: space.named && !session.cramped
            text: space.modelData.name
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: space.ink
            font.pixelSize: 17
            font.weight: Font.Bold
        }

        Rectangle {
            id: key

            implicitWidth: space.open ? Math.max(22, digits.implicitWidth + 10) : digits.implicitWidth
            implicitHeight: 22
            radius: 7
            color: "transparent"
            border.width: space.open ? 1 : 0
            border.color: Qt.alpha(space.ink, 0.5)

            Txt {
                id: digits

                anchors.centerIn: parent
                text: space.number
                color: space.ink
                font.pixelSize: space.open ? 15 : 17
                font.weight: space.open ? Font.Bold : Font.Medium
            }
        }
    }

    component MediaKey: IconTile {
        implicitHeight: 34
        side: 35
        ink: Theme.accMedia
        fill: Qt.alpha(Theme.fg, hovered ? 0.12 : 0)
    }

    RectangularShadow {
        anchors.fill: plate
        radius: plate.radius
        blur: 12
        spread: -5
        offset.y: 7
        color: Theme.light ? Qt.alpha(Theme.fg, 0.34) : Qt.alpha(Theme.crust, 0.6)
    }

    Rectangle {
        id: plate

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, 3000)
        height: Theme.railHeight
        radius: Theme.railRadius
        color: Qt.alpha(Theme.light ? Base16.base00 : Base16.mantle, 0.88)
        border.width: 1
        border.color: Qt.alpha(Theme.fg, 0.14)

        RowLayout {
            id: session

            // many workspaces: first the tunnel's name goes, then their icons, then the numbers of the machine, then their names
            readonly property real inner: bell.x - 12 - x - 44 - 3 * 6 - 2 * spacing
            readonly property real room: inner - root.widthOf(machine, false) - root.widthOf(network, false)
            readonly property bool tight: room < root.widthOf(spaces, false)
            readonly property real spare: room - root.widthOf(spaces, tight)
            readonly property bool bare: spare < 0
            // the numbers are at least 85 wide, with a cable and without a sensor
            readonly property bool cramped: spare < -85

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.wellGap

            Well {
                IconTile {
                    glyph: "󰐥"
                    ink: Theme.accPower
                    onClicked: Power.open = !Power.open
                }

                Item {
                    Layout.leftMargin: 6
                    implicitWidth: Math.min(spaces.implicitWidth, session.inner - machine.implicitWidth - network.implicitWidth)
                    implicitHeight: 30
                    clip: true

                    Row {
                        id: spaces

                        spacing: 4

                        Repeater {
                            model: ScriptModel {
                                values: Spaces.of(root.host.screen)
                            }

                            delegate: Space {}
                        }
                    }
                }
            }

            Well {
                RowLayout {
                    id: machine

                    spacing: 0

                    Reading {
                        readonly property bool holdsCard: true

                        // a load of 100 % must not change what fits
                        full: 69 + 2 * pad
                        glyph: "󰻠"
                        tint: Theme.accCpu
                        value: `${Math.round(Sys.cpu)}%`.padEnd(3)
                        bare: session.bare
                        panel: cards.cpu
                    }

                    Reading {
                        readonly property bool holdsCard: true

                        ruled: true
                        glyph: "󰍛"
                        tint: Theme.accMemory
                        value: `${Sys.mem.pct}%`
                        bare: session.bare
                        panel: cards.ram
                    }

                    Reading {
                        readonly property bool holdsCard: true
                        readonly property bool warm: Sys.temp?.cls === "warning"

                        ruled: true
                        visible: Sys.temp !== null
                        glyph: alarm ? "󰀦" : warm ? "󰸁" : "󰔏"
                        tint: warm ? Theme.stWarning : Theme.accTemp
                        ink: warm ? Theme.stWarning : Theme.fg
                        value: `${Sys.temp?.value ?? 0}°`
                        bare: session.bare
                        alarm: Sys.temp?.cls === "critical"
                        panel: cards.temp
                    }
                }
            }

            Well {
                RowLayout {
                    id: network

                    spacing: 0

                    Reading {
                        readonly property bool holdsCard: true

                        glyph: Readout.netIcon
                        tint: Sys.netDevice ? Theme.accWifi : root.off
                        ink: Sys.netDevice ? Theme.fg : root.off
                        value: !Sys.netDevice ? "off" : Sys.wifi ? `${Sys.wifiStrength}%` : ""
                        bare: session.bare
                        panel: cards.net
                    }

                    Reading {
                        readonly property bool down: Readout.vpnKind === "down"
                        readonly property bool holdsCard: true

                        ruled: true
                        full: 21 + 2 * pad
                        glyph: down ? "󰦞" : "󰖂"
                        tint: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : root.off
                        ink: down ? root.off : Theme.fg
                        value: down ? "off" : root.compact ? "" : Vpn.label
                        maxWidth: Math.min(180, session.spare - 7)
                        bare: session.spare < 50
                        panel: cards.vpn
                    }
                }
            }
        }

        IconTile {
            id: bell

            anchors {
                right: time.left
                verticalCenter: parent.verticalCenter
            }
            implicitHeight: 34
            radius: 11
            glyph: Notifs.dnd ? (Notifs.count > 0 ? "󰂛" : "󰪑") : Notifs.count > 0 ? "󰂚" : "󰂜"
            ink: Notifs.count > 0 ? Theme.accWindow : look.soft
            on: Notifs.dnd
            tip: Readout.bellTip
            onClicked: button => Readout.bellClicked(button)
        }

        ClockCell {
            id: time

            anchors.centerIn: parent
            implicitHeight: parent.height
            padLeft: 12
            padRight: 11

            Txt {
                text: Qt.formatTime(time.date, "HH:mm")
                color: look.ink
                font.pixelSize: 43
                font.weight: Font.ExtraLight
                font.letterSpacing: -1.3
            }
        }

        RowLayout {
            id: line

            // up to the controls; what no longer fits goes
            readonly property real room: controls.x - x - 8
            readonly property bool dated: !Readout.note && (time.hovered || !root.player)

            anchors {
                left: time.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 0

            Tile {
                Layout.leftMargin: 5
                visible: Readout.note !== null && line.room > 120
                implicitHeight: 34
                radius: 17
                fill: Theme.accClock
                padLeft: 7
                padRight: 16
                spacing: 10
                onClicked: Notifs.panelOpen = true

                Capsules.SenderIcon {
                    implicitWidth: 24
                    implicitHeight: 24
                    notification: Readout.note
                    onAccent: true
                }

                Txt {
                    id: sender

                    visible: text !== ":" && line.room > 320
                    Layout.maximumWidth: 200
                    text: `${(Readout.note?.appName ?? "").replace(/\s+/g, " ")}:`
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.onAccent
                    font.pixelSize: 18
                    font.weight: Font.Bold
                }

                Txt {
                    Layout.maximumWidth: line.room - 62 - (sender.visible ? sender.width + 10 : 0)
                    text: (Readout.note?.summary ?? "").replace(/\s+/g, " ")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.onAccent
                    font.pixelSize: 18
                }
            }

            Tile {
                id: track

                // beside the icon, the meter and the keys
                readonly property real room: line.room - 44 - (meter.visible ? 39 : 0) - 111
                readonly property bool holdsCard: true

                visible: !Readout.note && !line.dated && line.room > 155
                implicitHeight: 34
                radius: 11
                padLeft: 6
                padRight: 6
                spacing: 11
                fill: Qt.alpha(Theme.fg, hovered ? 0.12 : 0)
                panel: Readout.note || !root.player ? null : cards.media
                onClicked: root.player.togglePlaying()
                onScrolled: steps => Readout.trackScrolled(steps)

                Glyph {
                    Layout.preferredWidth: 21
                    horizontalAlignment: Text.AlignHCenter
                    text: Readout.playerIcon
                    size: 21
                    color: Theme.accMedia
                }

                Txt {
                    visible: text !== " —" && implicitWidth + track.spacing + song.implicitWidth <= track.room
                    text: `${(root.player?.trackArtist ?? "").replace(/\s+/g, " ")} —`
                    textFormat: Text.PlainText
                    color: look.soft
                    font.pixelSize: 18
                    font.weight: Font.Normal
                }

                Marquee {
                    id: song

                    visible: track.room > 60
                    Layout.preferredWidth: Math.min(implicitWidth, track.room)
                    text: Readout.title
                    color: look.ink
                    pixelSize: 18
                    weight: Font.Normal
                    fade: true
                    fadeOut: true
                    // a title only an open drawer cuts stays put
                    rolling: Readout.playing && !audio.hovered && !(tray.folds && tray.open)
                }

                LevelMeter {
                    id: meter

                    visible: line.room > 400
                    playing: Readout.playing
                    color: Theme.accClock
                }
            }

            Rectangle {
                Layout.leftMargin: 5
                visible: !Readout.note && !line.dated && line.room > 112
                implicitWidth: keys.implicitWidth
                implicitHeight: 34
                radius: 11
                color: Qt.alpha(Theme.fg, 0.09)

                Row {
                    id: keys

                    MediaKey {
                        glyph: "󰒮"
                        onClicked: root.player.previous()
                    }

                    MediaKey {
                        glyph: Readout.playing ? "󰏤" : "󰐊"
                        onClicked: root.player.togglePlaying()
                    }

                    MediaKey {
                        glyph: "󰒭"
                        onClicked: root.player.next()
                    }
                }

                Repeater {
                    model: 2

                    delegate: Rectangle {
                        required property int index

                        x: 35 * (index + 1)
                        width: 1
                        height: 34
                        color: Qt.alpha(Theme.fg, 0.14)
                    }
                }
            }

            component DateText: Txt {
                color: look.ink
                font.pixelSize: 26
                font.weight: Font.ExtraLight
                font.letterSpacing: -0.5
            }

            DateText {
                Layout.leftMargin: 6
                Layout.rightMargin: 14
                visible: line.dated && implicitWidth + day.implicitWidth + 20 < line.room
                text: root.locale.toString(time.date, "dddd")
                color: look.soft
            }

            DateText {
                id: day

                visible: line.dated && implicitWidth < line.room
                text: root.locale.toString(time.date, "d. MMMM")
            }
        }

        RowLayout {
            id: controls

            anchors {
                right: parent.right
                rightMargin: 5
                verticalCenter: parent.verticalCenter
            }
            spacing: root.wellGap

            Well {
                visible: Sys.battery !== null

                Reading {
                    readonly property bool holdsCard: true

                    glyph: Readout.charging ? "󰂄" : Readout.batteryIcon
                    tint: Readout.charging ? Theme.stCharging : Readout.batteryLow ? Theme.stWarning : Theme.accBattery
                    ink: Readout.batteryLow ? Theme.stWarning : Theme.fg
                    value: `${Readout.charge}%`
                    alarm: Readout.batteryCritical
                    panel: cards.battery
                }
            }

            Well {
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

                        Level {
                            readonly property bool holdsCard: true

                            Layout.rightMargin: 4
                            glyph: Readout.brightnessIcon
                            tint: Theme.accBacklight
                            value: Readout.brightness
                            panel: cards.levels
                            onScrolled: steps => Sys.stepBacklight(steps)
                        }
                    }

                    // on the laptop only a muted microphone stays in sight, as an icon
                    Item {
                        implicitWidth: audio.hovered || !root.compact && Readout.source !== null ? mic.implicitWidth + 4 : Readout.source !== null && Readout.micOff ? 44 : 0
                        implicitHeight: 30

                        Behavior on implicitWidth {
                            NumberAnimation { duration: Theme.animDrawer; easing.type: Easing.OutCubic }
                        }

                        Level {
                            id: mic

                            readonly property bool holdsCard: true

                            width: Math.max(0, parent.width - 4)
                            clip: true
                            glyph: Readout.micIcon
                            tint: Theme.accMic
                            value: Readout.micVolume
                            muted: Readout.micOff
                            word: Readout.source ? "Mute" : "none"
                            panel: cards.levels
                            onClicked: Readout.micClicked()
                        }
                    }

                    Level {
                        readonly property bool holdsCard: true

                        track: true
                        glyph: Readout.volumeIcon
                        tint: Theme.accVolume
                        value: Readout.volume
                        muted: Readout.muted
                        panel: cards.levels
                        onClicked: button => Readout.volumeClicked(button)
                        onScrolled: steps => Readout.volumeScrolled(steps)
                    }
                }
            }

            Well {
                IconTile {
                    glyph: Sys.idleInhibited ? "󰅶" : "󰾪"
                    on: Sys.idleInhibited
                    tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                    onClicked: Sys.idleInhibited = !Sys.idleInhibited
                }

                RowLayout {
                    visible: Readout.trayItems.length > 0
                    spacing: 0

                    HoverHandler {
                        id: trayHover
                    }

                    IconTile {
                        Layout.leftMargin: 4
                        visible: tray.folds
                        side: 26
                        glyph: tray.open ? "󰅂" : "󰅁"
                    }

                    Drawer {
                        id: tray

                        // more would leave no room for the open audio drawer
                        readonly property bool folds: root.compact || Readout.trayItems.length > 8
                        // many icons move closer together
                        readonly property real side: Math.max(25, Math.min(34, (plate.width / 2 - 470) / Readout.trayItems.length))

                        open: !folds || trayHover.hovered || root.menuHolder !== null

                        Repeater {
                            model: ScriptModel {
                                values: Readout.trayItems
                            }

                            delegate: TrayIcon {
                                id: icon

                                implicitHeight: 30
                                padLeft: (tray.side - iconSize) / 2
                                padRight: padLeft
                                iconSize: 23
                                colorful: true
                                roomyMenu: true
                                onMenuOpenChanged: {
                                    if (menuOpen) root.menuHolder = this;
                                    else if (root.menuHolder === this) root.menuHolder = null;
                                }
                                data: Rectangle {
                                    z: -1
                                    anchors.fill: parent
                                    visible: icon.menuOpen || icon.hovered
                                    radius: 9
                                    color: Qt.alpha(Theme.fg, 0.18)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Cards {
        id: cards

        host: root.host.card
        look: ({ card: Base16.base00, radius: 12, soft: Theme.light ? Base16.subtext1 : Base16.subtext0, weight: Font.ExtraLight })
    }
}
