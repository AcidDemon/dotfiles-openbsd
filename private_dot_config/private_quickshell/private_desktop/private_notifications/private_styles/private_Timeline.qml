import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../Duration.js" as Duration
import "timeline"
import "timeline/River.js" as River

// A sheet at the right edge around a vertical time ruler. What comes next stands above the line
// that marks now, what happened below it at the time it arrived.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property var g: River.metrics(host.screen?.width ?? 1920)
    readonly property real sheetTop: Theme.railMarginTop + Theme.railHeight + 8
    readonly property real maxHeight: height - sheetTop - 10
    readonly property real radius: 22
    readonly property int closeDuration: 230
    readonly property bool keepSelection: picked === ""
    property Region blurRegion: widen > 0.5 ? glassRegion : null

    readonly property var weekdays: [0, 1, 2, 3, 4, 5, 6].map(day => Qt.locale("de_DE").dayName(day, Locale.ShortFormat).replace(".", ""))
    readonly property var pastRows: River.past(host.entries, Notifs.arrivals, Notifs.now)
    readonly property var futureRows: River.future(Todos.sorted, Todos.today, todo => horizon || ticked.includes(todo.id))
    readonly property bool typing: almanac.typing || countdown.typing
    readonly property bool timerShown: horizon || ShellTimer.phase !== "idle"
    // what the arrow keys walk, from top to bottom
    readonly property var futureKeys: host.query !== "" ? []
        : futureRows.filter(row => row.kind === "todo").map(row => row.key).concat(ShellTimer.phase !== "idle" ? ["timer"] : [])
    readonly property var pastKeys: pastRows.filter(row => row.kind === "entry").map(row => row.key)

    // the calendar, the to-do field and the timer keys are out; the past folds to single lines
    property bool horizon: false
    property bool mixerOpen: false
    // the selected to-do or "timer"; notifications are selected in the host
    property string picked: ""
    // ticked off since the panel opened: these stay, struck through
    property var ticked: []

    // the opening: a line drops from the bar, the sheet widens out of it, the clock slides out last
    property real drop: 0
    property real widen: 0
    property real poke: 0
    // parts change their height smoothly only once the sheet stands
    property bool settled: false

    function pick(key) {
        if (futureKeys.includes(key)) {
            picked = key;
            host.select(null);
        } else {
            picked = "";
            host.select(host.entries.find(entry => entry.key === key) ?? null);
        }
    }

    function step(delta) {
        const order = futureKeys.concat(pastKeys);
        if (order.length === 0) return;
        const at = order.indexOf(picked !== "" ? picked : host.currentEntry?.key);
        const next = at < 0 ? (delta > 0 ? 0 : order.length - 1) : at + delta;
        pick(order[Math.max(0, Math.min(order.length - 1, next))]);
    }

    // the selection moves on in the order shown here, which is not the host's
    function dismiss(entry) {
        if (entry.key === host.currentEntry?.key) {
            const at = pastKeys.indexOf(entry.key);
            pick(pastKeys[at + 1] ?? pastKeys[at - 1] ?? "");
        }
        host.dismiss(entry);
    }

    function tick(id) {
        ticked = ticked.concat(id);
        Todos.toggle(id);
    }

    function runPicked() {
        if (picked === "timer") countdown.toggle();
        else tick(Number(picked.slice(5)));
    }

    function removePicked() {
        const at = futureKeys.indexOf(picked);
        const key = picked;
        pick(futureKeys[at - 1] ?? futureKeys[at + 1] ?? "");
        if (key === "timer") ShellTimer.stop();
        else Todos.remove(Number(key.slice(5)));
    }

    // clear of the fades at a scrolling list's ends; height is what the list will have
    function reveal(view, height, item) {
        // the rows have no places yet, and the list opens at its top anyway
        if (!settled) return;
        const fade = 30;
        const y = Math.max(Math.min(view.contentY, item.y - fade), item.y + item.height + fade - height);
        view.contentY = Math.max(0, Math.min(y, view.contentHeight - height));
    }

    function want(tool) {
        if (host.query !== "") host.setQuery("");
        horizon = true;
        if (tool === "todo") almanac.focusInput();
        else if (tool === "timer") countdown.focusInput();
    }

    function fold() {
        horizon = false;
        host.focusKeys();
    }

    function keyPressed(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) step(1);
        else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) step(-1);
        else if (event.key === Qt.Key_Tab) want("todo");
        else if (event.key === Qt.Key_Escape && horizon) fold();
        else if (event.key === Qt.Key_Delete && !(event.modifiers & Qt.ShiftModifier) && host.currentEntry) dismiss(host.currentEntry);
        // without an action Enter dismisses too
        else if ([Qt.Key_Return, Qt.Key_Enter].includes(event.key) && host.currentEntry?.items.length === 1 && !host.enterAction(host.currentEntry)) dismiss(host.currentEntry);
        else if (picked === "") return false;
        else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) runPicked();
        else if (event.key === Qt.Key_Delete && !(event.modifiers & Qt.ShiftModifier)) removePicked();
        else return false;
        return true;
    }

    // what the keys do right now, for the footer
    function hints() {
        if (typing) return [["↵", countdown.typing ? "start" : "add"], ["Tab", "next"], ["Esc", "fold"]];
        const list = futureKeys.length + pastKeys.length > 1 ? [["↑↓", ""]] : [];
        if (picked !== "") list.push(["↵", enterLabel()], ["Del", picked === "timer" ? "stop" : "remove"]);
        else if (host.currentEntry) list.push(...(host.enterAction(host.currentEntry) ? [["↵", enterLabel()]] : []), ["Del", "dismiss"]);
        if (!horizon) list.push(["Tab", "plan"]);
        if (horizon || (picked === "" && !host.currentEntry)) list.push(["Esc", horizon ? "fold" : host.query !== "" ? "clear" : "close"]);
        return list;
    }

    function enterLabel() {
        if (picked === "timer") return ShellTimer.phase === "paused" ? "resume" : "pause";
        if (picked !== "") return futureRows.find(row => row.key === picked)?.todo.done ? "undo" : "done";
        const action = host.enterAction(host.currentEntry);
        return action.identifier === "default" ? "open" : action.text;
    }

    Component.onCompleted: {
        host.select(host.entries.find(entry => entry.key === pastKeys[0]) ?? null);
        openAnim.start();
    }

    // the timer rang, or the to-do is gone
    onFutureKeysChanged: if (picked !== "" && !futureKeys.includes(picked)) pick(pastKeys[0] ?? "")
    onPickedChanged: {
        const item = futureRepeater.itemAt(futureRows.findIndex(row => row.key === picked));
        if (item) reveal(future, futurePart.full, item);
    }

    Connections {
        target: root.host

        function onClosingChanged() {
            openAnim.stop();
            closeAnim.stop();
            if (root.host.closing) closeAnim.start();
            else openAnim.start();
        }

        function onQueryChanged() {
            if (root.host.query === "") return;
            root.picked = "";
            root.horizon = false;
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    ParallelAnimation {
        id: openAnim

        onFinished: root.settled = true

        NumberAnimation { target: root; property: "drop"; to: 1; duration: 140; easing.type: Easing.OutQuint }

        SequentialAnimation {
            PauseAnimation { duration: 90 }
            NumberAnimation { target: root; property: "widen"; to: 1; duration: 280; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 250 }
            NumberAnimation { target: root; property: "poke"; to: 1; duration: 180; easing.type: Easing.OutQuint }
        }
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation { target: root; property: "poke"; to: 0; duration: 70; easing.type: Easing.InCubic }

        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation { target: root; property: "widen"; to: 0; duration: 140; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: root; property: "drop"; to: 0; duration: 70; easing.type: Easing.InCubic }
        }
    }

    Region {
        id: glassRegion

        x: root.width - width
        y: root.sheetTop
        width: Math.round(glass.width)
        height: Math.round(sheet.height)
        topLeftRadius: root.radius
        bottomLeftRadius: root.radius
    }

    // a part of the sheet that glides to its new height
    component Part: Item {
        property real full: 0

        width: root.g.sheet
        height: full
        clip: height !== full || full === 0

        Behavior on height {
            enabled: root.settled
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutQuint }
        }
    }

    // fades the list out where more follows, and shows where it stands
    component ScrollMarks: Item {
        id: marks

        required property Flickable view

        anchors.fill: parent
        visible: view.interactive

        Rectangle {
            width: parent.width
            height: 30
            opacity: marks.view.atYBeginning ? 0 : 1
            gradient: Gradient {
                GradientStop { position: 0; color: Base16.base01 }
                GradientStop { position: 1; color: Qt.alpha(Base16.base01, 0) }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }
        }

        Rectangle {
            y: parent.height - height
            width: parent.width
            height: 30
            opacity: marks.view.atYEnd ? 0 : 1
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Base16.base01, 0) }
                GradientStop { position: 1; color: Base16.base01 }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }
        }

        Rectangle {
            x: root.g.sheet - 5
            y: (marks.view.height - height) * (marks.view.contentY / Math.max(1, marks.view.contentHeight - marks.view.height))
            width: 3
            height: Math.max(24, marks.view.height * marks.view.height / Math.max(1, marks.view.contentHeight))
            radius: 1.5
            color: Theme.fg
            opacity: marks.view.moving ? 0.6 : 0.3
        }
    }

    component Tile: Rectangle {
        id: tile

        required property string modelData
        readonly property bool on: root.controls.on(modelData)
        readonly property color ink: on ? Theme.onAccent : Theme.fg
        readonly property color base: on ? Theme.accClock : Base16.base00

        height: 72
        radius: 12
        enabled: root.controls.available(modelData)
        opacity: enabled ? 1 : 0.45
        color: tileMouse.pressed ? Qt.tint(base, Qt.alpha(ink, 0.18)) : tileMouse.containsMouse ? Qt.tint(base, Qt.alpha(ink, 0.08)) : base
        border.width: on ? 0 : 1
        border.color: Theme.light ? Base16.base02 : Qt.alpha(Base16.base03, 0.7)

        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            text: root.controls.glyph(tile.modelData)
            size: 21
            color: tile.ink
        }

        Head {
            y: 33
            width: parent.width
            leftPadding: 4
            rightPadding: 4
            horizontalAlignment: Text.AlignHCenter
            // the long name does not fit a key this small
            text: tile.modelData === "dnd" ? "DND" : root.controls.title(tile.modelData)
            font.pixelSize: root.g.body
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
            stretch: 78
            color: tile.ink
        }

        Head {
            y: 51
            width: parent.width
            leftPadding: 5
            rightPadding: 5
            horizontalAlignment: Text.AlignHCenter
            text: root.controls.status(tile.modelData)
            font.pixelSize: root.g.label
            stretch: 78
            weight: 440
            color: tile.on ? Qt.tint(Theme.accClock, Qt.alpha(Theme.onAccent, 0.8)) : Base16.subtext0
        }

        MouseArea {
            id: tileMouse

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) root.controls.configure(tile.modelData);
                else root.controls.toggle(tile.modelData);
            }
        }
    }

    component Hint: Row {
        id: hint

        property string key: ""
        property string label: ""

        spacing: 6

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: cap.implicitWidth + 12
            height: 22
            radius: 5
            color: Base16.base01
            border.width: 1
            border.color: Base16.base03

            Txt {
                id: cap

                anchors.centerIn: parent
                text: hint.key
                font.pixelSize: 13
            }
        }

        Txt {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            width: Math.min(implicitWidth, 70)
            text: hint.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 13
            font.weight: Font.Normal
            color: Base16.subtext0
        }
    }

    Rectangle {
        x: parent.width - root.g.edge - root.g.spine / 2 - 1
        y: Theme.railMarginTop + Theme.railHeight
        width: 2
        height: root.drop * (root.widen < 1 ? root.sheetTop - y + sheet.height : root.sheetTop - y)
        color: root.widen < 1 ? Theme.accClock : Theme.overlay0
    }

    Item {
        id: sheet

        x: parent.width - width
        y: root.sheetTop
        width: root.g.sheet
        height: parts.height

        RectangularShadow {
            anchors.fill: glass
            visible: root.widen > 0
            topLeftRadius: root.radius
            bottomLeftRadius: root.radius
            offset.y: 8
            blur: 30
            color: Qt.alpha(Theme.light ? Theme.fg : "black", Theme.light ? 0.2 : 0.35)
        }

        Rectangle {
            id: glass

            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            visible: root.widen > 0
            width: root.g.sheet * root.widen
            topLeftRadius: root.radius
            bottomLeftRadius: root.radius
            color: Qt.alpha(Base16.base01, Theme.light ? 0.92 : 0.9)
        }

        MouseArea {
            anchors.fill: glass
            hoverEnabled: true
            // outside the rounded corners a click still closes
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const dx = Math.max(0, root.radius - point.x);
                    const dy = Math.max(0, root.radius - point.y, point.y - glass.height + root.radius);
                    return point.x >= 0 && point.y >= 0 && point.x < glass.width && point.y < glass.height && dx * dx + dy * dy <= root.radius * root.radius;
                }
            }
            onClicked: root.host.focusKeys()
            onWheel: {}
        }

        Item {
            anchors.fill: glass
            visible: root.widen > 0
            clip: root.widen < 1

            Column {
                id: parts

                anchors.right: parent.right
                width: root.g.sheet

                Part {
                    id: switches

                    // the spine only passes the controls, so they may use the time column
                    readonly property real inner: root.g.sheet - root.g.pad - root.g.edge - root.g.spine - 4

                    full: controlsColumn.implicitHeight + 16 + 6

                    Rectangle {
                        x: root.g.sheet - root.g.edge - root.g.spine / 2 - 1
                        width: 2
                        height: parent.height
                        color: Theme.overlay0
                        opacity: 0.5
                    }

                    Column {
                        id: controlsColumn

                        x: root.g.pad
                        y: 16
                        width: switches.inner
                        spacing: 4

                        Row {
                            spacing: 6
                            bottomPadding: 6

                            Repeater {
                                model: root.controls.ids

                                delegate: Tile {
                                    width: (switches.inner - 5 * 6) / 6
                                }
                            }
                        }

                        Level {
                            width: switches.inner
                            visible: root.controls.hasBrightness
                            size: root.g.label
                            glyph: "\u{F00DF}"
                            value: root.controls.brightness
                            onMoved: value => root.controls.setBrightness(value)
                        }

                        Item {
                            width: switches.inner
                            height: 34

                            Level {
                                width: parent.width - volumeKeys.width - 12
                                enabled: root.controls.hasVolume
                                opacity: enabled ? 1 : 0.4
                                size: root.g.label
                                glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
                                muted: root.controls.muted
                                value: root.controls.volume
                                onMoved: value => root.controls.setVolume(value)
                                onGlyphClicked: root.controls.toggleMute()
                            }

                            Row {
                                id: volumeKeys

                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 5

                                Btn {
                                    implicitWidth: 38
                                    enabled: root.controls.available("mic")
                                    accent: root.controls.on("mic")
                                    size: 15
                                    glyph: root.controls.glyph("mic")
                                    onClicked: root.controls.toggle("mic")
                                }

                                Btn {
                                    visible: root.controls.streams.length > 0
                                    primary: root.mixerOpen
                                    size: root.g.label
                                    text: `Mixer ${root.mixerOpen ? "\u{F0143}" : "\u{F0140}"}`
                                    onClicked: root.mixerOpen = !root.mixerOpen
                                }
                            }
                        }

                        Column {
                            width: switches.inner
                            visible: root.mixerOpen && root.controls.streams.length > 0

                            Repeater {
                                model: root.controls.streams

                                delegate: Level {
                                    required property var modelData

                                    width: switches.inner
                                    size: root.g.label
                                    glyph: modelData.audio.muted ? "\u{F075F}" : "\u{F057E}"
                                    label: root.controls.streamName(modelData)
                                    muted: modelData.audio.muted
                                    value: modelData.audio.volume
                                    onMoved: value => modelData.audio.volume = value
                                    onGlyphClicked: modelData.audio.muted = !modelData.audio.muted
                                }
                            }

                            Btn {
                                anchors.right: parent.right
                                size: root.g.label
                                text: "All devices"
                                onClicked: root.controls.openMixer()
                            }
                        }
                    }
                }

                Part {
                    full: almanac.full

                    Almanac {
                        id: almanac

                        width: parent.width
                        height: full
                        g: root.g
                        weekdays: root.weekdays
                        open: root.horizon
                        next: countdown.entry
                        onWanted: tool => root.want(tool)
                        onFolded: root.fold()
                    }
                }

                Part {
                    id: futurePart

                    // a long list scrolls here, so now stays in view
                    full: Math.min(futureColumn.height, root.height * (root.horizon ? 0.18 : 0.22))

                    Flickable {
                        id: future

                        // the end near now is what counts
                        function settle() {
                            contentY = Math.max(0, contentHeight - futurePart.full);
                        }

                        width: parent.width
                        height: futurePart.full
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        clip: interactive
                        contentHeight: futureColumn.height
                        onContentHeightChanged: settle()
                        onHeightChanged: settle()

                        Column {
                            id: futureColumn

                            width: root.g.sheet

                            Repeater {
                                id: futureRepeater

                                model: KeyedModel {
                                    items: root.futureRows
                                }

                                delegate: FutureRow {
                                    width: root.g.sheet
                                    g: root.g
                                    weekdays: root.weekdays
                                    selected: root.picked === modelData.key
                                    onToggled: root.tick(todo.id)
                                }
                            }
                        }
                    }

                    ScrollMarks {
                        view: future
                    }
                }

                Part {
                    full: root.timerShown ? countdown.implicitHeight : 0

                    Countdown {
                        id: countdown

                        width: parent.width
                        height: implicitHeight
                        visible: parent.height > 0
                        g: root.g
                        tools: root.horizon
                        next: almanac.entry
                        selected: root.picked === "timer"
                        onReleased: root.host.focusKeys()
                        onEscaped: root.fold()
                    }
                }

                // the dashed future runs on to the line
                Part {
                    full: 8

                    Ruler {
                        anchors.fill: parent
                        visible: ShellTimer.phase === "idle"
                        g: root.g
                        dashed: true
                    }
                }

                Rectangle {
                    id: now

                    readonly property var player: root.controls.player
                    readonly property real nodeY: height / 2

                    width: root.g.sheet
                    height: player ? 100 : 64
                    color: Qt.alpha(Theme.accClock, 0.13)

                    Behavior on height {
                        enabled: root.settled
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutQuint }
                    }

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Theme.accClock
                    }

                    Rectangle {
                        y: parent.height - 1
                        width: parent.width
                        height: 1
                        color: Qt.alpha(Theme.accClock, 0.4)
                    }

                    Rectangle {
                        x: root.g.sheet - root.g.edge - root.g.spine / 2 - 1
                        y: 2
                        width: 2
                        height: parent.height - 2
                        gradient: Gradient {
                            GradientStop { position: 0.45; color: Theme.accClock }
                            GradientStop { position: 0.55; color: Theme.overlay0 }
                        }
                    }

                    Rectangle {
                        x: root.g.sheet - root.g.edge - root.g.spine / 2 - 11
                        y: parent.nodeY - 11
                        width: 22
                        height: 22
                        radius: 11
                        color: Base16.base01
                        border.width: 3
                        border.color: Theme.accClock

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.accClock
                        }
                    }

                    Txt {
                        x: root.g.sheet - root.g.edge - root.g.spine - 4 - width
                        y: parent.nodeY - height / 2
                        text: "now"
                        font.pixelSize: root.g.label + 1
                        font.weight: Font.Bold
                        color: Theme.accClock
                    }

                    Head {
                        x: root.g.pad + 12
                        height: parent.height
                        visible: !now.player
                        text: Qt.locale("de_DE").toString(clock.date, "dddd, d. MMMM yyyy")
                        font.pixelSize: root.g.title + 1
                    }

                    RowLayout {
                        x: root.g.pad
                        y: 2
                        width: root.g.content
                        height: parent.height - 3
                        visible: now.player !== null
                        spacing: 14

                        ClippingRectangle {
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 72
                            radius: 9
                            color: Base16.base02

                            Glyph {
                                anchors.centerIn: parent
                                text: "\u{F075A}"
                                size: 30
                                color: Theme.fgDim
                            }

                            Image {
                                anchors.fill: parent
                                source: now.player?.trackArtUrl ?? ""
                                sourceSize.width: 144
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        Column {
                            id: track

                            Layout.fillWidth: true
                            spacing: 2

                            Head {
                                width: track.width
                                text: now.player?.trackTitle ?? ""
                                font.pixelSize: root.g.title + 1
                            }

                            Txt {
                                width: track.width
                                text: now.player?.trackArtist ?? ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: root.g.label
                                font.weight: Font.Normal
                                color: Base16.subtext0
                            }

                            Item {
                                width: track.width
                                height: 20
                                visible: root.controls.mediaLength > 0

                                Txt {
                                    id: played

                                    anchors.verticalCenter: parent.verticalCenter
                                    text: countdown.clock(root.controls.mediaPosition * 1000)
                                    font.pixelSize: 13
                                    font.weight: Font.Normal
                                    color: Base16.subtext0
                                }

                                Rectangle {
                                    anchors {
                                        left: played.right
                                        right: total.left
                                        leftMargin: 9
                                        rightMargin: 9
                                        verticalCenter: parent.verticalCenter
                                    }
                                    height: 4
                                    radius: 2
                                    color: Qt.alpha(Theme.fg, 0.16)

                                    Rectangle {
                                        width: parent.width * Math.min(1, root.controls.mediaPosition / Math.max(1, root.controls.mediaLength))
                                        height: parent.height
                                        radius: 2
                                        color: Theme.accClock
                                    }
                                }

                                Txt {
                                    id: total

                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: countdown.clock(root.controls.mediaLength * 1000)
                                    font.pixelSize: 13
                                    font.weight: Font.Normal
                                    color: Base16.subtext0
                                }
                            }
                        }

                        Row {
                            spacing: 5

                            Btn {
                                implicitHeight: 34
                                size: 17
                                glyph: "\u{F04AE}"
                                onClicked: now.player?.previous()
                            }

                            Btn {
                                implicitWidth: 42
                                implicitHeight: 34
                                size: 18
                                accent: true
                                glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                                onClicked: now.player?.togglePlaying()
                            }

                            Btn {
                                implicitHeight: 34
                                size: 17
                                glyph: "\u{F04AD}"
                                onClicked: now.player?.next()
                            }
                        }
                    }
                }

                Part {
                    id: find

                    full: root.host.query === "" ? 8 : 50

                    Ruler {
                        anchors.fill: parent
                        g: root.g
                        node: root.host.query === "" ? "" : "find"
                        nodeY: 28
                        ends: root.host.query !== "" && root.pastKeys.length === 0
                        label: root.host.query === "" ? "" : `${root.pastKeys.length} of ${Notifs.entries.length}`
                        tone: Theme.fg
                    }

                    Rectangle {
                        x: root.g.pad
                        y: 10
                        visible: root.host.query !== ""
                        width: root.g.content
                        height: 36
                        radius: 9
                        color: Base16.base01
                        border.width: 2
                        border.color: Theme.accClock

                        Txt {
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 44
                            }
                            text: `${root.host.query}▏`
                            textFormat: Text.PlainText
                            elide: Text.ElideLeft
                            font.pixelSize: root.g.title - 1
                        }

                        Btn {
                            anchors {
                                right: parent.right
                                rightMargin: 6
                                verticalCenter: parent.verticalCenter
                            }
                            implicitHeight: 24
                            size: 12
                            primary: true
                            glyph: "\u{F0156}"
                            onClicked: root.host.setQuery("")
                        }
                    }
                }

                Part {
                    id: pastPart

                    readonly property real room: root.maxHeight - foot.full - find.full - 8 - futurePart.full
                        - switches.full - almanac.full - (root.timerShown ? countdown.implicitHeight : 0) - (now.player ? 100 : 64)

                    full: Math.min(root.pastKeys.length > 0 ? pastColumn.height : quiet.height, room)

                    Flickable {
                        id: pastView

                        width: parent.width
                        height: pastPart.full
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        clip: interactive
                        contentHeight: pastColumn.height

                        NumberAnimation on contentY {
                            id: backToNow

                            running: false
                            to: 0
                            duration: Theme.animNormal
                            easing.type: Easing.OutQuint
                        }

                        Column {
                            id: pastColumn

                            width: root.g.sheet
                            move: root.settled ? glide : null

                            Transition {
                                id: glide

                                NumberAnimation { property: "y"; duration: Theme.animNormal; easing.type: Easing.OutQuint }
                            }

                            Repeater {
                                id: pastRepeater

                                model: KeyedModel {
                                    items: root.pastRows
                                }

                                delegate: PastRow {
                                    width: root.g.sheet
                                    g: root.g
                                    weekdays: root.weekdays
                                    last: index === pastRepeater.count - 1
                                    folded: root.horizon
                                    selected: entry !== null && !root.typing && root.host.currentEntry?.key === entry.key
                                    numbered: selected && root.host.query === ""
                                    onSelectedChanged: if (selected) root.reveal(pastView, pastPart.full, this)
                                    onActivated: action => Notifs.activate(entry.newest, action)
                                    onDismissed: root.dismiss(entry)
                                }
                            }
                        }
                    }

                    // nothing happened, or nothing matches
                    Item {
                        id: quiet

                        width: root.g.sheet
                        height: words.height + 22
                        visible: root.pastKeys.length === 0

                        Ruler {
                            anchors.fill: parent
                            visible: root.host.query === ""
                            g: root.g
                            node: "low"
                            nodeY: 20
                            ends: true
                        }

                        Column {
                            id: words

                            x: root.g.pad + 12
                            y: 8
                            width: root.g.content - 24
                            spacing: 6

                            Head {
                                text: root.host.query === "" ? "All clear" : "Nothing matches"
                                font.pixelSize: root.g.title + 1
                            }

                            Txt {
                                width: parent.width
                                visible: root.host.query === ""
                                text: Notifs.dnd ? "Do Not Disturb is on. Notifications collect here without popups, critical ones still pop up."
                                    : "Notifications appear here at the time they arrive."
                                wrapMode: Text.Wrap
                                font.pixelSize: root.g.body
                                font.weight: Font.Normal
                                color: Base16.subtext0
                            }

                            Btn {
                                visible: root.host.query === "" && Notifs.dnd
                                implicitHeight: 32
                                size: root.g.label
                                primary: true
                                text: "Turn off Do Not Disturb"
                                onClicked: Notifs.toggleDnd()
                            }
                        }
                    }

                    ScrollMarks {
                        view: pastView
                    }
                }

                Part {
                    id: foot

                    full: 56

                    Row {
                        x: root.g.pad
                        height: parent.height
                        spacing: 12

                        Repeater {
                            model: root.hints()

                            delegate: Hint {
                                required property var modelData

                                anchors.verticalCenter: parent.verticalCenter
                                key: modelData[0]
                                label: modelData[1]
                            }
                        }
                    }

                    Row {
                        x: root.g.pad + root.g.content - width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Btn {
                            visible: root.horizon && Todos.items.some(todo => todo.done)
                            size: root.g.label
                            text: "Clear done"
                            onClicked: Todos.clearDone()
                        }

                        Btn {
                            visible: !root.horizon && root.pastKeys.length > 0
                            size: root.g.label
                            text: root.host.query === "" ? "Clear all" : "Clear found"
                            onClicked: root.host.clear()
                        }
                    }
                }
            }
        }

        // the clock at now, sticking out past the sheet
        Item {
            x: -width
            y: now.y
            width: 104
            height: now.height
            clip: root.poke < 1

            Shape {
                id: tab

                x: (1 - root.poke) * parent.width
                width: parent.width
                height: parent.height
                preferredRendererType: Shape.CurveRenderer
                containsMode: Shape.FillContains

                ShapePath {
                    strokeWidth: -1
                    fillColor: Theme.accClock
                    startX: 16
                    startY: 0

                    PathLine { x: tab.width; y: 0 }
                    PathLine { x: tab.width; y: tab.height }
                    PathLine { x: 16; y: tab.height }
                    PathLine { x: 0; y: tab.height / 2 }
                    PathLine { x: 16; y: 0 }
                }

                Head {
                    anchors.right: parent.right
                    anchors.rightMargin: 11
                    y: parent.height / 2 - 27
                    height: 34
                    text: Qt.formatTime(clock.date, "HH:mm")
                    font.pixelSize: 34
                    stretch: 70
                    weight: 800
                    color: Theme.onAccent
                }

                Txt {
                    anchors.right: parent.right
                    anchors.rightMargin: 11
                    y: parent.height / 2 + 7
                    text: Qt.locale("de_DE").toString(clock.date, "ddd d MMM").replace(/\./g, "")
                    font.pixelSize: 13
                    color: Theme.onAccent
                }

                MouseArea {
                    anchors.fill: parent
                    containmentMask: tab
                    onClicked: {
                        backToNow.start();
                        root.host.focusKeys();
                    }
                }
            }
        }
    }
}
