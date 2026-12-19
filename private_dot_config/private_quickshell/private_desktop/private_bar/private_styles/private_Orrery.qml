import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../../notifications/styles/orrery"
import "../charts"

// The Orrery launcher's dial, hung from the screen's edge on its centre line: bell and idle toggle are segments
// of its ring, music rests on its left rim, and its arm reaches to the active workspace on the right.
// A horizon line threads the plates.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property bool flush: true
    readonly property real cardRadius: 26
    readonly property real cardGap: compact ? 12 : 18
    readonly property color cardColor: Base16.base01
    readonly property bool cardStem: true
    // nothing here is transparent enough to need it
    readonly property Region blurRegion: null
    readonly property Region mask: Region {
        Disk {
            r: dial.rim
        }
        // what lies between the ring and the hub is not part of the dial
        Disk {
            intersection: Intersection.Subtract
            cy: dial.notchY
            r: dial.notchR
        }
        Disk {
            r: dial.hub + dial.edge
        }
        Part { piece: media }
        Part { piece: spaces }
        Part { group: leftGroup; piece: power }
        Part { group: leftGroup; piece: charge }
        Part { group: leftGroup; piece: machine }
        Part { group: rightGroup; piece: network }
        Part { group: rightGroup; piece: sound }
        Part { group: rightGroup; piece: wideCharge }
        Part { group: rightGroup; piece: tray; shift: traySlot.x }
    }

    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property var note: Readout.note
    // the laptop has the same pieces, a little smaller
    readonly property real k: compact ? 0.9 : 1
    readonly property real gap: 14
    // between the gauges of a plate
    readonly property real seam: compact ? 12 : 16
    readonly property color hot: Qt.tint(Base16.base02, Qt.alpha(Look.accent, 0.28))
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.3) : Qt.alpha(Theme.crust, 0.6)

    // what the parts of a row take with everything shown, or with only their icons
    function widthOf(row, slim) {
        let sum = 0;
        for (const item of row.children) if (item.visible && item.full) sum += row.spacing + (slim ? item.slim : item.full);
        return sum - row.spacing;
    }

    component Disk: Region {
        property real r: 0
        property real cy: -dial.depth

        shape: RegionShape.Ellipse
        x: (stage.mid - r) * root.k
        y: (cy - r) * root.k
        width: 2 * r * root.k
        height: 2 * r * root.k
    }

    // by numbers, as a region does not notice when the row around its item moves
    component Part: Region {
        property Item piece
        property Item group: null
        property real shift: 0

        x: ((group?.x ?? 0) + shift + piece.x) * root.k
        y: 8 * root.k
        width: piece.visible ? piece.width * root.k : 0
        height: piece.visible ? 40 * root.k : 0
        radius: 20 * root.k
    }

    component Sym: Glyph {
        size: 17
        renderType: Text.QtRendering
        horizontalAlignment: Text.AlignHCenter
    }

    component Num: Name {
        font.pixelSize: 19
        font.weight: 620
        font.features: ({ tnum: 1 })
    }

    component Shade: RectangularShadow {
        z: -1
        radius: 20
        blur: 10
        spread: -3
        offset.y: 5
        color: root.shade
    }

    component Back: Rectangle {
        radius: 20
        color: Qt.alpha(Base16.base01, 0.96)
        border.color: Look.hairline

        Shade {
            anchors.fill: parent
        }
    }

    component Pod: Back {
        default property alias content: row.data
        property bool bare: false
        property real tail: bare ? 2 : 18
        property real full: root.widthOf(row, false) + 20
        property real slim: root.widthOf(row, true) + 4

        implicitWidth: row.implicitWidth + 2 + tail
        implicitHeight: 40

        RowLayout {
            id: row

            x: 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.seam
        }
    }

    // the round place an icon sits in, only dashed for what is not there
    component Seat: Rectangle {
        id: seat

        property bool lit: false
        property bool dashed: false

        implicitWidth: 36
        implicitHeight: 36
        radius: width / 2
        color: lit ? root.hot : dashed ? Base16.base01 : Base16.base02
        border.width: dashed ? 0 : 1
        border.color: lit ? Look.accent : Look.line

        Shape {
            visible: seat.dashed
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: Look.dim
                strokeWidth: 1.2
                strokeStyle: ShapePath.DashLine
                capStyle: ShapePath.FlatCap
                dashPattern: [3, 2.4]

                PathAngleArc {
                    centerX: seat.width / 2
                    centerY: centerX
                    radiusX: centerX - 0.6
                    radiusY: radiusX
                    sweepAngle: 360
                }
            }
        }
    }

    component Socket: Cell {
        id: socket

        property string glyph: ""
        property real size: 36
        property color ink: Theme.fg
        property bool on: false
        property bool dashed: false
        readonly property real hang: size / 2
        readonly property real full: size
        readonly property real slim: size

        implicitHeight: 40
        padLeft: 0
        padRight: 0
        hoverable: false

        Seat {
            implicitWidth: socket.size
            implicitHeight: socket.size
            lit: socket.hovered
            dashed: socket.dashed

            Binding on color {
                when: socket.on
                value: Look.accent
            }

            Sym {
                anchors.centerIn: parent
                text: socket.glyph
                size: socket.size / 2
                color: socket.on ? Theme.onAccent : socket.ink
            }
        }
    }

    component Arc: ShapePath {
        property real part: 1

        strokeWidth: 3.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: 18
            centerY: 18
            radiusX: 15.75
            radiusY: 15.75
            startAngle: 135
            sweepAngle: 270 * part
        }
    }

    // a scale around an icon, then the number or a word
    component Gauge: Cell {
        id: gauge

        property string glyph: ""
        property color tint: Theme.fg
        property real value: 0
        property string unit: "%"
        // instead of the number
        property string word: ""
        property bool plain: false
        property bool bare: false
        property bool warning: false
        property bool alarm: false
        property bool lit: hovered
        property bool holdsCard: false
        readonly property real hang: 18
        readonly property real leastWidth: unit === "%" ? 39 : 0
        readonly property real full: 36 + (plain ? 0 : spacing + (word !== "" ? label.implicitWidth : Math.max(leastWidth, number.implicitWidth)))
        readonly property real slim: 36

        implicitHeight: 40
        padLeft: 0
        padRight: 0
        spacing: 8
        hoverable: false

        Item {
            implicitWidth: 36
            implicitHeight: 36

            Rectangle {
                anchors.fill: parent
                anchors.margins: 0.5
                radius: width / 2
                color: gauge.lit ? root.hot : Base16.base00
            }

            Rectangle {
                anchors.centerIn: parent
                visible: gauge.warning || gauge.alarm
                width: 25
                height: 25
                radius: 12.5
                color: gauge.alarm ? Theme.stCritical : Theme.stWarning
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                Arc {
                    strokeColor: Qt.alpha(Look.line, 0.75)
                }

                // nothing at all at 0, not even the round cap
                Arc {
                    part: Math.max(0, Math.min(1, gauge.value / 100))
                    strokeColor: part > 0 ? Look.accent : "transparent"
                }
            }

            Sym {
                anchors.centerIn: parent
                text: gauge.glyph
                color: gauge.warning || gauge.alarm ? Theme.onAccent : gauge.tint
                pulsing: gauge.alarm
            }
        }

        // wide enough for two digits, so a changing load doesn't push its neighbours around
        Row {
            id: number

            visible: !gauge.plain && !gauge.bare && gauge.word === ""
            Layout.minimumWidth: gauge.leastWidth
            spacing: gauge.unit === "%" ? 3 : 0

            Num {
                id: digits

                text: Math.round(gauge.value)
                color: gauge.alarm ? Look.strong : Theme.fg
                font.weight: gauge.alarm ? 760 : 620
            }

            Num {
                anchors.baseline: digits.baseline
                text: gauge.unit
                color: gauge.unit === "%" ? Look.soft : digits.color
                font.pixelSize: gauge.unit === "%" ? 16 : 19
                font.weight: gauge.unit === "%" ? 500 : digits.font.weight
            }
        }

        Num {
            id: label

            visible: gauge.word !== "" && !gauge.plain && !gauge.bare
            text: gauge.word
            color: Look.soft
            font.weight: 520
        }
    }

    component Charge: Pod {
        id: chargePod

        Gauge {
            glyph: Readout.charging ? "󰂄" : Readout.batteryLow ? "󰂃" : Readout.batteryIcon
            tint: Readout.charging ? Theme.stCharging : Theme.accBattery
            value: Readout.charge
            warning: Readout.batteryLow && !alarm
            alarm: Readout.batteryCritical
            bare: chargePod.bare
            panel: cards.battery
            holdsCard: true
        }
    }

    // a plate whose end follows the dial's rim
    component RimPlate: Item {
        id: rimPlate

        // light that falls from the dial up to here
        property real glow: 0
        property bool mirrored: false
        readonly property real slope: dial.reach(dial.cave, 8) - dial.foot
        readonly property string outline: `M${slope + 3} .5 A${dial.cave} ${dial.cave} 0 0 1 2 37.5 Q.5 39.5 4 39.5 H${width - 20} A19.5 19.5 0 0 0 ${width - 20} .5 Z`

        height: 40

        Shade {
            anchors {
                fill: parent
                leftMargin: rimPlate.mirrored ? 0 : rimPlate.slope
                rightMargin: rimPlate.mirrored ? rimPlate.slope : 0
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            transform: Scale {
                origin.x: rimPlate.width / 2
                xScale: rimPlate.mirrored ? -1 : 1
            }

            ShapePath {
                fillColor: Qt.alpha(Base16.base01, 0.96)
                strokeColor: Look.hairline
                strokeWidth: 1

                PathSvg { path: rimPlate.outline }
            }

            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x2: Math.max(1, rimPlate.glow)
                    GradientStop { position: 0; color: Qt.alpha(Look.accent, rimPlate.glow > 0 ? 0.1 : 0) }
                    GradientStop { position: 0.55; color: Qt.alpha(Look.accent, rimPlate.glow > 0 ? 0.2 : 0) }
                    GradientStop { position: 1; color: Qt.alpha(Look.accent, 0) }
                }

                PathSvg { path: rimPlate.outline }
            }
        }
    }

    component Reticle: Rectangle {
        width: 44
        height: 44
        radius: 22
        color: Base16.base00
        border.width: 2.5
        border.color: Look.accent

        Rectangle {
            z: -1
            anchors.centerIn: parent
            width: 52
            height: 52
            radius: 26
            color: Qt.alpha(Look.accent, 0.22)
        }
    }

    component Arm: Rectangle {
        y: 18.75
        height: 2.5
        color: Look.accent
    }

    component Space: Cell {
        id: space

        required property var modelData
        required property int index
        readonly property bool active: modelData.active
        readonly property bool urgent: modelData.urgent && !active
        readonly property bool empty: !active && !urgent && Niri.isEmpty(root.host.screen?.name, modelData.name)
        readonly property string number: Spaces.number(modelData)
        readonly property bool named: active && modelData.name !== number && modelData.name !== ""
        readonly property real full: 36 + spacing + digits.implicitWidth + (active ? 12 : 8) + (named ? Math.min(160, title.implicitWidth) + 8 : 0)
        readonly property real slim: active ? full : 36

        implicitHeight: 40
        padLeft: 0
        padRight: active ? 12 : digits.visible ? 8 : 0
        spacing: active ? 14 : 8
        hoverable: false
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Item {
            implicitWidth: 36
            implicitHeight: 36

            // the arm reaches here from the one before
            Arm {
                visible: space.index > 0 && space.index <= spaces.activeIndex
                x: 2 - width - (space.active ? 4 : 0)
                y: 16.75
                width: spaceRow.spacing + (spaces.tight ? 0 : 5) + 2 - (space.active ? 4 : 0)
            }

            Rectangle {
                anchors.centerIn: parent
                visible: space.urgent
                width: 44
                height: 44
                radius: 22
                color: Qt.alpha(Theme.stCritical, 0.35)

                SequentialAnimation on scale {
                    running: space.urgent
                    loops: Animation.Infinite

                    NumberAnimation { to: 0.8; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: space.urgent
                radius: 18
                color: Theme.stCritical
            }

            Seat {
                visible: !space.active && !space.urgent
                lit: space.hovered
                dashed: space.empty
            }

            Reticle {
                anchors.centerIn: parent
                opacity: space.active ? 1 : 0
                scale: space.active ? 1 : 0.8

                Repeater {
                    model: [-6, 43]

                    delegate: Rectangle {
                        required property int modelData

                        x: 21
                        y: modelData
                        width: 2
                        height: 7
                        color: Look.accent
                    }
                }

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                Behavior on scale {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }
            }

            Sym {
                anchors.centerIn: parent
                text: Spaces.icon(space.modelData)
                size: space.active ? 20 : 18
                color: space.urgent ? Theme.onAccent : space.empty ? Look.dim : Theme.fg
            }
        }

        Name {
            id: title

            Layout.maximumWidth: 160
            Layout.rightMargin: 8 - space.spacing
            visible: space.named && !spaces.cramped
            text: space.modelData.name
            color: Look.strong
            font.pixelSize: 22
            font.weight: 640
        }

        Num {
            id: digits

            visible: space.active ? !spaces.cramped : !spaces.tight
            text: space.number
            color: space.urgent ? Look.strong : space.named ? Look.soft : space.empty ? Look.dim : Theme.fg
            font.pixelSize: 18
            font.weight: space.urgent ? 750 : 600
        }
    }

    Item {
        id: stage

        readonly property real mid: width / 2

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        // the horizon: up to the outer groups, or fading towards the screen's edges
        Rectangle {
            visible: !root.compact
            x: leftGroup.x + leftGroup.width
            y: 27
            width: rightGroup.x - x
            height: 2
            color: Look.dim
        }

        Repeater {
            model: root.compact ? 2 : 0

            delegate: Rectangle {
                id: fade

                required property int index

                x: index === 0 ? 0 : rightGroup.x + rightGroup.width
                y: 27
                width: index === 0 ? leftGroup.x : stage.width - x
                height: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: fade.index; color: Qt.alpha(Look.dim, 0.12) }
                    GradientStop { position: 1 - fade.index; color: Look.dim }
                }
            }
        }

        // counted from the dial, so they stay put whatever the groups show
        Repeater {
            model: root.compact ? 0 : 2 * Math.floor(stage.mid / 40)

            delegate: Rectangle {
                required property int index
                readonly property int step: (index >> 1) + 1
                readonly property int size: step % 5 === 0 ? 18 : 8

                visible: index % 2 === 0 ? x > leftGroup.x + leftGroup.width + 10 && x < wire.x - 10 : x > wire.x + wire.width + 10 && x < rightGroup.x - 10
                x: Math.round(stage.mid + (index % 2 === 0 ? -40 : 40) * step) - 1
                y: 28 - size / 2
                width: 2
                height: size
                color: Look.dim
            }
        }

        // what threads the plates; stronger than the horizon
        Rectangle {
            id: wire

            x: (root.compact ? leftGroup.x : media.visible ? media.x : stage.mid - dial.reach(dial.rim, 28)) + 10
            y: 26
            width: (root.compact ? rightGroup.x + rightGroup.width : spaces.x + spaces.width) - 10 - x
            height: 4
            color: Qt.alpha(Base16.base01, 0.95)

            Rectangle {
                y: 1
                width: parent.width
                height: 2
                color: Look.line
            }
        }

        Row {
            id: leftGroup

            x: root.compact ? Math.max(16, stage.mid - dial.foot - media.natural - root.gap - width) : 16
            y: 8
            spacing: root.gap

            Back {
                id: power

                width: 40
                height: 40

                Socket {
                    glyph: "󰐥"
                    size: 40
                    ink: Theme.accPower
                    onClicked: Power.open = !Power.open
                }
            }

            Charge {
                id: charge

                visible: root.compact && Sys.battery !== null
            }

            Pod {
                id: machine

                Gauge {
                    glyph: "󰻠"
                    tint: Theme.accCpu
                    value: Sys.cpu
                    panel: cards.cpu
                    holdsCard: true
                }

                Gauge {
                    glyph: "󰍛"
                    tint: Theme.accMemory
                    value: Sys.mem.pct
                    panel: cards.ram
                    holdsCard: true
                }

                Gauge {
                    visible: Sys.temp !== null
                    glyph: alarm ? "󰀦" : warning ? "󰸁" : "󰔏"
                    tint: Theme.accTemp
                    value: Sys.temp?.value ?? 0
                    unit: "°"
                    warning: Sys.temp?.cls === "warning"
                    alarm: Sys.temp?.cls === "critical"
                    panel: cards.temp
                    holdsCard: true
                }
            }
        }

        RimPlate {
            id: media

            // with a player, whether there is one or not: the groups beside it stay where they are
            readonly property real natural: root.compact ? Math.min(510, stage.mid - dial.foot - 16 - root.gap - leftGroup.width) : 652
            // beside the socket, the keys and the rim
            readonly property real room: natural - 48 - 14 - 102 - 30

            // a load of 100 % takes a few pixels, which must not hide anything
            readonly property bool grown: root.player !== null && width > natural - 40

            mirrored: true
            x: stage.mid - dial.foot - width
            y: 8
            width: root.player ? natural : root.note ? noteRow.implicitWidth + 42 : 60
            opacity: root.player || root.note ? 1 : 0
            visible: opacity > 0

            Behavior on width {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animNormal }
            }

            Cell {
                id: noteRow

                visible: root.note !== null
                implicitHeight: 40
                padLeft: 2
                padRight: 0
                spacing: 12
                hoverable: false
                onClicked: Notifs.panelOpen = true

                Reticle {
                    implicitWidth: 40
                    implicitHeight: 40

                    Sym {
                        anchors.centerIn: parent
                        text: "󰂞"
                        size: 19
                        color: Look.accent
                    }
                }

                Name {
                    id: sender

                    Layout.maximumWidth: 160
                    Layout.rightMargin: -7
                    visible: text !== ":"
                    text: `${(root.note?.appName ?? "").replace(/\s+/g, " ")}:`
                    color: Look.soft
                    font.weight: 450
                }

                Name {
                    Layout.maximumWidth: media.room - 8 - (sender.visible ? sender.width + 5 : 0)
                    text: (root.note?.summary ?? "").replace(/\s+/g, " ")
                    color: Look.strong
                    font.weight: 620
                }
            }

            Cell {
                id: track

                readonly property real room: media.room - 38
                readonly property bool holdsCard: true

                visible: root.note === null && media.grown
                implicitHeight: 40
                padLeft: 2
                padRight: 0
                spacing: 0
                hoverable: false
                panel: root.note || !root.player ? null : cards.media
                onClicked: root.player.togglePlaying()
                onScrolled: steps => Readout.trackScrolled(steps)

                Seat {
                    lit: track.hovered

                    Sym {
                        anchors.centerIn: parent
                        text: Readout.playerIcon
                        size: 18
                        color: Theme.accMedia
                    }
                }

                Item {
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    implicitWidth: track.room
                    implicitHeight: 36

                    Name {
                        id: artist

                        anchors.verticalCenter: parent.verticalCenter
                        width: implicitWidth + 5
                        visible: text !== " —" && width + song.implicitWidth <= track.room
                        text: `${(root.player?.trackArtist ?? "").replace(/\s+/g, " ")} —`
                        color: Look.soft
                        font.weight: 450
                    }

                    Marquee {
                        id: song

                        x: artist.visible ? artist.width : 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, track.room - x)
                        text: Readout.title
                        color: Look.strong
                        family: "Archivo"
                        pixelSize: 18
                        weight: 620
                        renderType: Text.QtRendering
                        fade: true
                        fadeOut: true
                        rolling: Readout.playing
                    }
                }

                LevelMeter {
                    playing: Readout.playing
                    color: Look.accent
                }
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: 30
                }
                visible: media.grown
                spacing: 6

                Socket {
                    size: 30
                    glyph: "󰒮"
                    ink: Theme.accMedia
                    onClicked: root.player.previous()
                }

                Socket {
                    size: 30
                    glyph: Readout.playing ? "󰏤" : "󰐊"
                    ink: Theme.accMedia
                    on: Readout.playing
                    onClicked: root.player.togglePlaying()
                }

                Socket {
                    size: 30
                    glyph: "󰒭"
                    ink: Theme.accMedia
                    onClicked: root.player.next()
                }
            }
        }

        RimPlate {
            id: spaces

            readonly property var all: Spaces.of(root.host.screen)
            // up to the screen's edge: first the tunnel's name goes, then the numbers of the workspaces,
            // then those of the gauges, then the active one's name, and then the workspaces furthest from it
            readonly property real room: stage.mid - dial.foot - 16 - 76 - root.gap
            readonly property real spare: room - rightGroup.full - root.widthOf(spaceRow, false)
            readonly property bool tight: spare < 0
            readonly property real slimSpare: tight ? room - rightGroup.full - root.widthOf(spaceRow, true) : 0
            readonly property bool bare: slimSpare < 0
            readonly property bool cramped: slimSpare + rightGroup.full - rightGroup.slim < 0
            readonly property int most: Math.max(1, Math.floor((room - rightGroup.slim - 12) / (36 + spaceRow.spacing)))
            readonly property int from: Math.max(0, Math.min(all.findIndex(s => s.active) - Math.floor(most / 2), all.length - most))
            readonly property var shown: all.slice(from, from + most)
            readonly property int activeIndex: shown.findIndex(s => s.active)

            x: stage.mid + dial.foot
            y: 8
            width: spaceRow.x + spaceRow.width + 10
            glow: {
                const item = activeIndex < 0 || spaceRepeater.count === 0 ? null : spaceRepeater.itemAt(activeIndex);
                return item ? spaceRow.x + item.x + item.width + 30 : 0;
            }

            Arm {
                visible: spaces.activeIndex >= 0
                x: dial.reach(dial.rim, 28) - dial.foot
                width: spaceRow.x - x - (spaces.activeIndex === 0 ? 4 : 0)
            }

            Row {
                id: spaceRow

                x: 66
                spacing: root.compact ? 7 : 20

                Repeater {
                    id: spaceRepeater

                    model: ScriptModel {
                        values: spaces.shown
                    }

                    delegate: Space {}
                }
            }
        }

        Row {
            id: rightGroup

            // without the tunnel's name
            readonly property real full: root.widthOf(this, false)
            readonly property real slim: root.widthOf(this, true)

            x: Math.min(root.compact ? spaces.x + spaces.width + root.gap : Infinity, stage.width - 16 - width)
            y: 8
            z: 1
            spacing: root.gap

            Pod {
                id: network

                readonly property bool down: Readout.vpnKind === "down"
                // the tunnel's name gets what the workspaces leave
                readonly property real nameRoom: Math.min(180, spaces.spare - 24)

                tail: tunnelName.visible ? 18 : 2
                full: wave.full + slim - 36
                slim: 36 + root.seam + 36 + 4

                Gauge {
                    id: wave

                    glyph: Readout.netIcon
                    tint: Sys.netDevice ? Theme.accWifi : Theme.fg
                    value: Sys.wifi ? Sys.wifiStrength : Sys.netDevice ? 100 : 0
                    plain: Sys.netDevice !== null && !Sys.wifi
                    word: Sys.netDevice ? "" : "offline"
                    bare: spaces.bare
                    panel: cards.net
                    holdsCard: true
                }

                Socket {
                    readonly property bool holdsCard: true

                    spacing: 8
                    glyph: network.down ? "󰦜" : "󰖂"
                    ink: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : Look.dim
                    dashed: network.down
                    panel: cards.vpn

                    Num {
                        id: tunnelName

                        Layout.maximumWidth: network.nameRoom
                        visible: text !== "" && network.nameRoom >= Math.min(50, implicitWidth)
                        text: network.down ? "off" : Vpn.label
                        color: network.down ? Look.soft : Theme.fg
                        font.weight: network.down ? 520 : 620
                    }
                }
            }

            Pod {
                id: sound

                bare: spaces.bare

                // a muted microphone stays in sight
                Socket {
                    readonly property bool holdsCard: true

                    visible: Readout.source !== null && Readout.micOff
                    glyph: Readout.micIcon
                    ink: Theme.matchOnDark
                    panel: cards.levels
                    onClicked: Readout.micClicked()
                }

                Gauge {
                    glyph: Readout.volumeIcon
                    tint: Readout.muted ? Theme.fg : Theme.accVolume
                    value: Readout.muted ? 0 : Readout.volume
                    word: Readout.muted ? "muted" : ""
                    bare: spaces.bare
                    lit: hovered || Readout.muted
                    panel: cards.levels
                    holdsCard: true
                    onClicked: button => Readout.volumeClicked(button)
                    onScrolled: steps => Readout.volumeScrolled(steps)
                }
            }

            Charge {
                id: wideCharge

                visible: !root.compact && Sys.battery !== null
                bare: spaces.bare
            }

            // the tray unfolds over its neighbours, so nothing moves away from under the pointer
            Item {
                id: traySlot

                readonly property int count: Readout.trayItems.length
                readonly property bool folds: root.compact || count > 12
                readonly property real pitch: Math.min(44, spaces.room / count)
                readonly property real wide: (count - 1) * pitch + 40
                readonly property real full: implicitWidth
                readonly property real slim: implicitWidth
                // a tray icon with its menu open keeps the tray from folding under it
                property Item menuHolder: null

                visible: count > 0
                implicitWidth: folds ? 40 : wide
                implicitHeight: 40

                Back {
                    id: tray

                    readonly property bool open: !traySlot.folds || trayHover.hovered || traySlot.menuHolder !== null

                    x: Math.min(0, stage.width - 16 - rightGroup.x - traySlot.x - width)
                    width: open ? traySlot.wide : 40
                    height: 40
                    color: Base16.base01

                    Behavior on width {
                        enabled: traySlot.folds
                        NumberAnimation { duration: Theme.animDrawer; easing.type: Easing.OutCubic }
                    }

                    HoverHandler {
                        id: trayHover

                        // what it unfolded over must not open its card
                        blocking: true
                    }

                    Sym {
                        anchors.centerIn: parent
                        visible: !tray.open
                        text: "󰅁"
                        size: 22
                    }

                    Item {
                        anchors {
                            fill: parent
                            margins: 1
                        }
                        visible: tray.open
                        clip: true

                        Row {
                            x: 1

                            Repeater {
                                model: ScriptModel {
                                    values: Readout.trayItems
                                }

                                delegate: TrayIcon {
                                    id: icon

                                    implicitHeight: 38
                                    padRight: traySlot.pitch - iconSize - padLeft
                                    padLeft: 7
                                    iconSize: 22
                                    colorful: true
                                    roomyMenu: true
                                    stemmedMenu: true
                                    onMenuOpenChanged: {
                                        if (menuOpen) traySlot.menuHolder = this;
                                        else if (traySlot.menuHolder === this) traySlot.menuHolder = null;
                                    }
                                    data: Seat {
                                        z: -1
                                        y: 1
                                        lit: icon.menuOpen || icon.hovered
                                        border.width: icon.menuOpen ? 2 : 1
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // from the screen's edge down, so its top has no outline
        Item {
            id: dial

            // the dial's centre lies this far above the screen
            readonly property real depth: root.compact ? 60 : 138
            readonly property real hub: root.compact ? 110 : 190
            readonly property real edge: root.compact ? 5.5 : 4
            readonly property real inner: hub + 7
            readonly property real outer: inner + 46
            readonly property real rim: outer + 5
            // the plates beside it
            readonly property real cave: rim + 8
            readonly property real foot: reach(cave, 48)
            // degrees from the horizontal, where a segment starts and ends and where its icon sits
            readonly property real from: root.compact ? 8 : 30
            readonly property real to: root.compact ? 42 : 50.5
            readonly property real icon: root.compact ? 35 : 46.3
            readonly property real tip: to + (root.compact ? 2 : 0.9)

            // a circle that cuts out the corner between a segment's end and the hub
            readonly property point notchTop: at(hub + edge, tip)
            readonly property point notchEnd: at(rim, tip)
            readonly property real notchY: (notchEnd.x ** 2 + notchEnd.y ** 2 - notchTop.x ** 2 - notchTop.y ** 2) / (2 * (notchEnd.y - notchTop.y))
            readonly property real notchR: Math.hypot(notchTop.x, notchTop.y - notchY)

            // from the centre line
            function at(r, degrees) {
                return Qt.point(r * Math.cos(degrees * Math.PI / 180), r * Math.sin(degrees * Math.PI / 180) - depth);
            }

            // half the width of a circle at a height on the screen
            function reach(r, y) {
                return Math.sqrt(r * r - (depth + y) ** 2);
            }

            z: 2
            x: stage.mid - width / 2
            width: 2 * rim
            height: stage.height

            Silhouette {
                y: 4
                opacity: root.shade.a
                fill: Qt.alpha(root.shade, 1)
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 8
                    blur: 1
                }
            }

            Silhouette {
                fill: Qt.alpha(Base16.base01, 0.97)
            }

            Wing {
                mirrored: true
                glyph: Notifs.dnd ? "󰂛" : Notifs.count > 0 ? "󰂚" : "󰂜"
                ink: Notifs.count > 0 ? Theme.accWindow : Look.soft
                on: Notifs.dnd || Notifs.panelOpen
                tip: Readout.bellTip
                onClicked: button => Readout.bellClicked(button)
                data: Rectangle {
                    x: parent.hang + 7.5
                    y: dial.at(dial.inner + 24, dial.icon).y - 15.5
                    visible: Notifs.count > 0
                    width: 11
                    height: 11
                    radius: 5.5
                    color: parent.on ? Theme.onAccent : Look.accent
                }
            }

            Wing {
                glyph: Sys.idleInhibited ? "󰅶" : "󰾪"
                on: Sys.idleInhibited
                tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                onClicked: Sys.idleInhibited = !Sys.idleInhibited
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: time.hovered ? 2.5 : 1
                    strokeColor: time.hovered ? Look.accent : Look.line
                    fillGradient: LinearGradient {
                        y2: 50
                        GradientStop { position: 0; color: Base16.base02 }
                        GradientStop { position: 1; color: Base16.base00 }
                    }

                    PathAngleArc {
                        centerX: dial.width / 2
                        centerY: -dial.depth
                        radiusX: dial.hub
                        radiusY: dial.hub
                        sweepAngle: 360
                    }
                }
            }

            Repeater {
                model: 14

                delegate: Rectangle {
                    required property int index
                    readonly property int step: index >> 1
                    readonly property bool major: step % 3 === 0
                    readonly property real angle: root.compact ? 32 + 5 * step : 47 + 3 * step
                    readonly property point spot: dial.at(dial.hub - 5 - width / 2, index % 2 === 0 ? angle : 180 - angle)

                    x: dial.width / 2 + spot.x - width / 2
                    y: spot.y - height / 2
                    width: major ? 9 : 5
                    height: major ? 1.8 : 1.2
                    rotation: index % 2 === 0 ? angle : -angle
                    antialiasing: true
                    opacity: major ? 1 : 0.7
                    color: Look.dim
                }
            }

            ClockCell {
                id: time

                anchors.horizontalCenter: parent.horizontalCenter
                width: 2 * dial.reach(dial.hub, 0)
                height: dial.hub - dial.depth
                containmentMask: QtObject {
                    function contains(point: point): bool {
                        return Math.hypot(point.x - time.width / 2, point.y + dial.depth) < dial.hub;
                    }
                }
                panel: month
            }

            Num {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.top
                    verticalCenterOffset: root.compact ? 19 : 20
                }
                text: Qt.formatTime(time.date, "HH:mm")
                color: Look.strong
                font.pixelSize: root.compact ? 30 : 35
                font.weight: 640
            }

            Num {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.top
                    verticalCenterOffset: root.compact ? 40 : 42
                }
                text: root.locale.toString(time.date, "ddd dd.MM").replace(". ", " ")
                color: Look.soft
                font.pixelSize: root.compact ? 15 : 16
                font.weight: 560
            }

            // where the arm leaves the rim
            Rectangle {
                x: dial.rim + dial.reach(dial.rim, 28) - 4.5
                y: 23.5
                visible: spaces.activeIndex >= 0
                width: 9
                height: 9
                radius: 4.5
                color: Look.accent
            }
        }
    }

    component Silhouette: Shape {
        property alias fill: silhouette.fillColor

        width: parent.width
        height: parent.height
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: silhouette

            readonly property real r: dial.hub + dial.edge
            readonly property point end: dial.at(dial.rim, dial.tip)

            strokeColor: "transparent"
            fillRule: ShapePath.WindingFill

            PathSvg {
                path: `M${2 * dial.rim} ${-dial.depth} A${dial.rim} ${dial.rim} 0 0 1 ${dial.rim + silhouette.end.x} ${silhouette.end.y}`
                    + ` L${dial.rim} ${-dial.depth} L${dial.rim - silhouette.end.x} ${silhouette.end.y} A${dial.rim} ${dial.rim} 0 0 1 0 ${-dial.depth} Z`
                    + ` M${dial.rim + silhouette.r} ${-dial.depth} a${silhouette.r} ${silhouette.r} 0 0 1 ${-2 * silhouette.r} 0 Z`
            }
        }
    }

    // a segment of the ring around the hub
    component Wing: Cell {
        id: wing

        property bool mirrored: false
        property string glyph: ""
        property color ink: Look.soft
        property bool on: false
        // the dial's centre line from here
        readonly property real axis: mirrored ? dial.rim : 0
        readonly property real side: mirrored ? -1 : 1
        readonly property point spot: dial.at(dial.inner + 24, dial.icon)
        readonly property real hang: axis + side * spot.x

        function corner(r, degrees) {
            const p = dial.at(r, degrees);
            return `${axis + side * p.x} ${p.y}`;
        }

        x: mirrored ? 0 : dial.rim
        width: dial.rim
        height: dial.at(dial.rim, dial.tip).y
        hoverable: false
        containmentMask: QtObject {
            function contains(point: point): bool {
                const dx = (point.x - wing.axis) * wing.side;
                const dy = point.y + dial.depth;
                const r = Math.hypot(dx, dy);
                return r > dial.hub && r < dial.rim && Math.atan2(dy, dx) * 180 / Math.PI < dial.tip;
            }
        }
        data: [
            Shape {
                z: -1
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: wing.on ? Look.accent : wing.hovered ? root.hot : Base16.base02
                    strokeColor: wing.on || wing.hovered ? Look.accent : Look.line
                    strokeWidth: 1

                    PathSvg {
                        path: `M${wing.corner(dial.outer, dial.from)} A${dial.outer} ${dial.outer} 0 0 ${wing.mirrored ? 0 : 1} ${wing.corner(dial.outer, dial.to)}`
                            + ` L${wing.corner(dial.inner, dial.to)} A${dial.inner} ${dial.inner} 0 0 ${wing.mirrored ? 1 : 0} ${wing.corner(dial.inner, dial.from)} Z`
                    }
                }
            },
            Sym {
                x: wing.hang - width / 2
                y: wing.spot.y - height / 2
                text: wing.glyph
                size: 21
                color: wing.on ? Theme.onAccent : wing.ink
            }
        ]
    }

    Component {
        id: month

        Column {
            bottomPadding: 18

            Calendar {
                mode: time.mode
                offset: time.offset
                today: time.date
                roomy: true
            }

            Row {
                spacing: 18
                x: 22

                Hint {
                    key: "Scroll"
                    label: time.mode === 0 ? "month" : "year"
                }

                Hint {
                    key: "Right click"
                    label: time.mode === 0 ? "whole year" : "month"
                }
            }
        }
    }

    Cards {
        id: cards

        host: root.host.card
        look: ({ accent: Look.accent, card: root.cardColor, dim: Look.dim, display: "Archivo", line: Look.line, soft: Look.soft, strong: Look.strong })
    }
}
