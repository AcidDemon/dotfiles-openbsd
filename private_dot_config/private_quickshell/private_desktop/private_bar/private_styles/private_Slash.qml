import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../charts"

// Islands: one solid plate per group, cut on the lean at both ends, with plain wallpaper between them. The cuts are the
// only big slants; inside a plate the items part by space, and a level is a small stroke that fills from its foot.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property bool flush: true
    readonly property real cardRadius: 3
    // the corners a `/` plate cuts off
    readonly property real cardCut: 14
    readonly property var cardCuts: [true, false, true, false]
    readonly property real cardGap: 10
    readonly property color cardColor: Qt.alpha(Base16.base01, 0.97)
    readonly property Region mask: Region {
        width: root.width
        height: root.band * root.k
    }
    // the plates are close to opaque
    readonly property Region blurRegion: null

    // the laptop has the same pieces, a little smaller
    readonly property real k: compact ? 0.9 : 1
    // how far a stroke leans right for every pixel of its height
    readonly property real lean: 0.42
    readonly property real band: 52
    readonly property real plateY: 6
    readonly property real plate: 40
    readonly property real edge: compact ? 10 : 16
    // between the items of a plate, on top of their own padding
    readonly property real gap: compact ? 8 : 12
    // between two plates, room for the echo strokes of both
    readonly property real strait: compact ? 18 : 36
    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property var note: Readout.note

    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Theme.light ? Base16.subtext1 : Base16.subtext0
    readonly property color dim: Theme.fgDim
    readonly property color accent: Theme.accClock
    // what a level is not filled with
    readonly property color track: Qt.alpha(dim, Theme.light ? 0.35 : 0.42)
    // the ends of a plate other than the time's
    readonly property color line: Theme.light ? Qt.alpha(dim, 0.75) : Qt.alpha(soft, 0.6)
    readonly property color plateTop: Theme.light ? Qt.alpha(Base16.base00, 0.97) : Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(Base16.base03, 0.8)), 0.97)
    readonly property color plateFoot: Theme.light ? Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(Base16.base02, 0.5)), 0.97) : Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(Theme.crust, 0.6)), 0.97)
    // an outline of its own colour, as on Orrery's plates
    readonly property color rim: Qt.alpha(Theme.light ? Base16.overlay0 : Base16.base04, 0.9)
    readonly property color gleam: Theme.light ? Qt.alpha("#ffffff", 0.9) : Qt.alpha(Theme.fg, 0.16)
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.55) : Theme.crust
    // the plate's foot, a shade darker than its face
    readonly property color sill: Theme.light ? Qt.alpha(Base16.base03, 0.45) : Qt.alpha(Theme.crust, 0.75)

    // a parallelogram as wide as the item, leaning `/`
    component Para: Shape {
        id: para

        property color color: root.soft
        readonly property real run: height * root.lean

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: para.color

            PathSvg {
                path: `M0 ${para.height} L${para.run} 0 H${para.width} L${para.width - para.run} ${para.height} Z`
            }
        }
    }

    // a stroke of `thick` pixels across
    component Stroke: Para {
        property real thick: 1.5

        width: thick + height * root.lean
    }

    // a group's plate: solid, lit along its top, shaded below, its ends cut on the lean
    component Isle: Item {
        id: isle

        default property alias content: isleRow.data
        // the ends in the accent instead of grey
        property bool lit: false
        readonly property color ends: lit ? root.accent : root.line
        readonly property real run: height * root.lean
        // clear of the end stroke at the top of the cut
        readonly property real inset: run + 5 + (root.compact ? 4 : 16)
        readonly property string outline: `M.5 ${height - .5} L${run + .5} .5 L${width - .5} .5 L${width - run - .5} ${height - .5} Z`

        y: root.plateY
        implicitWidth: isleRow.width + 2 * inset
        implicitHeight: root.plate

        // the shadow follows the cut ends; it has to fade out inside the 66 px window
        Shape {
            y: 4
            width: isle.width
            height: isle.height
            preferredRendererType: Shape.CurveRenderer
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: 16
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: root.shade

                PathSvg {
                    path: isle.outline
                }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.rim
                strokeWidth: 1.5
                fillGradient: LinearGradient {
                    y2: isle.height
                    GradientStop { position: 0; color: root.plateTop }
                    GradientStop { position: 1; color: root.plateFoot }
                }

                PathSvg {
                    path: isle.outline
                }
            }

            ShapePath {
                strokeColor: root.gleam
                strokeWidth: 1
                fillColor: "transparent"

                PathSvg {
                    path: `M${isle.run + 3} 1.5 H${isle.width - 3}`
                }
            }

            ShapePath {
                strokeColor: root.sill
                strokeWidth: 2
                fillColor: "transparent"

                PathSvg {
                    path: `M3 ${isle.height - 2} H${isle.width - isle.run - 3}`
                }
            }
        }

        Stroke {
            height: isle.height
            thick: 5
            color: isle.ends
        }

        Stroke {
            x: isle.width - width
            height: isle.height
            thick: 5
            color: isle.ends
        }

        Stroke {
            x: 6 * root.lean - 9
            y: 6
            height: isle.height - 12
            thick: 2
            color: isle.ends
        }

        Stroke {
            x: isle.width - isle.run + 6 * root.lean + 7
            y: 6
            height: isle.height - 12
            thick: 2
            color: isle.ends
        }

        // in the middle when the plate is given more width than it needs
        Row {
            id: isleRow

            x: (isle.width - width) / 2
            height: isle.height
            spacing: root.gap
        }
    }

    // a level: a small stroke that fills from its foot, well under the height of a plate's cut
    component Level: Item {
        id: level

        property real value: 0
        property color tint: root.accent
        readonly property real part: Math.max(0, Math.min(1, value / 100))

        implicitWidth: 3 + 20 * root.lean
        implicitHeight: 20

        Stroke {
            height: 20
            thick: 3
            color: root.track
        }

        Stroke {
            y: 20 - height
            height: 20 * level.part
            thick: 3
            color: level.tint

            Behavior on height {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }
        }
    }

    // what the laptop folds away, opening to the left
    component Fold: Item {
        id: fold

        default property alias content: foldRow.data
        property bool open: true
        // open without the pointer
        property bool rests: open
        // the gap to what follows it in a row without spacing
        property real tail: root.gap
        // how much wider than at rest the pointer holds it
        readonly property real lent: visible ? width - (rests ? foldRow.width + tail : 0) : 0

        clip: true
        implicitWidth: open ? foldRow.width + tail : 0
        implicitHeight: root.plate
        visible: foldRow.width > 0

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animDrawer; easing.type: Easing.OutCubic }
        }

        Row {
            id: foldRow

            anchors.right: parent.right
            anchors.rightMargin: fold.tail
            spacing: root.gap
            opacity: fold.open ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.animDrawer }
            }
        }
    }

    component Type: Text {
        color: root.strong
        font.family: "Archivo"
        font.pixelSize: 20
        font.weight: 560
        font.features: ({ tnum: 1 })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Sym: Glyph {
        size: 22
        renderType: Text.QtRendering
        horizontalAlignment: Text.AlignHCenter
    }

    // a cell underlined at the foot of its plate while the pointer is on it
    component Slot: Cell {
        id: slot

        property bool lit: hovered
        // where the underline starts
        property real lineFrom: 0

        implicitHeight: root.plate
        padLeft: 5
        padRight: 5
        spacing: 8
        hoverable: false
        data: Para {
            x: slot.lineFrom
            y: root.plate - 7
            height: 2.5
            width: slot.lit ? slot.width - slot.lineFrom : 0
            opacity: slot.lit ? 1 : 0
            color: root.accent

            Behavior on width {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }
        }
    }

    component Key: Slot {
        id: key

        property string glyph: ""
        property color ink: root.soft
        property bool on: false

        padLeft: 4
        padRight: 4

        Sym {
            text: key.glyph
            color: key.on || key.lit ? root.accent : key.ink
        }
    }

    // `icon / 58 %`: the stroke between them is the level
    component Meter: Slot {
        id: meter

        property string glyph: ""
        property color tint: Theme.fg
        property real value: 0
        property string unit: "%"
        property string word: ""
        // the icon alone, as for a wired network
        property bool plain: false
        // the icon and the level
        property bool bare: false
        property bool warning: false
        property bool alarm: false
        readonly property bool holdsCard: true
        readonly property color ink: alarm ? Theme.stCritical : warning ? Theme.stWarning : tint

        Sym {
            text: meter.glyph
            color: meter.ink
            pulsing: meter.alarm
        }

        Level {
            visible: !meter.plain && meter.word === ""
            value: meter.value
            tint: meter.ink
        }

        // wide enough for two digits, so a changing load doesn't push its neighbours around
        Row {
            visible: !meter.plain && !meter.bare && meter.word === ""
            Layout.minimumWidth: meter.unit === "%" ? 42 : 32
            spacing: 2

            Type {
                id: digits

                text: Math.round(meter.value)
                color: meter.alarm ? Theme.stCritical : root.strong
            }

            Type {
                anchors.baseline: digits.baseline
                text: meter.unit
                color: root.soft
                font.pixelSize: meter.unit === "%" ? 16 : 20
                font.weight: 450
            }
        }

        Type {
            visible: meter.word !== "" && !meter.plain
            text: meter.word
            color: root.soft
            font.weight: 450
        }
    }

    component Space: Slot {
        id: space

        required property var modelData
        // an unseen copy that only measures, so it takes its new width at once
        property bool measuring: false
        readonly property bool active: modelData.active
        readonly property bool urgent: modelData.urgent && !active
        readonly property bool empty: !active && !urgent && Niri.isEmpty(root.host.screen?.name, modelData.name)
        readonly property string number: Spaces.number(modelData)
        readonly property bool named: modelData.name !== number && modelData.name !== ""

        padLeft: root.compact ? 6 : 10
        padRight: root.compact ? 6 : 10
        spacing: root.compact ? 7 : 10
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)

        Behavior on implicitWidth {
            enabled: !space.measuring

            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Sym {
            text: Spaces.icon(space.modelData)
            color: space.urgent ? Theme.stCritical : space.active ? Theme.accWorkspace : space.empty ? root.dim : Theme.fg
            pulsing: space.urgent
        }

        Type {
            Layout.maximumWidth: 160
            visible: !space.named || space.active || !root.compact
            text: space.named ? space.modelData.name : space.number
            color: space.active ? root.strong : space.empty ? root.dim : root.soft
            font.weight: space.active ? 680 : 480
        }
    }

    Item {
        id: stage

        readonly property real mid: width / 2
        // the air the music always leaves before the readouts on the left
        readonly property real air: root.compact ? 24 : 120
        // the music and the workspaces mirror each other around the time, as wide as the wider needs and both sides allow
        // what the pointer unfolds on the right goes over the plate, so the flanks don't jump under it
        readonly property real leftRoom: now.x - root.strait - air - leftSide.x - leftSide.width
        readonly property real rightRoom: rightSide.x + micFold.lent + lightFold.lent + trayFold.lent - root.strait - now.x - now.width - root.strait
        readonly property real flank: Math.min(media.visible ? leftRoom : Infinity, rightRoom, Math.max(media.visible ? media.need : 0, spacesIsle.need))

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        Row {
            id: leftSide

            x: root.edge
            spacing: root.strait

            Isle {
                Key {
                    glyph: "󰐥"
                    ink: Theme.accPower
                    onClicked: Power.open = !Power.open
                }
            }

            Isle {
                Meter {
                    glyph: "󰻠"
                    tint: Theme.accCpu
                    value: Sys.cpu
                    panel: cards.cpu
                }

                Meter {
                    glyph: "󰍛"
                    tint: Theme.accMemory
                    value: Sys.mem.pct
                    panel: cards.ram
                }

                Meter {
                    visible: Sys.temp !== null
                    glyph: alarm ? "󰀦" : warning ? "󰸁" : "󰔏"
                    tint: Theme.accTemp
                    value: Sys.temp?.value ?? 0
                    unit: "°"
                    warning: Sys.temp?.cls === "warning"
                    alarm: Sys.temp?.cls === "critical"
                    panel: cards.temp
                }
            }
        }

        // the time stands in the middle of the screen, between two accent cuts
        Isle {
            id: now

            x: stage.mid - width / 2
            lit: true

            ClockCell {
                id: time

                implicitHeight: root.plate
                padLeft: 4
                padRight: 4
                spacing: 14

                Type {
                    text: Qt.formatTime(time.date, "HH:mm")
                    color: time.hovered ? root.accent : root.strong
                    font.pixelSize: 30
                    font.weight: 380
                    font.variableAxes: ({ wdth: 125 })
                }

                Type {
                    text: root.locale.toString(time.date, "ddd").replace(".", "")
                    color: root.soft
                    font.weight: 480
                }

                Type {
                    Layout.leftMargin: -6
                    text: root.locale.toString(time.date, "d. MMM").replace(/\.$/, "")
                    font.weight: 540
                }
            }

            Slot {
                id: bell

                padRight: 10
                tip: Readout.bellTip
                onClicked: button => Readout.bellClicked(button)

                Sym {
                    text: Notifs.dnd ? "󰂛" : Notifs.count > 0 ? "󰂚" : "󰂜"
                    color: Notifs.dnd || Notifs.panelOpen ? root.accent : Notifs.count > 0 ? Theme.accWindow : root.soft
                }

                Type {
                    visible: Notifs.count > 0
                    text: Notifs.count
                }
            }
        }

        Isle {
            id: media

            readonly property real around: 2 * inset + (keys.visible ? keys.width + root.gap : 0) + 22 + track.spacing + track.padLeft + track.padRight
            readonly property real need: around + Math.min(root.compact ? 420 : 900, artist.implicitWidth + 14 + song.implicitWidth)
            readonly property real titleRoom: stage.flank - around

            x: now.x - root.strait - width
            width: stage.flank
            visible: root.player !== null || root.note !== null

            Slot {
                id: track

                readonly property bool holdsCard: root.note === null
                // seconds, read while it plays: players announce jumps but not the passing of time
                property real position: 0
                readonly property real length: root.player?.lengthSupported ? root.player.length : 0

                spacing: 12
                panel: root.note || !root.player ? null : cards.media
                onClicked: {
                    if (root.note) Notifs.panelOpen = true;
                    else root.player.togglePlaying();
                }
                onScrolled: steps => {
                    if (!root.note) Readout.trackScrolled(steps);
                }

                Timer {
                    interval: 1000
                    repeat: true
                    triggeredOnStart: true
                    running: root.player !== null && root.note === null
                    onTriggered: track.position = root.player?.position ?? 0
                }

                Sym {
                    text: root.note ? "󰂞" : Readout.playerIcon
                    color: root.note ? root.accent : Theme.accMedia
                }

                // the artist light, the title strong with where the song is under it
                Item {
                    visible: media.titleRoom > 60
                    implicitWidth: Math.min(media.titleRoom, song.x + song.implicitWidth)
                    implicitHeight: 30

                    Type {
                        id: artist

                        readonly property string who: root.note ? root.note.appName : root.player?.trackArtist ?? ""

                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -1
                        width: visible ? implicitWidth + 14 : 0
                        visible: who !== "" && implicitWidth + 14 + song.implicitWidth <= media.titleRoom
                        text: who.replace(/\s+/g, " ")
                        color: root.soft
                        font.weight: 420
                    }

                    Marquee {
                        id: song

                        x: artist.width
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -1
                        width: Math.min(implicitWidth, parent.width - x)
                        text: root.note ? root.note.summary : Readout.title
                        color: root.strong
                        family: "Archivo"
                        pixelSize: 20
                        weight: 620
                        renderType: Text.QtRendering
                        fade: true
                        fadeOut: true
                        rolling: Readout.playing || root.note !== null
                    }

                    // where the song is, a hairline along the title's foot
                    Rectangle {
                        visible: root.note === null && track.length > 0
                        x: song.x
                        y: 27
                        width: song.width
                        height: 2
                        color: root.track

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, track.position / Math.max(1, track.length)))
                            height: parent.height
                            color: Theme.accMedia
                        }
                    }
                }
            }

            Row {
                id: keys

                visible: root.note === null && root.player !== null

                // the laptop skips by scrolling over the title, or in the card
                Key {
                    visible: !root.compact
                    glyph: "󰒮"
                    ink: Theme.accMedia
                    onClicked: root.player.previous()
                }

                Key {
                    glyph: Readout.playing ? "󰏤" : "󰐊"
                    ink: Theme.accMedia
                    on: Readout.playing
                    onClicked: root.player.togglePlaying()
                }

                Key {
                    visible: !root.compact
                    glyph: "󰒭"
                    ink: Theme.accMedia
                    onClicked: root.player.next()
                }
            }
        }

        Isle {
            id: spacesIsle

            readonly property real need: 2 * inset + spaces.full

            x: now.x + now.width + root.strait
            width: stage.flank

            Item {
                id: spaces

                readonly property var all: Spaces.of(root.host.screen)
                // the workspaces nearest the active one, as many as fit
                readonly property real room: stage.flank - 2 * spacesIsle.inset
                readonly property real full: {
                    let sum = 0;
                    for (let i = 0; i < measureRepeater.count; i++)
                        sum += measureRepeater.itemAt(i)?.implicitWidth ?? 0;
                    return sum;
                }
                readonly property var shown: {
                    // by workspace, not by index: the copies may not have caught up with a change of `all` yet
                    const copies = [];
                    for (let i = 0; i < measureRepeater.count; i++)
                        copies.push(measureRepeater.itemAt(i));
                    const widths = all.map(s => copies.find(c => c?.modelData === s)?.implicitWidth ?? 0);
                    let from = Math.max(0, all.findIndex(s => s.active));
                    let to = from + 1;
                    let used = widths[from] ?? 0;
                    for (let grew = true; grew;) {
                        grew = false;
                        if (to < all.length && used + widths[to] <= spaces.room) {
                            used += widths[to++];
                            grew = true;
                        }
                        if (from > 0 && used + widths[from - 1] <= spaces.room) {
                            used += widths[--from];
                            grew = true;
                        }
                    }
                    return all.slice(from, to);
                }
                readonly property Item current: {
                    const i = shown.findIndex(s => s.active);
                    return i < 0 || spaceRepeater.count <= i ? null : spaceRepeater.itemAt(i);
                }

                implicitWidth: spaceRow.width
                implicitHeight: root.plate

                // every workspace, unseen, to measure them by
                Row {
                    opacity: 0
                    enabled: false

                    Repeater {
                        id: measureRepeater

                        model: ScriptModel {
                            values: spaces.all
                        }

                        delegate: Space {
                            measuring: true
                        }
                    }
                }

                Row {
                    id: spaceRow

                    Repeater {
                        id: spaceRepeater

                        model: ScriptModel {
                            values: spaces.shown
                        }

                        delegate: Space {}
                    }
                }

                // a bar under the active workspace that glides to the next; a stroke there would read as a third
                // slash beside the time's cut and its echo
                Para {
                    visible: spaces.current !== null
                    x: spaces.current ? spaces.current.x + spaces.current.padLeft : 0
                    y: root.plate - 7.5
                    width: spaces.current ? spaces.current.width - spaces.current.padLeft - spaces.current.padRight : 0
                    height: 3.5
                    color: root.accent

                    Behavior on x {
                        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic }
                    }

                    Behavior on width {
                        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic }
                    }
                }
            }
        }

        Row {
            id: rightSide

            x: stage.width - root.edge - width
            spacing: root.strait

            Isle {
                Meter {
                    glyph: Readout.netIcon
                    tint: Sys.netDevice ? Theme.accWifi : root.soft
                    value: Sys.wifi ? Sys.wifiStrength : 0
                    // the laptop reads the strength off the icon
                    bare: root.compact
                    plain: Sys.netDevice !== null && !Sys.wifi
                    word: Sys.netDevice ? "" : "offline"
                    panel: cards.net
                }

                Slot {
                    id: vpn

                    readonly property bool holdsCard: true
                    readonly property bool down: Readout.vpnKind === "down"

                    panel: cards.vpn

                    Sym {
                        text: vpn.down ? "󰦞" : "󰖂"
                        color: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : root.dim
                    }

                    // the laptop leaves the tunnel's name to the card, for the music's title
                    Type {
                        Layout.maximumWidth: 220
                        visible: text !== "" && !root.compact
                        text: vpn.down ? "off" : Vpn.label
                        color: vpn.down ? root.soft : root.strong
                        font.weight: 500
                    }
                }
            }

            // the levels and the battery; on the laptop the microphone and the brightness wait behind the volume until the pointer comes
            Isle {
                id: audio

                // also while the levels card is up, or the fold would close under it
                readonly property bool hovered: audioHover.hovered || root.host.card.wanted && root.host.card.panel === cards.levels

                HoverHandler {
                    id: audioHover
                }

                Row {
                    Fold {
                        id: micFold

                        // a muted microphone stays in sight
                        rests: !root.compact || Readout.source !== null && Readout.micOff
                        open: rests || audio.hovered

                        Meter {
                            glyph: Readout.micIcon
                            tint: Readout.micOff ? Theme.matchOnDark : Theme.accMic
                            value: Readout.micOff ? 0 : Readout.micVolume
                            word: Readout.micOff ? "off" : ""
                            panel: cards.levels
                            onClicked: Readout.micClicked()
                        }
                    }

                    Fold {
                        id: lightFold

                        rests: !root.compact
                        open: rests || audio.hovered

                        Meter {
                            visible: Sys.backlight !== null
                            glyph: Readout.brightnessIcon
                            tint: Theme.accBacklight
                            value: Readout.brightness
                            panel: cards.levels
                            onScrolled: steps => Sys.stepBacklight(steps)
                        }
                    }

                    Meter {
                        glyph: Readout.volumeIcon
                        tint: Readout.muted ? Theme.matchOnDark : Theme.accVolume
                        value: Readout.muted ? 0 : Readout.volume
                        word: Readout.muted ? "muted" : ""
                        panel: cards.levels
                        onClicked: button => Readout.volumeClicked(button)
                        onScrolled: steps => Readout.volumeScrolled(steps)
                    }
                }

                Meter {
                    visible: Sys.battery !== null
                    glyph: Readout.charging ? "󰂄" : Readout.batteryLow ? "󰂃" : Readout.batteryIcon
                    tint: Readout.charging ? Theme.stCharging : Theme.accBattery
                    value: Readout.charge
                    warning: Readout.batteryLow && !alarm
                    alarm: Readout.batteryCritical
                    panel: cards.battery
                }
            }

            // what sits in the tray and the idle switch
            Isle {
                // more than three fold away on the laptop, behind a chevron
                Row {
                    id: tray

                    readonly property bool folds: root.compact && Readout.trayItems.length > 3
                    // a tray icon with its menu open keeps the tray from folding under it
                    property Item menuHolder: null

                    HoverHandler {
                        id: trayHover
                    }

                    Fold {
                        id: trayFold

                        tail: tray.folds ? root.gap : 0
                        rests: !tray.folds
                        open: rests || trayHover.hovered || tray.menuHolder !== null

                        Repeater {
                            model: ScriptModel {
                                values: Readout.trayItems
                            }

                            delegate: TrayIcon {
                                implicitHeight: root.plate
                                padLeft: 5
                                padRight: 5
                                iconSize: 22
                                colorful: true
                                roomyMenu: true
                                onMenuOpenChanged: {
                                    if (menuOpen) tray.menuHolder = this;
                                    else if (tray.menuHolder === this) tray.menuHolder = null;
                                }
                            }
                        }
                    }

                    Sym {
                        height: root.plate
                        visible: tray.folds
                        text: "󰅁"
                        rotation: trayHover.hovered ? 180 : 0
                        color: root.soft
                    }
                }

                Key {
                    glyph: Sys.idleInhibited ? "󰅶" : "󰾪"
                    ink: Theme.accIdle
                    on: Sys.idleInhibited
                    tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                    onClicked: Sys.idleInhibited = !Sys.idleInhibited
                }
            }
        }
    }

    Cards {
        id: cards

        host: root.host.card
        look: ({ accent: root.accent, card: root.cardColor, display: "Archivo", dim: root.dim, line: Qt.alpha(root.dim, 0.75), radius: 3, soft: root.soft, strong: root.strong })
    }
}
