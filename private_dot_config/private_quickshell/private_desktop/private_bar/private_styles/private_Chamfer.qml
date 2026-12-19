import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "../charts"

// Machined plates: every corner is cut at 45°, the two on the falling diagonal deeper, so each plate leans a little
// like `\`. Around the clock the plates interlock in steps, bent rules run out to the groups at the sides, hover
// brackets a cell and the meters are rows of slanted segments.
Item {
    id: root

    required property var host
    readonly property bool compact: host.compact
    readonly property real cardRadius: 3
    readonly property real cardCut: 9
    readonly property real cardGap: 16
    readonly property color cardColor: Base16.base01
    readonly property bool cardStem: true
    // nothing here is transparent enough to need it
    readonly property Region blurRegion: null
    readonly property Region mask: Region {
        Part { piece: power }
        Part { piece: spaces }
        Part { piece: machine }
        Part { piece: media }
        Part { piece: clock }
        Part { piece: alerts }
        Part { piece: network }
        Part { piece: sound }
        Part { piece: charge }
        // the tray unfolds out of its slot
        Part { piece: tray; shift: traySlot.x }
    }

    readonly property var locale: Qt.locale("de_DE")
    readonly property var player: Sys.player
    readonly property var note: Readout.note
    readonly property var latest: note ?? Notifs.stored[0] ?? null
    // the laptop has the same pieces, a little smaller
    readonly property real k: compact ? 0.9 : 1
    readonly property real tall: 46
    readonly property real edge: 6
    readonly property real gap: compact ? 16 : 28
    // between the cells inside a plate
    readonly property real inner: compact ? 6 : 14
    // the least rule between the middle and the groups at the sides
    readonly property real run: compact ? 20 : 40
    // the deep cuts on the falling diagonal and the light ones on the other
    readonly property real cut: 13
    readonly property real nick: 4
    // where two plates interlock: a seam at 45°, stepAt + stepRun deep, its foot stepRun in from the end
    readonly property real stepAt: 10
    readonly property real stepRun: 26
    readonly property real seam: 8
    // meters fold away when the screen has no room for them
    readonly property bool meters: !compact

    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Base16.subtext0
    readonly property color dim: Theme.fgDim
    readonly property color line: Theme.light ? Base16.overlay0 : Base16.base04
    readonly property color hairline: Qt.alpha(line, Theme.light ? 1 : 0.8)
    readonly property color accent: Theme.accClock
    readonly property color plateFill: Qt.alpha(Base16.base01, 0.96)
    readonly property color seatFill: Theme.light ? Base16.base00 : Qt.alpha(Base16.base00, 0.7)
    readonly property color unlit: Qt.alpha(line, Theme.light ? 0.4 : 0.5)
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.42) : Qt.alpha(Theme.crust, 0.6)

    component Part: Region {
        property Item piece
        property real shift: 0

        x: (shift + piece.x) * root.k
        width: piece.visible ? piece.width * root.k : 0
        height: piece.visible ? root.tall * root.k : 0
    }

    component Sym: Glyph {
        size: 21
        renderType: Text.QtRendering
        horizontalAlignment: Text.AlignHCenter
    }

    component Fig: Text {
        color: root.strong
        font.family: Theme.fontFamily
        font.pixelSize: 19
        font.weight: 640
        textFormat: Text.PlainText
    }

    component Word: Text {
        color: root.strong
        font.family: "Archivo"
        font.pixelSize: 19
        font.weight: 600
        font.variableAxes: ({ wdth: 108 })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    // an outline from its ends: cut corners, or a step where it meets a neighbour, its top reaching "over" the
    // neighbour or its foot "under" it, the step's slant running up into the top edge; `mirrored` moves the deep cuts onto the rising diagonal
    component Outline: Shape {
        id: outline

        property string leftEnd: "cut"
        property string rightEnd: "cut"
        property bool mirrored: false
        property real deep: root.cut
        property real light: root.nick
        property color fill: root.plateFill
        property color stroke: root.hairline
        property real strokeWidth: 1
        readonly property real tl: mirrored ? deep : light
        readonly property real tr: mirrored ? light : deep
        readonly property real br: mirrored ? deep : light
        readonly property real bl: mirrored ? light : deep
        readonly property string path: {
            const w = width, h = height, e = strokeWidth / 2, a = root.stepAt, s = root.stepRun;
            let p = leftEnd === "over" ? `M${e - a} ${e}` : leftEnd === "under" ? `M${s + a} ${e}` : `M${tl} ${e}`;
            p += rightEnd === "over" ? ` H${w - e + a} L${w - s} ${a + s} V${h - e}`
                : rightEnd === "under" ? ` H${w - s - a} L${w - e} ${a + s} V${h - e}`
                : ` H${w - tr} L${w - e} ${tr} V${h - br} L${w - br} ${h - e}`;
            p += leftEnd === "over" ? ` H${s} V${a + s} Z`
                : leftEnd === "under" ? ` H${e} V${a + s} Z`
                : ` H${bl} L${e} ${h - bl} V${tl} Z`;
            return p;
        }

        // the slanted edge of an end, from its top: the deep cut or the step
        function slope(right) {
            const w = width, h = height, a = root.stepAt, s = root.stepRun;
            const kind = right ? rightEnd : leftEnd;
            if (right)
                return kind === "over" ? [w + a, 0, w - s, a + s] : kind === "under" ? [w - s - a, 0, w, a + s] : mirrored ? [w, h - br, w - br, h] : [w - tr, 0, w, tr];
            return kind === "over" ? [-a, 0, s, a + s] : kind === "under" ? [s + a, 0, 0, a + s] : mirrored ? [tl, 0, 0, tl] : [0, h - bl, bl, h];
        }

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: outline.fill
            strokeColor: outline.stroke
            strokeWidth: outline.strokeWidth
            joinStyle: ShapePath.MiterJoin

            PathSvg { path: outline.path }
        }
    }

    component Plate: Item {
        id: plate

        default property alias content: inside.data
        property alias leftEnd: shape.leftEnd
        property alias rightEnd: shape.rightEnd
        property alias mirrored: shape.mirrored
        property alias fill: shape.fill
        property bool lit: false

        height: root.tall

        // the shadow follows the cuts, so none shows in the seams
        Outline {
            anchors.fill: parent
            anchors.topMargin: 4
            anchors.bottomMargin: -4
            leftEnd: shape.leftEnd
            rightEnd: shape.rightEnd
            mirrored: shape.mirrored
            fill: root.shade
            stroke: "transparent"
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 12
                blur: 0.8
            }
        }

        Outline {
            id: shape

            anchors.fill: parent
            stroke: plate.lit ? root.accent : root.hairline
        }

        // the slanted edges, cut or stepped, lit a little way in
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Qt.alpha(root.accent, plate.lit ? 1 : 0.75)
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg {
                    path: {
                        const o = 3.5, t = 2;
                        let p = "";
                        for (const right of [false, true]) {
                            const [x1, y1, x2, y2] = shape.slope(right);
                            const dx = Math.sign(x2 - x1), nx = right ? -1 : 1, ny = -nx * dx;
                            p += `M${x1 + o * nx + t * dx} ${y1 + o * ny + t} L${x2 + o * nx - t * dx} ${y2 + o * ny - t} `;
                        }
                        return p;
                    }
                }
            }
        }

        Item {
            id: inside

            anchors.fill: parent
        }
    }

    // corner brackets bent round the deep cuts, top right and bottom left
    component Brackets: Shape {
        id: brackets

        property real deep: 9
        property real arm: 8
        property color color: root.accent
        property bool shown: false

        opacity: shown ? 1 : 0
        scale: shown ? 1 : 1.12
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        ShapePath {
            strokeColor: brackets.color
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin

            PathSvg {
                path: {
                    const w = brackets.width, h = brackets.height, d = brackets.deep, a = brackets.arm;
                    return `M${w - d - a} 1 H${w - d} L${w - 1} ${d} V${d + a} M${d + a} ${h - 1} H${d} L1 ${h - d} V${h - d - a}`;
                }
            }
        }
    }

    // a meter: segments leaning like the cuts, each a little taller than the one before
    component Steps: Shape {
        id: steps

        property real value: 0
        property color tint: root.accent
        property int count: 10
        readonly property real pitch: 6
        readonly property real bar: 3.5
        readonly property real low: 7
        readonly property real high: 17
        readonly property int lit: Math.round(count * Math.max(0, Math.min(100, value)) / 100)

        function segments(from, to) {
            let p = "";
            for (let i = from; i < to; i++) {
                const h = low + (high - low) * i / (count - 1);
                const x = i * pitch;
                const slant = h * 0.6;
                p += `M${x + slant} ${high} L${x} ${high - h} H${x + bar} L${x + slant + bar} ${high} Z `;
            }
            return p || "M0 0";
        }

        implicitWidth: (count - 1) * pitch + bar + high * 0.6
        implicitHeight: high
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: steps.tint

            PathSvg { path: steps.segments(0, steps.lit) }
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: root.unlit

            PathSvg { path: steps.segments(steps.lit, steps.count) }
        }
    }

    // an icon, its number or a word, and a meter
    component Gauge: Cell {
        id: gauge

        property string glyph: ""
        property color tint: Theme.fg
        property real value: 0
        property string unit: "%"
        property string word: ""
        property bool plain: false
        property bool meter: root.meters
        property bool warning: false
        property bool alarm: false
        property bool holdsCard: false
        readonly property bool lit: hovered
        readonly property color level: alarm ? Theme.stCritical : warning ? Theme.stWarning : root.accent

        implicitHeight: 38
        padLeft: root.compact ? 6 : 8
        padRight: root.compact ? 7 : 10
        spacing: 8
        hoverable: false
        data: Brackets {
            anchors.fill: parent
            shown: gauge.lit || gauge.alarm
            color: gauge.alarm ? Theme.stCritical : root.accent
        }

        Sym {
            text: gauge.glyph
            color: gauge.alarm ? Theme.stCritical : gauge.warning ? Theme.stWarning : gauge.tint
            pulsing: gauge.alarm
        }

        // wide enough for two digits, so a changing load doesn't push its neighbours around
        Row {
            visible: !gauge.plain && gauge.word === ""
            Layout.minimumWidth: gauge.unit === "%" ? 35 : 30
            spacing: 1

            Fig {
                id: digits

                text: Math.round(gauge.value)
                color: gauge.alarm ? Theme.stCritical : root.strong
            }

            Fig {
                anchors.baseline: digits.baseline
                text: gauge.unit
                color: root.soft
                font.pixelSize: 15
                font.weight: 500
            }
        }

        Word {
            Layout.maximumWidth: 180
            visible: gauge.word !== "" && !gauge.plain
            text: gauge.word
            color: root.soft
            font.weight: 500
        }

        Steps {
            visible: gauge.meter && !gauge.plain && gauge.word === ""
            Layout.leftMargin: 2
            value: gauge.value
            tint: gauge.level
        }
    }

    // an icon on its own; `on` fills it
    component Key: Cell {
        id: key

        property string glyph: ""
        property color ink: root.soft
        property bool on: false
        property real size: 38
        readonly property bool lit: hovered

        implicitHeight: size
        padLeft: 0
        padRight: 0
        hoverable: false
        data: [
            Outline {
                z: -1
                anchors.fill: parent
                deep: 8
                light: 3
                fill: key.on ? root.accent : "transparent"
                stroke: key.on ? root.accent : "transparent"
            },
            Brackets {
                anchors.fill: parent
                deep: 8
                arm: 6
                shown: key.lit && !key.on
            }
        ]

        Sym {
            Layout.preferredWidth: key.size
            text: key.glyph
            color: key.on ? Theme.onAccent : key.ink
        }
    }

    component Space: Cell {
        id: space

        required property var modelData
        required property int index
        readonly property bool active: modelData.active
        readonly property bool urgent: modelData.urgent && !active
        readonly property string number: Spaces.number(modelData)
        readonly property bool named: active && modelData.name !== number && modelData.name !== ""
        readonly property bool lit: hovered
        // the active tab is as wide whichever workspace it is, so nothing after it moves on a switch
        readonly property real slack: active ? spaces.nameRoom - (named ? Math.min(160, label.implicitWidth) + spacing : 0) : 0
        // the copy inside the sliding plate, in its colours
        property bool inverted: false

        implicitHeight: 36
        padLeft: (root.compact && !active ? 7 : 10) + slack / 2
        padRight: (root.compact && !active ? 7 : 12) + slack / 2
        spacing: 8
        hoverable: false
        onClicked: modelData.activate()
        onScrolled: steps => Spaces.step(steps)
        data: [
            Outline {
                z: -1
                anchors.fill: parent
                visible: !space.inverted && space.urgent
                deep: 9
                light: 3
                fill: Theme.stCritical
                stroke: Theme.stCritical

                SequentialAnimation on opacity {
                    running: space.urgent && !space.inverted
                    loops: Animation.Infinite
                    alwaysRunToEnd: true

                    NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            },
            Brackets {
                anchors.fill: parent
                deep: 9
                arm: 6
                shown: !space.inverted && space.lit && !space.active
            }
        ]

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Sym {
            text: Spaces.icon(space.modelData)
            size: 20
            color: space.inverted || space.urgent ? Theme.onAccent : Theme.accWorkspace
        }

        Word {
            id: label

            Layout.maximumWidth: 160
            visible: space.named
            text: space.modelData.name
            color: space.inverted ? Theme.onAccent : root.strong
            font.weight: 680
        }

        Fig {
            visible: space.active || !root.compact
            text: space.number
            color: space.inverted || space.urgent ? Theme.onAccent : root.soft
            font.pixelSize: 17
            opacity: space.named ? 0.75 : 1
        }
    }

    // the rule joining two plates: straight between the plates of a group, bent at 45° between a group and the middle,
    // out at the top and in at the bottom, or the other way round when `rising`
    component Rule: Shape {
        id: rule

        property real from: 0
        property real to: 0
        property bool bent: false
        property bool rising: false
        // how far from the middle's end it would like to bend; it stays between the pins
        property real near: 0
        // clear of the deep cuts at both ends
        readonly property real high: 15
        readonly property real low: 31
        readonly property real drop: bent ? low - high : 0
        readonly property real out: rising ? high + drop : high
        readonly property real into: rising ? high : high + drop
        readonly property real bend: {
            const lo = from + 6, hi = to - 6 - drop;
            const want = rising ? from + near : to - near - drop;
            return hi < lo ? (from + to - drop) / 2 : Math.max(lo, Math.min(hi, want));
        }

        x: 0
        y: 0
        width: to
        height: root.tall
        visible: to > from
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.line
            strokeWidth: 2
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            capStyle: ShapePath.FlatCap

            PathSvg {
                path: `M${rule.from} ${rule.out} H${rule.bend} L${rule.bend + rule.drop} ${rule.into} H${rule.to}`
            }
        }

        // the bend lit, as the falling edges of the plates are
        ShapePath {
            strokeColor: rule.bent ? root.accent : "transparent"
            strokeWidth: 2.5
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap

            PathSvg {
                path: `M${rule.bend} ${rule.out} L${rule.bend + rule.drop} ${rule.into}`
            }
        }

        // where it leaves and where it arrives
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.line

            PathSvg {
                path: `M${rule.from} ${rule.out - 4} h5 v8 h-5 Z M${rule.to - 5} ${rule.into - 4} h5 v8 h-5 Z`
            }
        }
    }

    Item {
        id: stage

        readonly property real mid: Math.round(width / 2)

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        // one circuit: every plate joined to its neighbours, the long stretches bending close to the middle
        Repeater {
            model: {
                const all = [power, spaces, machine, media, alerts, network, sound, charge, traySlot].filter(p => p.visible);
                return all.slice(1).map((p, i) => [all[i], p]);
            }

            delegate: Rule {
                required property var modelData

                from: modelData[0].x + modelData[0].width
                to: modelData[1].x
                bent: modelData[1] === media || modelData[0] === alerts
                rising: modelData[0] === alerts
                near: root.compact ? 40 : 120
            }
        }

        // the left group: power, workspaces, machine
        Plate {
            id: power

            x: root.edge
            width: root.tall
            lit: powerKey.lit

            Key {
                id: powerKey

                anchors.centerIn: parent
                glyph: "󰐥"
                ink: Theme.accPower
                onClicked: Power.open = !Power.open
            }
        }

        Plate {
            id: spaces

            readonly property var all: Spaces.of(root.host.screen)
            // up to what the clock and the music leave, dropping the workspaces furthest from the active one
            readonly property real room: clock.x - x - machine.width - 2 * root.gap - 300
            readonly property int current: all.findIndex(s => s.active)
            // the longest name, up to the 160 a label allows, and the gap before it
            readonly property real nameRoom: names.width > 0 ? Math.min(160, names.width) + 8 : 0
            readonly property int most: Math.max(1, Math.floor((room - 18 - 64 - nameRoom) / ((root.compact ? 34 : 61) + spaceRow.spacing)) + 1)
            readonly property int from: Math.max(0, Math.min(current - Math.floor(most / 2), all.length - most))
            readonly property var shown: all.slice(from, from + most)
            readonly property int activeIndex: shown.findIndex(s => s.active)
            readonly property Item activeItem: activeIndex >= 0 && spaceRepeater.count > activeIndex ? spaceRepeater.itemAt(activeIndex) : null

            x: power.x + power.width + root.gap
            width: spaceRow.width + 18

            Column {
                id: names

                visible: false

                Repeater {
                    model: ScriptModel {
                        values: spaces.all.filter(s => s.name && s.name !== Spaces.number(s)).map(s => s.name)
                    }

                    delegate: Word {
                        required property string modelData

                        text: modelData
                        font.weight: 680
                    }
                }
            }

            Row {
                id: spaceRow

                x: 9
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    id: spaceRepeater

                    model: ScriptModel {
                        values: spaces.shown
                    }

                    delegate: Space {}
                }
            }

            // the active workspace's plate: one, so it slides from tab to tab, with the tabs drawn again inside it in
            // its colours, so the text turns exactly where its edge is
            Item {
                id: marker

                x: spaceRow.x + (spaces.activeItem?.x ?? 0)
                y: spaceRow.y
                width: spaces.activeItem?.width ?? 0
                height: 36
                visible: spaces.activeItem !== null

                Behavior on x {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }

                Behavior on width {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }

                Outline {
                    anchors.fill: parent
                    deep: 9
                    light: 3
                    fill: Theme.accWorkspace
                    stroke: Theme.accWorkspace
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    Row {
                        x: spaceRow.x - marker.x
                        spacing: spaceRow.spacing
                        enabled: false

                        Repeater {
                            model: ScriptModel {
                                values: spaces.shown
                            }

                            delegate: Space {
                                inverted: true
                            }
                        }
                    }
                }

                Brackets {
                    anchors {
                        fill: parent
                        margins: -4
                    }
                    deep: 11
                    arm: 7
                    color: Theme.accWorkspace
                    shown: true
                }
            }
        }

        Plate {
            id: machine

            x: spaces.x + spaces.width + root.gap
            width: machineRow.implicitWidth + 16

            RowLayout {
                id: machineRow

                x: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.inner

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

        // the middle, mirrored round the clock: the music on the left and the bell with the newest notification on
        // the right, always as wide as each other
        Plate {
            id: media

            // music or a notification widen both flanks, as far as the tighter side allows
            readonly property bool wide: root.player !== null || root.latest !== null
            readonly property real natural: root.compact ? 420 : 660
            // the gap and a stretch of rule to the groups at the sides, less the step it reaches into the clock with
            readonly property real reach: root.gap + root.run - root.stepRun + root.seam
            readonly property real most: Math.min(clock.x - machine.x - machine.width, network.x - clock.x - clock.width) - reach
            readonly property real span: wide ? Math.min(most, natural) : root.stepRun + bell.implicitWidth + idle.implicitWidth + 40
            // beside the seat, the level meter, the keys and the step
            readonly property real room: span - 70 - (root.compact ? 0 : 40) - keys.implicitWidth - 8 - root.stepRun - 22

            x: clock.x + root.stepRun - root.seam - width
            width: span
            rightEnd: "over"
            mirrored: true
            lit: track.lit

            Cell {
                id: track

                readonly property bool holdsCard: true
                readonly property bool lit: hovered && root.player !== null

                x: 12
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 38
                padLeft: 0
                padRight: 6
                spacing: 12
                hoverable: false
                panel: root.player ? cards.media : null
                onClicked: root.player?.togglePlaying()
                onScrolled: steps => Readout.trackScrolled(steps)
                data: Brackets {
                    anchors.fill: parent
                    shown: track.lit
                }

                Item {
                    implicitWidth: 34
                    implicitHeight: 34

                    Outline {
                        anchors.fill: parent
                        deep: 9
                        light: 3
                        fill: root.seatFill
                    }

                    Sym {
                        anchors.centerIn: parent
                        text: Readout.playerIcon
                        size: 18
                        color: root.player ? Theme.accMedia : root.dim
                    }
                }

                Item {
                    visible: media.wide
                    implicitWidth: Math.max(0, media.room)
                    implicitHeight: 36

                    Word {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.player === null
                        text: "nothing playing"
                        color: root.dim
                        font.weight: 450
                    }

                    Word {
                        id: artist

                        anchors.verticalCenter: parent.verticalCenter
                        width: implicitWidth + 6
                        visible: text !== " —" && width + song.implicitWidth <= parent.width
                        text: `${(root.player?.trackArtist ?? "").replace(/\s+/g, " ")} —`
                        color: root.soft
                        font.weight: 450
                    }

                    Marquee {
                        id: song

                        x: artist.visible ? artist.width : 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width - x)
                        text: root.player ? Readout.title : ""
                        color: root.strong
                        family: "Archivo"
                        axes: ({ wdth: 108 })
                        pixelSize: 19
                        weight: 620
                        renderType: Text.QtRendering
                        fade: true
                        fadeOut: true
                        rolling: Readout.playing
                    }
                }

                LevelMeter {
                    visible: !root.compact && root.player !== null
                    playing: Readout.playing
                    color: root.accent
                }
            }

            Row {
                id: keys

                readonly property real size: root.compact ? 32 : 36

                anchors {
                    right: parent.right
                    rightMargin: root.stepRun + 10
                    verticalCenter: parent.verticalCenter
                }
                visible: root.player !== null
                spacing: 4

                // the laptop keeps play and pause, the card has the rest
                Key {
                    visible: !root.compact
                    size: keys.size
                    glyph: "󰒮"
                    ink: Theme.accMedia
                    onClicked: root.player.previous()
                }

                Key {
                    size: keys.size
                    glyph: Readout.playing ? "󰏤" : "󰐊"
                    ink: Theme.accMedia
                    on: Readout.playing
                    onClicked: root.player.togglePlaying()
                }

                Key {
                    visible: !root.compact
                    size: keys.size
                    glyph: "󰒭"
                    ink: Theme.accMedia
                    onClicked: root.player.next()
                }
            }
        }

        Plate {
            id: clock

            x: stage.mid - width / 2
            width: time.implicitWidth + 2 * root.stepRun + 20
            leftEnd: "under"
            rightEnd: "under"
            fill: Qt.alpha(Base16.base02, 0.97)
            lit: time.hovered

            // the top edge lit, between the steps
            Rectangle {
                x: root.stepRun + root.stepAt + 6
                y: 0
                width: parent.width - 2 * (root.stepRun + root.stepAt) - 12
                height: 2.5
                color: root.accent
            }

            ClockCell {
                id: time

                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                implicitHeight: 40
                padLeft: 4
                padRight: 4
                spacing: 12

                Fig {
                    text: Qt.formatTime(time.date, "HH:mm")
                    font.pixelSize: 29
                    font.weight: 700
                }

                Rectangle {
                    implicitWidth: 2
                    implicitHeight: 24
                    rotation: -35
                    antialiasing: true
                    color: root.line
                }

                Column {
                    spacing: -3

                    Fig {
                        text: root.locale.toString(time.date, "ddd").replace(".", "").toUpperCase()
                        color: root.accent
                        font.pixelSize: 13
                        font.weight: 700
                        font.letterSpacing: 1.5
                    }

                    Fig {
                        text: root.locale.toString(time.date, "dd.MM")
                        color: root.soft
                        font.pixelSize: 16
                        font.weight: 560
                    }
                }
            }
        }

        Plate {
            id: alerts

            readonly property string screenName: root.host.screen?.name ?? ""

            x: clock.x + clock.width - root.stepRun + root.seam
            width: media.width
            leftEnd: "over"
            lit: Notifs.panelOpen
            Component.onCompleted: Notifs.bells = Notifs.bells.concat(alerts)
            Component.onDestruction: Notifs.bells = Notifs.bells.filter(bell => bell !== alerts)

            RowLayout {
                x: root.stepRun + 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Key {
                    id: bell

                    glyph: Notifs.dnd ? "󰂛" : Notifs.count > 0 ? "󰂚" : "󰂜"
                    ink: Notifs.count > 0 ? Theme.accWindow : root.soft
                    on: Notifs.dnd || Notifs.panelOpen
                    tip: Readout.bellTip
                    onClicked: button => Readout.bellClicked(button)

                    Fig {
                        visible: Notifs.count > 0
                        Layout.leftMargin: -10
                        Layout.rightMargin: 8
                        text: Notifs.count
                        color: bell.on ? Theme.onAccent : Theme.accWindow
                        font.pixelSize: 15
                    }
                }

                Cell {
                    visible: media.wide
                    implicitHeight: 38
                    padLeft: 0
                    padRight: 0
                    spacing: 8
                    hoverable: false
                    onClicked: Notifs.panelOpen = true

                    Word {
                        id: sender

                        Layout.maximumWidth: 160
                        visible: root.latest !== null
                        text: `${(root.latest?.appName ?? "").replace(/\s+/g, " ")}:`
                        color: root.soft
                        font.weight: 450
                    }

                    Word {
                        Layout.maximumWidth: Math.max(0, alerts.width - root.stepRun - 10 - bell.implicitWidth - 10 - (sender.visible ? Math.min(160, sender.implicitWidth) + 8 : 0) - idle.implicitWidth - 28)
                        text: root.latest ? (root.latest.summary ?? "").replace(/\s+/g, " ") : "no notifications"
                        // fresh while it would pop up, quieter after
                        color: root.note ? root.strong : root.latest ? root.soft : root.dim
                        font.weight: root.note ? 600 : 450
                    }
                }
            }

            Key {
                id: idle

                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                glyph: Sys.idleInhibited ? "󰅶" : "󰾪"
                ink: Theme.accIdle
                on: Sys.idleInhibited
                tip: Sys.idleInhibited ? "Idle inhibited" : "Idle allowed"
                onClicked: Sys.idleInhibited = !Sys.idleInhibited
            }
        }

        // the right group, from the screen's edge in: tray, battery, sound, network
        Plate {
            id: network

            x: sound.x - root.gap - width
            width: netRow.implicitWidth + 16

            RowLayout {
                id: netRow

                x: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.inner

                Gauge {
                    glyph: Readout.netIcon
                    tint: Sys.netDevice ? Theme.accWifi : root.dim
                    value: Sys.wifi ? Sys.wifiStrength : Sys.netDevice ? 100 : 0
                    plain: Sys.netDevice !== null && !Sys.wifi
                    word: Sys.netDevice ? "" : "offline"
                    padRight: plain ? 8 : 10
                    panel: cards.net
                    holdsCard: true
                }

                Gauge {
                    readonly property bool down: Readout.vpnKind === "down"

                    glyph: down ? "󰦞" : "󰖂"
                    tint: Readout.vpnKind === "wireguard" ? Theme.vpnWireguard : Readout.vpnKind === "tailscale" ? Theme.vpnTailscale : root.dim
                    word: down ? "off" : Vpn.label
                    panel: cards.vpn
                    holdsCard: true
                }
            }
        }

        Plate {
            id: sound

            x: charge.x - root.gap - width
            width: soundRow.implicitWidth + 16

            RowLayout {
                id: soundRow

                x: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.inner

                Gauge {
                    visible: Sys.backlight !== null
                    glyph: Readout.brightnessIcon
                    tint: Theme.accBacklight
                    value: Readout.brightness
                    panel: cards.levels
                    holdsCard: true
                    onScrolled: steps => Sys.stepBacklight(steps)
                }

                Gauge {
                    // struck through and red while muted
                    glyph: Readout.micIcon
                    tint: Readout.micOff ? Theme.matchOnDark : Theme.accMic
                    plain: true
                    padRight: 8
                    panel: cards.levels
                    holdsCard: true
                    onClicked: Readout.micClicked()
                }

                Gauge {
                    glyph: Readout.volumeIcon
                    tint: Readout.muted ? Theme.matchOnDark : Theme.accVolume
                    value: Readout.muted ? 0 : Readout.volume
                    word: Readout.muted ? "muted" : ""
                    panel: cards.levels
                    holdsCard: true
                    onClicked: button => Readout.volumeClicked(button)
                    onScrolled: steps => Readout.volumeScrolled(steps)
                }
            }
        }

        Plate {
            id: charge

            x: traySlot.x - root.gap - width
            width: Sys.battery ? chargeGauge.implicitWidth + 16 : -root.gap
            visible: Sys.battery !== null

            Gauge {
                id: chargeGauge

                x: 8
                anchors.verticalCenter: parent.verticalCenter
                glyph: Readout.charging ? "󰂄" : Readout.batteryLow ? "󰂃" : Readout.batteryIcon
                tint: Readout.charging ? Theme.stCharging : Theme.accBattery
                value: Readout.charge
                warning: Readout.batteryLow && !alarm
                alarm: Readout.batteryCritical
                panel: cards.battery
                holdsCard: true
            }
        }

        // the tray unfolds over its neighbours, so nothing moves away from under the pointer
        Item {
            id: traySlot

            readonly property int count: Readout.trayItems.length
            readonly property bool folds: root.compact && count > 3
            readonly property real wide: count * 40 + 16
            // a tray icon with its menu open keeps the tray from folding under it
            property Item menuHolder: null

            x: stage.width - root.edge - width
            width: count === 0 ? -root.gap : folds ? root.tall : wide
            height: root.tall
            visible: count > 0

            Plate {
                id: tray

                readonly property bool open: !traySlot.folds || trayHover.hovered || traySlot.menuHolder !== null

                x: traySlot.width - width
                width: open ? traySlot.wide : root.tall
                lit: open && traySlot.folds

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
                }

                Row {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: tray.open

                    Repeater {
                        model: ScriptModel {
                            values: Readout.trayItems
                        }

                        delegate: TrayIcon {
                            id: icon

                            implicitHeight: 38
                            padLeft: 9
                            padRight: 9
                            iconSize: 22
                            colorful: true
                            roomyMenu: true
                            stemmedMenu: true
                            onMenuOpenChanged: {
                                if (menuOpen) traySlot.menuHolder = this;
                                else if (traySlot.menuHolder === this) traySlot.menuHolder = null;
                            }
                            data: Brackets {
                                anchors.fill: parent
                                deep: 8
                                arm: 6
                                shown: icon.menuOpen || icon.hovered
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
        look: ({ accent: root.accent, card: root.cardColor, dim: root.dim, display: "Archivo", line: root.line, radius: 3, soft: root.soft, stretch: 108, strong: root.strong })
    }
}
