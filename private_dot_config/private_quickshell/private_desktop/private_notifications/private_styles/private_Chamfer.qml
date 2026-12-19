import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../Duration.js" as Duration
import "../Notify.js" as Notify
import "../Todo.js" as Todo
import "chamfer"

// The Chamfer bar's bell plate drops a strip on two wires, as the launcher drops from the clock. Below it a back
// plate carries a bus: the toggles, the levels, the music and the day hang on it first, then the notifications, one
// plate per sender. The selected notification opens on a plate wired off the bus to the left.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property int closeDuration: 300
    readonly property Region blurRegion: null

    readonly property Drop drop: Drop {
        screen: root.host.screen
    }
    readonly property bool compact: drop.compact
    readonly property real colWidth: drop.colWidth
    readonly property real headHeight: 12
    readonly property real tap: 30
    readonly property real gap: 12
    readonly property real detailWidth: compact ? 420 : 470

    readonly property var player: controls.player
    readonly property var locale: Qt.locale("de_DE")

    // one plate per sender and urgency, in the order of the entries: critical first, low last
    readonly property var groups: {
        const out = [];
        for (const entry of host.entries) {
            const key = `${entry.level}\n${entry.app}`;
            let group = out.find(g => g.key === key);
            if (!group) {
                group = { key, level: entry.level, name: entry.name, newest: entry.newest, entries: [] };
                out.push(group);
            }
            group.entries.push(entry);
        }
        return out;
    }

    // where the selected row sits on the stage, set by the row itself
    property real selY: 0
    property real selTapY: 0
    property bool selInView: false
    readonly property var sel: host.currentEntry
    readonly property bool detailShown: sel !== null && selInView && bus >= 1 && !host.closing

    // 0 is the bell plate on the bar, 1 the open column
    property real unfold: 0
    readonly property real fall: ease(span(0, 0.35))
    readonly property real backGrow: ease(span(0.25, 0.7))
    readonly property real bus: span(0.35, 1)

    property bool mixerOpen: false
    property bool todoOpen: false

    function span(from, to) {
        return Math.max(0, Math.min(1, (unfold - from) / (to - from)));
    }

    function ease(t) {
        return 1 - Math.pow(1 - t, 3);
    }

    function lerp(a, b, t) {
        return a + (b - a) * t;
    }

    function tint(id) {
        return ({
            wifi: Theme.accWifi,
            bluetooth: Theme.accWorkspace,
            vpn: Theme.vpnWireguard,
            dnd: Theme.accWindow,
            night: Theme.accTemp,
            screenshot: Theme.accPower
        })[id] ?? Look.soft;
    }

    function percent(value) {
        return `${Math.round(value * 100)}`;
    }

    Component.onCompleted: unfold = 1

    Connections {
        target: root.host

        // opening again while closing keeps the window, so the column unfolds back
        function onClosingChanged() {
            const open = !root.host.closing;
            unfoldAnim.duration = open ? 700 : root.closeDuration;
            unfoldAnim.easing.type = open ? Easing.Linear : Easing.InQuad;
            root.unfold = open ? 1 : 0;
        }
    }

    Behavior on unfold {
        NumberAnimation {
            id: unfoldAnim

            duration: 700
        }
    }

    component Fig: Text {
        color: Look.strong
        font.family: Theme.fontFamily
        font.pixelSize: 15
        font.weight: 600
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }

    component Small: Text {
        color: Look.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: 600
        font.letterSpacing: 1.5
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }

    component Body: Text {
        color: Look.soft
        font.family: "Archivo"
        font.pixelSize: 14
        font.weight: 450
        textFormat: Text.StyledText
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    // a piece on the bus: a tap from the bus pin to a cut plate; it slides in once the bus has reached it
    component Hung: Item {
        id: hung

        default property alias content: inside.data
        property real tapY: 23
        // its tap on the stage
        property real at: 0
        property bool lit: false
        property color stroke: lit ? Look.accent : Look.slotStroke
        property color fill: Look.slotFill
        property color tapColor: lit ? Look.accent : Look.line
        readonly property real reveal: Math.max(0, Math.min(1, (busWire.from + busWire.reach - at) / 30 + 1))

        opacity: reveal

        Item {
            anchors.fill: parent
            transform: Translate { x: (1 - hung.reveal) * -28 }

            Wire {
                anchors.fill: parent
                points: [[6, hung.tapY], [root.tap, hung.tapY]]
                lit: hung.lit
                color: hung.tapColor
            }

            Outline {
                id: plate

                x: root.tap
                width: parent.width - root.tap
                height: parent.height
                deep: 11
                light: 3
                fill: hung.fill
                stroke: hung.stroke
            }

            Edges {
                anchors.fill: plate
                shape: plate
                visible: hung.lit
                lit: true
                color: hung.stroke
            }

            Item {
                id: inside

                x: plate.x
                width: plate.width
                height: plate.height
            }
        }
    }

    // a row of the levels: a key, a meter and its number
    component Level: RowLayout {
        id: level

        property string glyph: ""
        property string label: ""
        property real value: 0
        property color tint: Base16.base0D
        property bool muted: false

        signal moved(real value)
        signal keyClicked

        spacing: 10

        Key {
            size: 36
            glyph: level.glyph
            ink: level.muted ? Look.dim : level.tint
            onClicked: level.keyClicked()
        }

        Word {
            Layout.preferredWidth: 86
            visible: level.label !== ""
            text: level.label
            color: Look.soft
            font.pixelSize: 14
            font.weight: 500
        }

        Meter {
            Layout.fillWidth: true
            value: level.muted ? 0 : level.value
            tint: level.tint
            onMoved: value => level.moved(value)
        }

        Fig {
            Layout.preferredWidth: 34
            horizontalAlignment: Text.AlignRight
            text: level.muted ? "off" : root.percent(level.value)
            color: level.muted ? Look.dim : Look.strong
        }
    }

    Item {
        id: stage

        readonly property real colX: root.drop.colX
        readonly property real headY: root.drop.barFoot + 24
        readonly property real busX: colX + 34
        readonly property real piecesX: busX - 6
        readonly property real piecesWidth: colX + root.colWidth - 22 - piecesX
        readonly property real listTop: clearPlate.y + (clearPlate.visible ? clearPlate.height + root.gap : 0)
        readonly property real room: height - 24 - listTop

        width: root.width / root.drop.k
        height: root.height / root.drop.k
        scale: root.drop.k
        transformOrigin: Item.TopLeft

        // the two wires the head hangs from, stretching as it falls
        Repeater {
            model: root.drop.hangers

            delegate: Wire {
                required property real modelData

                anchors.fill: parent
                visible: head.y - root.drop.barFoot > 6
                points: [[stage.colX + modelData, root.drop.barFoot + 1], [stage.colX + modelData, head.y + 2]]
            }
        }

        Item {
            id: back

            readonly property real full: stage.listTop + (root.groups.length > 0 ? list.height : empty.height) + 14 - y
            property real target: full

            x: stage.colX + 6
            // tucked under the head, so no seam shows between them
            y: stage.headY + root.headHeight - 1
            width: root.colWidth - 12
            height: target * root.backGrow
            visible: height > 2 * Look.cut + 2

            Behavior on target {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Shadow {
                anchors.fill: parent
            }

            Outline {
                id: backShape

                anchors.fill: parent
            }

            Edges {
                anchors.fill: parent
                shape: backShape
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }
        }

        // the bus: the wire colour all the way down, lit to the selected sender
        Item {
            id: busWire

            readonly property real from: stage.headY + root.headHeight
            readonly property real end: {
                if (root.groups.length === 0) return empty.y + 23;
                const last = groupRepeater.itemAt(groupRepeater.count - 1);
                const bottom = list.contentY + list.height;
                const tapAt = last ? Math.min(last.y + 15, bottom - 10) : 0;
                return list.y + tapAt - list.contentY;
            }
            readonly property real reach: (end - from) * root.bus
            readonly property bool more: list.contentHeight - list.contentY > list.height + 1
            property real lit: root.sel && root.selInView ? Math.max(0, Math.min(reach, root.selTapY - from)) : 0

            anchors.fill: parent

            Behavior on lit {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Wire {
                anchors.fill: parent
                visible: busWire.reach > 0
                points: [[stage.busX, busWire.from], [stage.busX, busWire.from + busWire.reach]]
            }

            Wire {
                anchors.fill: parent
                visible: busWire.more && root.bus >= 1
                dashed: true
                points: [[stage.busX, busWire.end + 8], [stage.busX, list.y + list.height + 10]]
            }

            Wire {
                anchors.fill: parent
                visible: busWire.lit > 1
                lit: true
                points: [[stage.busX, busWire.from], [stage.busX, busWire.from + busWire.lit]]
            }
        }

        // the head: a copy of the bell plate that widens and thins to a strip as it falls, lit while filtering
        Item {
            id: head

            x: root.lerp(Math.max(stage.colX, root.drop.plateLeft), stage.colX, root.fall)
            y: root.lerp(root.drop.clockTop, stage.headY, root.fall)
            width: root.lerp(Math.min(root.colWidth, root.drop.plateRight - root.drop.plateLeft), root.colWidth, root.fall)
            height: root.lerp(Look.tall, root.headHeight, root.fall)
            opacity: root.span(0, 0.1)

            Shadow {
                anchors.fill: parent
                deep: headShape.deep
            }

            Outline {
                id: headShape

                anchors.fill: parent
                deep: Math.min(Look.cut, height - Look.nick - 2)
                fill: Look.headFill
                stroke: root.host.query !== "" ? Look.accent : Look.hairline
            }

            Edges {
                anchors.fill: parent
                shape: headShape
                lit: root.host.query !== ""
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }
        }

        // the fixed pieces: toggles, levels, music, the day
        Column {
            id: pieces

            x: stage.piecesX
            y: busWire.from + root.gap
            width: stage.piecesWidth
            spacing: root.gap

            Hung {
                id: tiles

                width: parent.width
                height: grid.implicitHeight + 20
                tapY: 36
                at: pieces.y + y + tapY

                // labelled toggles: the glyph in the toggle's own colour, its seat ringed and washed in it when on, dashed when off
                Grid {
                    id: grid

                    readonly property real tileWidth: (tiles.width - root.tap - 20 - 2 * columnSpacing) / 3

                    x: 10
                    y: 10
                    columns: 3
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.controls.ids

                        delegate: Item {
                            id: tile

                            required property string modelData
                            readonly property bool on: root.controls.on(modelData)
                            readonly property color tint: root.tint(modelData)

                            width: grid.tileWidth
                            height: 52
                            enabled: root.controls.available(modelData)
                            opacity: enabled ? 1 : 0.45

                            Outline {
                                anchors.fill: parent
                                deep: 9
                                light: 3
                                fill: Look.seatFill
                                stroke: Look.slotStroke
                            }

                            Brackets {
                                anchors.fill: parent
                                deep: 9
                                arm: 6
                                shown: tileMouse.containsMouse
                            }

                            Item {
                                id: seat

                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 30

                                Outline {
                                    anchors.fill: parent
                                    deep: 8
                                    light: 2
                                    fill: tile.on ? Qt.alpha(tile.tint, 0.2) : "transparent"
                                    stroke: tile.on ? tile.tint : Look.line
                                    dashed: !tile.on
                                }

                                Glyph {
                                    anchors.centerIn: parent
                                    text: root.controls.glyph(tile.modelData)
                                    size: 17
                                    renderType: Text.QtRendering
                                    color: tile.tint
                                }
                            }

                            Column {
                                anchors {
                                    left: seat.right
                                    right: parent.right
                                    leftMargin: 8
                                    rightMargin: 6
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 1

                                Word {
                                    width: parent.width
                                    text: root.controls.title(tile.modelData)
                                    font.pixelSize: 14
                                    font.variableAxes: ({ wdth: root.compact ? 82 : 96 })
                                }

                                Text {
                                    width: parent.width
                                    text: root.controls.status(tile.modelData)
                                    color: tile.on ? Look.soft : Look.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: tileMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: event => event.button === Qt.RightButton ? root.controls.configure(tile.modelData) : root.controls.toggle(tile.modelData)
                            }
                        }
                    }
                }
            }

            Hung {
                id: levels

                width: parent.width
                height: levelColumn.implicitHeight + 16
                tapY: 26
                at: pieces.y + y + tapY

                ColumnLayout {
                    id: levelColumn

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        leftMargin: 10
                        rightMargin: 16
                        topMargin: 8
                    }
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Level {
                            Layout.fillWidth: true
                            glyph: root.controls.muted ? "󰝟" : "󰕾"
                            value: root.controls.volume
                            muted: root.controls.muted
                            tint: Base16.base0D
                            onMoved: value => root.controls.setVolume(value)
                            onKeyClicked: root.controls.toggleMute()
                        }

                        Key {
                            size: 36
                            enabled: root.controls.available("mic")
                            glyph: root.controls.glyph("mic")
                            ink: root.controls.on("mic") ? Theme.accMic : Look.dim
                            onClicked: root.controls.toggle("mic")
                        }

                        Key {
                            size: 36
                            visible: root.controls.streams.length > 0
                            glyph: root.mixerOpen ? "\u{F0143}" : "\u{F0140}"
                            on: root.mixerOpen
                            onClicked: root.mixerOpen = !root.mixerOpen
                        }
                    }

                    Level {
                        Layout.fillWidth: true
                        Layout.rightMargin: 88
                        visible: root.controls.hasBrightness
                        glyph: "󰃟"
                        value: root.controls.brightness
                        tint: Theme.sapphire
                        onMoved: value => root.controls.setBrightness(value)
                    }

                    Repeater {
                        model: root.mixerOpen ? root.controls.streams : []

                        delegate: Level {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.rightMargin: 88
                            glyph: modelData.audio.muted ? "󰝟" : "󰕾"
                            label: root.controls.streamName(modelData)
                            value: modelData.audio.volume
                            muted: modelData.audio.muted
                            tint: Theme.sky
                            onMoved: value => modelData.audio.volume = value
                            onKeyClicked: modelData.audio.muted = !modelData.audio.muted
                        }
                    }

                    Key {
                        Layout.alignment: Qt.AlignRight
                        Layout.rightMargin: 88
                        visible: root.mixerOpen
                        size: 30
                        label: "Open mixer"
                        onClicked: root.controls.openMixer()
                    }
                }
            }

            Hung {
                id: media

                width: parent.width
                height: 84
                visible: root.player !== null
                tapY: 42
                at: pieces.y + y + tapY

                Picture {
                    id: art

                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    height: 60
                    source: root.player?.trackArtUrl ?? ""
                }

                Column {
                    anchors {
                        left: art.right
                        leftMargin: 14
                        right: mediaKeys.left
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 3

                    Word {
                        width: parent.width
                        text: root.player?.trackTitle || "Unknown title"
                        font.pixelSize: 17
                    }

                    Word {
                        width: parent.width
                        text: root.player?.trackArtist ?? ""
                        color: Look.soft
                        font.pixelSize: 14
                        font.weight: 480
                    }

                    // the position as a wire, lit up to now
                    Item {
                        width: parent.width
                        height: 14

                        readonly property real done: root.controls.mediaLength > 0 ? Math.min(1, root.controls.mediaPosition / root.controls.mediaLength) : 0
                        readonly property real run: width - times.width - 10

                        Wire {
                            anchors.fill: parent
                            points: [[0, 7], [parent.run, 7]]
                        }

                        Rectangle {
                            y: 6
                            width: parent.run * parent.done
                            height: 2.5
                            color: Look.accent
                        }

                        Fig {
                            id: times

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.controls.mediaLength > 0 ? `${Duration.formatClock(root.controls.mediaPosition * 1000)} / ${Duration.formatClock(root.controls.mediaLength * 1000)}` : ""
                            color: Look.dim
                            font.pixelSize: 11
                        }
                    }
                }

                Row {
                    id: mediaKeys

                    anchors {
                        right: parent.right
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 4

                    Key {
                        glyph: "󰒮"
                        ink: Theme.accMedia
                        onClicked: root.player.previous()
                    }

                    Key {
                        glyph: root.controls.playing ? "󰏤" : "󰐊"
                        ink: Theme.accMedia
                        on: root.controls.playing
                        onClicked: root.player.togglePlaying()
                    }

                    Key {
                        glyph: "󰒭"
                        ink: Theme.accMedia
                        onClicked: root.player.next()
                    }
                }
            }

            // the month, or the to dos, beside the timer
            Hung {
                id: day

                property int offset: 0
                readonly property date today: clock.date
                readonly property int monthIndex: today.getFullYear() * 12 + today.getMonth() + offset
                readonly property int year: Math.floor(monthIndex / 12)
                readonly property int month: ((monthIndex % 12) + 12) % 12
                readonly property var cells: Duration.monthCells(year, month)
                readonly property real cell: root.compact ? 32 : 36
                readonly property int due: Todo.dueToday(Todos.items, Todos.today).length

                width: parent.width
                height: 34 + 30 + 22 + 6 * 24 + 12
                tapY: 20
                at: pieces.y + y + tapY

                SystemClock {
                    id: clock

                    precision: SystemClock.Hours
                }

                Small {
                    x: 14
                    y: 6
                    height: 26
                    text: root.todoOpen ? "TO DO" : `${root.compact ? "" : "CALENDAR · "}KW ${Duration.weekNumber(day.today.getFullYear(), day.today.getMonth(), day.today.getDate())}`
                }

                Key {
                    x: monthPane.x + monthPane.width - width
                    y: 5
                    size: 26
                    glyphSize: 15
                    glyph: root.todoOpen ? "\u{F00ED}" : "\u{F0756}"
                    label: root.todoOpen ? "Month" : day.due > 0 ? `To do  ${day.due}` : "To do"
                    on: root.todoOpen
                    onClicked: {
                        root.todoOpen = !root.todoOpen;
                        if (root.todoOpen) todoField.forceActiveFocus();
                        else root.host.focusKeys();
                    }
                }

                Item {
                    id: monthPane

                    x: 14
                    y: 34
                    width: 7 * day.cell
                    height: parent.height - 46
                    visible: !root.todoOpen

                    Key {
                        size: 28
                        glyph: "\u{F0141}"
                        onClicked: day.offset -= 1
                    }

                    Word {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 28
                        text: `${root.locale.monthName(day.month)} ${day.year}`
                        font.pixelSize: 15

                        MouseArea {
                            anchors.fill: parent
                            onClicked: day.offset = 0
                        }
                    }

                    Key {
                        anchors.right: parent.right
                        size: 28
                        glyph: "\u{F0142}"
                        onClicked: day.offset += 1
                    }

                    Grid {
                        y: 30
                        columns: 7

                        Repeater {
                            model: [1, 2, 3, 4, 5, 6, 0].map(d => root.locale.dayName(d, Locale.ShortFormat).replace(".", "").slice(0, 2).toUpperCase())

                            delegate: Small {
                                required property string modelData

                                width: day.cell
                                height: 22
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                font.letterSpacing: 1
                            }
                        }

                        Repeater {
                            model: day.cells

                            delegate: Item {
                                id: slot

                                required property var modelData
                                required property int index
                                readonly property bool today: modelData !== null && modelData === day.today.getDate() && day.offset === 0
                                readonly property string iso: modelData !== null ? Todo.isoDate(day.year, day.month, modelData) : ""
                                readonly property string mark: Todos.marks[iso] ?? ""

                                width: day.cell
                                height: 24

                                Outline {
                                    anchors.centerIn: parent
                                    width: day.cell - 4
                                    height: 22
                                    visible: slot.today
                                    deep: 6
                                    light: 2
                                    fill: Look.accent
                                    stroke: Look.accent
                                }

                                Brackets {
                                    anchors.centerIn: parent
                                    width: day.cell - 4
                                    height: 22
                                    deep: 6
                                    arm: 4
                                    shown: slotMouse.containsMouse && slot.modelData !== null && !slot.today
                                }

                                Fig {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    text: slot.modelData ?? ""
                                    font.pixelSize: 13
                                    font.weight: slot.today ? 700 : 500
                                    color: slot.today ? Theme.onAccent : slot.index % 7 >= 5 ? Look.soft : Look.strong
                                }

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    visible: slot.mark !== ""
                                    width: 4
                                    height: 4
                                    color: slot.mark === "overdue" ? Theme.stCritical : slot.today ? Theme.onAccent : Look.accent
                                }

                                // a day click starts a to do for it
                                MouseArea {
                                    id: slotMouse

                                    anchors.fill: parent
                                    enabled: slot.modelData !== null
                                    hoverEnabled: true
                                    onClicked: {
                                        todoField.due = slot.iso;
                                        root.todoOpen = true;
                                        todoField.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // to dos: a field to add one, then as many open ones as the month's room holds
                ColumnLayout {
                    x: monthPane.x
                    y: monthPane.y
                    width: monthPane.width
                    visible: root.todoOpen
                    spacing: 4

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 32

                        Outline {
                            anchors.fill: parent
                            deep: 8
                            light: 3
                            fill: Look.seatFill
                            stroke: todoField.activeFocus ? Look.accent : Look.slotStroke
                        }

                        TextInput {
                            id: todoField

                            property string due: ""

                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: dueTag.width + 18
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Look.strong
                            font.family: "Archivo"
                            font.pixelSize: 15
                            maximumLength: 200
                            clip: true
                            Keys.onReturnPressed: {
                                if (text.trim() === "") return;
                                Todos.add(text.trim(), due);
                                text = "";
                                due = "";
                            }
                            Keys.onEscapePressed: root.host.focusKeys()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: parent.text === ""
                                text: "New to do"
                                color: Look.dim
                                font: parent.font
                            }
                        }

                        Tag {
                            id: dueTag

                            anchors {
                                right: parent.right
                                rightMargin: 8
                                verticalCenter: parent.verticalCenter
                            }
                            visible: todoField.due !== ""
                            text: Todo.dueLabel(todoField.due, Todos.today)
                        }
                    }

                    Repeater {
                        model: Todos.sorted.slice(0, Math.floor((monthPane.height - 36) / 30))

                        delegate: RowLayout {
                            id: task

                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            spacing: 8

                            Key {
                                size: 26
                                glyph: task.modelData.done ? "\u{F0132}" : "\u{F0131}"
                                ink: task.modelData.done ? Look.dim : Look.accent
                                onClicked: Todos.toggle(task.modelData.id)
                            }

                            Word {
                                Layout.fillWidth: true
                                text: task.modelData.text
                                font.pixelSize: 14
                                font.weight: 500
                                font.strikeout: task.modelData.done
                                color: task.modelData.done ? Look.dim : Look.strong
                            }

                            Tag {
                                visible: !!task.modelData.due
                                text: Todo.dueLabel(task.modelData.due, Todos.today)
                                ink: task.modelData.due < Todos.today && !task.modelData.done ? Theme.matchOnDark : Look.soft
                            }

                            Key {
                                size: 26
                                glyph: "\u{F0156}"
                                glyphSize: 13
                                onClicked: Todos.remove(task.modelData.id)
                            }
                        }
                    }
                }

                Rectangle {
                    x: monthPane.x + monthPane.width + 12
                    y: 40
                    width: 2
                    height: parent.height - 56
                    color: Look.slotStroke
                }

                // the countdown: its time, a meter running down, presets and the keys
                Item {
                    id: timer

                    readonly property bool idle: ShellTimer.phase === "idle"

                    x: monthPane.x + monthPane.width + 28
                    y: 6
                    width: parent.width - x - 24
                    height: parent.height - 18

                    Small {
                        height: 26
                        text: "TIMER"
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 4

                        Key {
                            size: 26
                            glyphSize: 15
                            glyph: "\u{F040A}"
                            ink: Look.accent
                            enabled: ShellTimer.phase !== "running" && ShellTimer.remainingMs > 0
                            onClicked: ShellTimer.start()
                        }

                        Key {
                            size: 26
                            glyphSize: 15
                            glyph: "\u{F03E4}"
                            ink: Look.accent
                            enabled: ShellTimer.phase === "running"
                            onClicked: ShellTimer.pause()
                        }

                        Key {
                            size: 26
                            glyphSize: 15
                            glyph: "\u{F04DB}"
                            ink: Look.soft
                            enabled: !timer.idle
                            onClicked: ShellTimer.stop()
                        }
                    }

                    Fig {
                        y: 34
                        text: Duration.formatClock(ShellTimer.remainingMs)
                        font.pixelSize: 32
                        font.weight: 700
                        color: ShellTimer.phase === "running" ? Look.accent
                            : ShellTimer.phase === "paused" ? Theme.stWarning
                            : ShellTimer.remainingMs > 0 ? Look.strong
                            : Look.dim
                    }

                    Meter {
                        y: 80
                        width: parent.width
                        enabled: false
                        value: ShellTimer.durationMs > 0 ? ShellTimer.remainingMs / ShellTimer.durationMs : 0
                        tint: ShellTimer.phase === "paused" ? Theme.stWarning : Look.accent
                    }

                    Grid {
                        id: presets

                        readonly property real keyWidth: (timer.width - 2 * columnSpacing) / 3

                        y: 122
                        columns: 3
                        spacing: 6

                        Repeater {
                            model: [1, 5, 10, 15, 30, 60]

                            delegate: Key {
                                required property int modelData

                                width: presets.keyWidth
                                size: 30
                                label: modelData < 60 ? `${modelData}m` : "1h"
                                enabled: timer.idle
                                on: ShellTimer.durationMs === modelData * 60000
                                onClicked: ShellTimer.select(modelData * 60000)
                            }
                        }
                    }
                }
            }
        }

        // a small plate over the notifications: the filter as typed, and what clear acts on, all or what it found
        Hung {
            id: clearPlate

            x: stage.piecesX
            y: pieces.y + pieces.height + root.gap
            width: stage.piecesWidth
            height: 38
            visible: root.host.entries.length > 0 || root.host.query !== ""
            tapY: 19
            at: y + tapY

            Row {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Word {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.host.query !== ""
                    width: Math.min(implicitWidth, clearPlate.width - root.tap - 300)
                    text: `\u{F0349} ${root.host.query}▏`
                    color: Look.accent
                    font.pixelSize: 15
                    font.weight: 600
                    elide: Text.ElideLeft
                }

                Small {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.host.query === "" ? `${root.host.entries.length} BELOW` : `${root.host.entries.length} FOUND`
                }
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: 16
                    verticalCenter: parent.verticalCenter
                }
                spacing: 10

                Small {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⇧DEL"
                    font.letterSpacing: 0.5
                }

                Key {
                    size: 28
                    enabled: root.host.entries.length > 0
                    label: root.host.query === "" ? "Clear all" : "Clear found"
                    onClicked: root.host.clear()
                }
            }
        }

        Hung {
            id: empty

            x: stage.piecesX
            y: stage.listTop
            width: stage.piecesWidth
            height: 46
            visible: root.groups.length === 0
            at: y + tapY

            Word {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                text: root.host.query === "" ? "No notifications" : "Nothing matches"
                color: Look.dim
                font.weight: 480
            }
        }

        // one plate per sender, hanging on the bus
        Flickable {
            id: list

            function reveal(top, bottom) {
                contentY = Math.max(0, Math.min(top - 8, Math.max(contentY, bottom + 8 - height)));
            }

            x: stage.piecesX
            y: stage.listTop
            width: stage.piecesWidth
            height: Math.max(0, Math.min(contentHeight, stage.room))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: groupColumn.implicitHeight

            Column {
                id: groupColumn

                width: parent.width
                spacing: root.gap

                Repeater {
                    id: groupRepeater

                    model: ScriptModel {
                        values: root.groups
                        objectProp: "key"
                    }

                    delegate: Hung {
                        id: group

                        required property var modelData
                        readonly property bool critical: modelData.level === "critical"
                        readonly property bool low: modelData.level === "low"
                        readonly property bool holds: modelData.entries.some(e => e.key === root.sel?.key)

                        width: groupColumn.width
                        height: 32 + rows.implicitHeight + 8
                        tapY: 16
                        at: list.y + y - list.contentY + tapY
                        stroke: critical ? Look.critical : Look.slotStroke
                        tapColor: holds ? Look.accent : critical ? Look.critical : Look.line

                        Binding {
                            when: group.holds
                            target: root
                            property: "selTapY"
                            // the row losing the selection must not put back its own value after the new one set it
                            restoreMode: Binding.RestoreNone
                            value: group.at
                        }

                        // the sender: icon, name, the newest's age and a key to clear them all
                        RowLayout {
                            x: 14
                            y: 4
                            width: parent.width - 24
                            height: 26
                            spacing: 8

                            IconImage {
                                implicitSize: 18
                                source: Notifs.iconOf(group.modelData.newest) || Notifs.imageOf(group.modelData.newest)
                            }

                            Small {
                                text: group.modelData.name.toUpperCase()
                                color: group.critical ? Look.critical : Look.soft
                            }

                            Small {
                                visible: group.critical || group.low
                                text: group.critical ? "· CRITICAL" : "· QUIET"
                                color: group.critical ? Look.critical : Look.dim
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Small {
                                text: Notifs.ageOf(group.modelData.newest)
                                font.letterSpacing: 0.5
                            }

                            Key {
                                size: 24
                                glyph: "\u{F0156}"
                                glyphSize: 13
                                onClicked: {
                                    for (const entry of group.modelData.entries) root.host.dismiss(entry);
                                }
                            }
                        }

                        Column {
                            id: rows

                            x: 6
                            y: 32
                            width: parent.width - 14

                            Repeater {
                                model: ScriptModel {
                                    values: group.modelData.entries
                                    objectProp: "key"
                                }

                                delegate: Item {
                                    id: row

                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: root.sel?.key === modelData.key
                                    readonly property int more: modelData.items.length - 1
                                    readonly property real center: list.y + group.y + rows.y + y + height / 2 - list.contentY

                                    width: rows.width
                                    height: group.low ? 30 : 52

                                    onSelChanged: if (sel) list.reveal(group.y + rows.y + y, group.y + rows.y + y + height)

                                    Binding {
                                        when: row.sel
                                        target: root
                                        property: "selY"
                                        restoreMode: Binding.RestoreNone
                                        value: row.center
                                    }

                                    Binding {
                                        when: row.sel
                                        target: root
                                        property: "selInView"
                                        restoreMode: Binding.RestoreNone
                                        value: row.center > list.y + 4 && row.center < list.y + list.height - 4
                                    }

                                    // hover only marks the row; the selection follows clicks and keys
                                    MouseArea {
                                        id: rowMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: event => {
                                            if (event.button === Qt.MiddleButton) root.host.dismiss(row.modelData);
                                            else if (row.sel) root.host.run(row.modelData);
                                            else root.host.select(row.modelData);
                                            root.host.focusKeys();
                                        }
                                    }

                                    Outline {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        deep: 9
                                        light: 3
                                        visible: row.sel || rowMouse.containsMouse
                                        fill: row.sel ? Look.selFill : Qt.alpha(Look.line, 0.08)
                                        stroke: row.sel ? Look.accent : Look.slotStroke
                                    }

                                    Rectangle {
                                        x: 10
                                        width: parent.width - 20
                                        height: 1
                                        visible: row.index > 0 && !row.sel && !rowMouse.containsMouse
                                        color: Look.slotStroke
                                    }

                                    Brackets {
                                        anchors.fill: parent
                                        anchors.margins: -2
                                        deep: 10
                                        arm: 5
                                        shown: row.sel
                                    }

                                    // low: one line; otherwise the summary over the newest body
                                    Column {
                                        anchors {
                                            left: parent.left
                                            leftMargin: 12
                                            right: parent.right
                                            rightMargin: 12
                                            verticalCenter: parent.verticalCenter
                                        }
                                        spacing: 1

                                        RowLayout {
                                            width: parent.width
                                            spacing: 8

                                            Word {
                                                Layout.maximumWidth: group.low ? parent.width * 0.45 : parent.width - 60
                                                text: row.modelData.newest.summary
                                                font.pixelSize: group.low ? 14 : 16
                                                font.weight: group.low ? 500 : 620
                                                color: group.low ? Look.soft : Look.strong
                                            }

                                            Tag {
                                                visible: row.more > 0
                                                text: `×${row.more + 1}`
                                                ink: Look.accent
                                            }

                                            Body {
                                                Layout.fillWidth: true
                                                visible: group.low
                                                text: (row.modelData.newest.body ?? "").replace(/\s+/g, " ")
                                                textFormat: Text.PlainText
                                                maximumLineCount: 1
                                                wrapMode: Text.NoWrap
                                                color: Look.dim
                                            }

                                            Item {
                                                Layout.fillWidth: !group.low
                                            }
                                        }

                                        Body {
                                            width: parent.width
                                            visible: !group.low
                                            text: Notify.sanitizeBody(row.modelData.newest.body ?? "")
                                            maximumLineCount: 1
                                            wrapMode: Text.NoWrap
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // the selected notification in full, wired off the bus at its row
        Item {
            id: detail

            readonly property var n: root.sel?.newest ?? null
            readonly property bool critical: root.sel?.level === "critical"
            readonly property real wantY: root.selY - 34
            property real shownY: wantY

            x: stage.colX - 36 - width + (root.detailShown ? 0 : 24)
            y: Math.max(stage.headY, Math.min(stage.height - 24 - height, shownY))
            width: root.detailWidth
            height: detailColumn.implicitHeight + 30
            opacity: root.detailShown ? 1 : 0
            visible: opacity > 0

            onWantYChanged: shownY = wantY

            Behavior on shownY {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }

            Behavior on x {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Shadow {
                anchors.fill: parent
            }

            Outline {
                id: detailShape

                anchors.fill: parent
                stroke: detail.critical ? Look.critical : Look.accent
            }

            Edges {
                anchors.fill: parent
                shape: detailShape
                lit: true
                color: detail.critical ? Look.critical : Look.accent
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }

            ColumnLayout {
                id: detailColumn

                x: 18
                y: 16
                width: parent.width - 36
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    IconImage {
                        implicitSize: 20
                        visible: source != ""
                        source: Notifs.iconOf(detail.n) || Notifs.imageOf(detail.n)
                    }

                    Small {
                        Layout.fillWidth: true
                        text: `${(detail.n?.appName ?? "").toUpperCase()} · ${Notifs.ageOf(detail.n).toUpperCase()}`
                        elide: Text.ElideRight
                    }

                    Tag {
                        visible: detail.critical
                        text: "CRITICAL"
                        ink: Theme.onAccent
                        fill: Look.critical
                        stroke: Look.critical
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Picture {
                        readonly property string image: Notifs.imageOf(detail.n)

                        Layout.preferredWidth: 64
                        Layout.preferredHeight: 64
                        Layout.alignment: Qt.AlignTop
                        visible: image !== ""
                        source: image
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Word {
                            Layout.fillWidth: true
                            text: detail.n?.summary ?? ""
                            font.pixelSize: 21
                            font.weight: 650
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }

                        Body {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: Notify.sanitizeBody(detail.n?.body ?? "")
                            font.pixelSize: 15
                            maximumLineCount: 12
                        }
                    }
                }

                // the rest of a merged sender, newest first
                Repeater {
                    model: (root.sel?.items ?? []).slice(1, 5)

                    delegate: RowLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        spacing: 10

                        Small {
                            Layout.preferredWidth: 84
                            Layout.alignment: Qt.AlignTop
                            text: Notifs.ageOf(modelData).toUpperCase()
                            font.letterSpacing: 0.5
                        }

                        Body {
                            Layout.fillWidth: true
                            text: Notify.sanitizeBody(modelData.body ?? "")
                            maximumLineCount: 2
                            color: Look.dim
                        }
                    }
                }

                // the sender's buttons, numbered for the keys, then dismiss
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 6

                    Repeater {
                        model: Notifs.buttonsOf(detail.n)

                        delegate: Key {
                            required property var modelData
                            required property int index

                            size: 32
                            label: `${index + 1}  ${modelData.text}`
                            onClicked: root.host.run(root.sel, modelData)
                        }
                    }

                    Key {
                        size: 32
                        label: "\u{F0311}  Dismiss"
                        onClicked: root.host.dismiss(root.sel)
                    }
                }
            }
        }

        Wire {
            anchors.fill: parent
            visible: detail.visible
            opacity: detail.opacity
            lit: true
            color: detail.critical ? Look.critical : Look.accent
            points: [[stage.busX, root.selY], [detail.x + detail.width + 2, root.selY]]
        }
    }
}
