import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../Duration.js" as Duration
import "../Notify.js" as Notify
import "../Todo.js" as Todo
import "orrery"
import "orrery/Dial.js" as Dial

// The launcher's dial cut in half and docked to the right screen edge: the count sits in the hub, the
// toggles and sliders ring it, notifications turn on the orbit under a fixed reticle. Tab swaps the
// ring for the to-dos with a calendar, and the hub for the timer.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property int closeDuration: 170
    readonly property bool keepSelection: true

    readonly property real sw: host.screen?.width ?? width
    readonly property real sh: host.screen?.height ?? height
    readonly property bool compact: sw < 3000
    // radii from the hub out, widths of card, row and media plate, angles of the tool sockets
    readonly property var g: compact
        ? ({ hub: 140, r1: 152, r2: 264, rim: 283, face: 308, R: 490, inner: 480, row: 470, media: 400, tools: [137, 121, 101.5] })
        : ({ hub: 166, r1: 182, r2: 304, rim: 324, face: 350, R: 580, inner: 600, row: 560, media: 440, tools: [138, 122, 104] })
    readonly property real cy: 52 + (sh - 52) / 2
    readonly property real reticleX: sw - g.R
    readonly property real slotX: reticleX - 110 - g.inner
    readonly property real mediaAngle: 246
    readonly property var german: Qt.locale("de_DE")

    readonly property int lo: Math.max(0, host.current - 9)
    readonly property var entryHeights: host.entries.map(entry => entry.level === "low" ? 38 : 58)
    // what the sockets below and the media plate above leave for rows
    readonly property real below: g.R * Math.sin(g.tools[0] * Math.PI / 180) - 25
    readonly property real above: controls.player ? -g.R * Math.sin(mediaAngle * Math.PI / 180) - 60 : g.R - 60
    readonly property var fitUp: Dial.fit(host.current, -1, entryHeights, noteH, above)
    readonly property var fitDown: Dial.fit(host.current, 1, entryHeights, noteH, below)
    readonly property bool critical: !tools && host.currentEntry?.level === "critical"

    property bool tools: false
    // the tool whose socket is lit
    property string part: "todo"
    property string taskKey: "add"
    property string draft: ""
    property string draftDue: ""
    readonly property var tasks: [{ key: "add", todo: null }].concat(Todos.sorted.map(todo => ({ key: String(todo.id), todo })))
    readonly property int taskAt: Math.max(0, tasks.findIndex(task => task.key === taskKey))
    readonly property var taskHeights: tasks.map(task => task.todo?.done ? 38 : 58)
    readonly property var taskUp: Dial.fit(taskAt, -1, taskHeights, taskH, above)
    readonly property var taskDown: Dial.fit(taskAt, 1, taskHeights, taskH, below)
    // months since year 0
    property int monthAt: 0
    readonly property bool timerIdle: ShellTimer.phase === "idle"
    readonly property real timerLeft: timerIdle || ShellTimer.durationMs <= 0 ? 0 : ShellTimer.remainingMs / ShellTimer.durationMs
    readonly property string timerClock: Duration.formatClock(ShellTimer.remainingMs).replace(/^0(?=\d:)/, "")

    // the toggle under the pointer
    property string pointed: ""
    property bool mixer: false
    readonly property var mixed: mixer ? controls.streams.slice(0, compact ? 2 : 3) : []

    // the focus card's height, reported by the focused entry
    property real noteH: 200
    readonly property real taskH: compact ? 456 : 476
    property real cardH: tools ? taskH : host.entries.length > 0 ? noteH : 200

    // motion: t opens, closeT folds, toolsT turns one ring out and the other in
    property real t: 0
    property real closeT: 0
    property real toolsT: tools ? 1 : 0
    readonly property real sweep: Dial.ease(Dial.clamp01(t / 0.6))
    readonly property real fanT: Dial.clamp01((t - 0.2) / 0.8)
    readonly property real shelfT: Dial.ease(Dial.clamp01((t - 0.25) / 0.75))

    // a text field in the dial wants the keys again
    signal refocus

    function px(radius, degrees) {
        return sw + radius * Math.cos(degrees * Math.PI / 180);
    }

    function py(radius, degrees) {
        return cy + radius * Math.sin(degrees * Math.PI / 180);
    }

    // the first three above the horizon, the rest below, outwards from it
    function wedgeAngle(index) {
        return 180 + (index < 3 ? 1 : -1) * (28.25 + 23.5 * (index % 3));
    }

    // rows are dealt out from the reticle while the panel opens
    function dealT(at) {
        return fanT >= 1 ? 1 : Dial.ease(Dial.clamp01(fanT * 1.6 - at * 0.18));
    }

    function streamIcon(stream) {
        const name = controls.streamName(stream);
        for (const icon of [stream.properties["application.icon-name"], DesktopEntries.heuristicLookup(name)?.icon, name.toLowerCase()].filter(Boolean)) {
            const source = Notify.iconUrl(icon) || Quickshell.iconPath(icon, true);
            if (source) return source;
        }
        return "";
    }

    function dateOf(iso) {
        const parts = iso.split("-").map(Number);
        return new Date(parts[0], parts[1] - 1, parts[2]);
    }

    function dayName(iso, format) {
        return german.toString(dateOf(iso), format).replace(/\.(?= \d)|\.$/g, "");
    }

    function dueIn(iso) {
        const days = Math.round((Date.parse(iso) - Date.parse(Todos.today)) / 86400000);
        return days === 0 ? "today" : days === 1 ? "tomorrow" : days > 1 ? `in ${days} days` : days === -1 ? "yesterday" : `${-days} days ago`;
    }

    function showMonth(iso) {
        const parts = (iso || Todos.today).split("-").map(Number);
        monthAt = parts[0] * 12 + parts[1] - 1;
    }

    function takeKeys() {
        if (tools && taskKey === "add") refocus();
        else host.focusKeys();
    }

    function selectTask(key) {
        taskKey = key;
        showMonth(key === "add" ? draftDue : tasks[taskAt].todo?.due);
        takeKeys();
    }

    // the neighbour takes over when the selected one goes away
    function leaveTask(key) {
        if (key !== taskKey) return;
        const next = tasks[taskAt + 1];
        selectTask(next && !next.todo.done ? next.key : tasks[taskAt - 1].key);
    }

    function toggleTask(key) {
        const todo = tasks.find(task => task.key === key)?.todo;
        if (!todo) return;
        if (!todo.done) leaveTask(key);
        Todos.toggle(todo.id);
    }

    function removeTask(key) {
        const todo = tasks.find(task => task.key === key)?.todo;
        if (!todo) return;
        leaveTask(key);
        Todos.remove(todo.id);
    }

    function clearDone() {
        if (tasks[taskAt].todo?.done) selectTask(tasks[Math.max(0, tasks.findIndex(task => task.todo?.done) - 1)].key);
        Todos.clearDone();
    }

    function setDue(iso) {
        const todo = tasks[taskAt].todo;
        if (todo) Todos.store(Todos.items.map(item => item.id === todo.id ? Object.assign({}, item, { due: iso }) : item));
        else draftDue = iso;
        if (iso) showMonth(iso);
        takeKeys();
    }

    function submit() {
        if (draft.trim() !== "") {
            Todos.add(draft.trim(), draftDue);
            draft = "";
            draftDue = "";
        }
        takeKeys();
    }

    function openTools(which) {
        part = which;
        tools = true;
        selectTask(which === "calendar" ? "add" : tasks.find(task => task.todo && !task.todo.done)?.key ?? "add");
        if (which === "timer" && timerIdle) clock.forceActiveFocus();
    }

    function closeTools() {
        tools = false;
        host.focusKeys();
    }

    function step(delta) {
        if (tools) selectTask(tasks[Math.max(0, Math.min(tasks.length - 1, taskAt + delta))].key);
        else host.move(delta);
    }

    // keys that turn the dial, from the panel or a text field in it
    function ringKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const back = event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier;
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) tools ? closeTools() : openTools(back ? "timer" : "todo");
        else if (event.key === Qt.Key_PageUp) tools ? monthAt -= 1 : host.move(-4);
        else if (event.key === Qt.Key_PageDown) tools ? monthAt += 1 : host.move(4);
        else if (!tools) return false;
        else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) step(1);
        else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) step(-1);
        else if (taskKey === "add" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) submit();
        else return false;
        return true;
    }

    function keyPressed(event) {
        if (ringKey(event)) return true;
        if (!tools) return false;
        const due = tasks[taskAt].todo?.due;
        const shift = event.modifiers & Qt.ShiftModifier;
        if (event.key === Qt.Key_Escape) host.close();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) toggleTask(taskKey);
        else if (event.key === Qt.Key_Delete) removeTask(taskKey);
        else if (event.key === Qt.Key_Backspace) setDue("");
        else if (shift && event.key === Qt.Key_Right) setDue(due ? Todo.addDays(due, 1) : Todos.today);
        else if (shift && event.key === Qt.Key_Left) setDue(due ? Todo.addDays(due, -1) : Todos.today);
        else if (event.modifiers & Qt.ControlModifier) return false;
        // typing starts a new to-do
        else if (event.text.trim() !== "") {
            draft += event.text;
            selectTask("add");
        }
        return true;
    }

    Component.onCompleted: {
        showMonth("");
        // an alarm stays one row above the reticle, which starts on the newest message
        host.select(host.entries.find(entry => entry.level !== "critical") ?? host.entries[0]);
    }

    NumberAnimation on t {
        to: 1
        duration: 280
    }

    NumberAnimation on closeT {
        running: root.host.closing
        to: 1
        duration: root.closeDuration - 10
        easing.type: Easing.InCubic
    }

    Behavior on toolsT {
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }

    Behavior on cardH {
        enabled: root.t >= 1
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // a ring around a socket that fills clockwise from the top
    component Gauge: Shape {
        id: gauge

        property real r: 34
        property real value: 0

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Look.line
            strokeWidth: 1

            PathAngleArc {
                radiusX: gauge.r
                radiusY: gauge.r
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: gauge.value > 0 ? Look.accent : "transparent"
            strokeWidth: 3
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                radiusX: gauge.r
                radiusY: gauge.r
                startAngle: -90
                sweepAngle: 360 * gauge.value
            }
        }
    }

    // what a rim slider is set to, with its switch
    component Readout: Plate {
        id: readout

        property string glyph
        property string label
        property bool on: true
        property real value: 0
        default property alias extra: tail.data

        signal switched

        width: parts.width + 12
        height: 36
        tail: 18

        MouseArea {
            anchors.fill: parent
        }

        Row {
            id: parts

            x: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Round {
                anchors.verticalCenter: parent.verticalCenter
                size: 26
                glyph: readout.glyph
                active: readout.on
                onClicked: readout.switched()
            }

            Name {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.compact && text !== ""
                text: readout.label
                color: Look.dim
                font.pixelSize: 15
                font.weight: 480
                wide: true
            }

            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: readout.on ? `${Math.round(readout.value * 100)}${root.compact ? "" : " "}%` : root.compact ? "off" : "Muted"
                color: readout.on ? Base16.base05 : Look.dim
                font.pixelSize: 15
            }

            Row {
                id: tail

                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // how many more there are past the last row
    component More: Plate {
        id: more

        property var fit
        property int dir: 1

        x: root.sw - Math.sqrt(Math.max(0, root.g.R * root.g.R - fit.end * fit.end)) - root.g.row - 10 - 22
        y: root.cy + dir * (fit.end + 21) - height / 2
        width: moreText.implicitWidth + 28
        height: 28
        tail: 14
        visible: opacity > 0
        hot: moreArea.containsMouse

        Mono {
            id: moreText

            anchors.centerIn: parent
            text: `${more.dir > 0 ? "\u{F0140}" : "\u{F0143}"} ${more.fit.hidden} more`
            color: Base16.base05
        }

        MouseArea {
            id: moreArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.step(more.dir * (more.fit.count + 1))
        }
    }

    // a tool on the bottom of the orbit; the disc and its glyph grow under the pointer
    component Socket: Item {
        id: sock

        required property int index
        property string tool
        property string glyph
        property string label
        property string value
        property real ring: 0
        readonly property bool active: root.tools && root.part === tool
        readonly property real angle: 90 + (root.g.tools[index] - 90) * root.shelfT
        readonly property bool hovered: sockArea.containsMouse
        property real zoom: hovered ? 1.5 : 1
        readonly property real size: Math.round(54 * zoom)

        x: root.px(root.g.R, angle)
        y: root.py(root.g.R, angle)
        z: hovered ? 1 : 0
        opacity: root.shelfT

        Behavior on zoom {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        Gauge {
            visible: sock.ring > 0
            r: sock.size / 2 + 7
            value: sock.ring
        }

        Plate {
            id: slab

            x: -sock.size / 2 - (sock.ring > 0 ? 14 : 8) - width
            y: -19
            width: slabRow.width + 42
            height: 38
            tail: 10
            hot: sock.hovered

            Row {
                id: slabRow

                x: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Name {
                    id: slabName

                    text: sock.label
                    color: sock.active || sock.hovered ? Look.strong : Look.dim
                    font.pixelSize: 16
                    font.weight: sock.active ? 680 : 480
                    wide: true
                }

                Mono {
                    anchors.baseline: slabName.baseline
                    visible: text !== ""
                    text: sock.value
                    color: Base16.base05
                }
            }
        }

        Rectangle {
            x: -sock.size / 2
            y: -sock.size / 2
            width: sock.size
            height: sock.size
            radius: sock.size / 2
            color: sock.active ? Look.accent : sock.hovered ? Qt.tint(Base16.base00, Qt.alpha(Look.accent, 0.2)) : Base16.base00
            border.color: sock.active || sock.hovered ? Look.accent : Look.line

            Text {
                anchors.centerIn: parent
                text: sock.glyph
                color: sock.active ? Theme.onAccent : Base16.base05
                font.family: Theme.iconFamily
                font.pixelSize: Math.round(22 * sock.zoom)
            }
        }

        MouseArea {
            id: sockArea

            x: slab.x
            y: -27
            width: 27 - slab.x
            height: 54
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sock.active ? root.closeTools() : root.openTools(sock.tool)
        }
    }

    // a halo around the dial only, fading to nothing, so the desktop around it stays as it is. The cards
    // bring their own backing; many small steps, because a bright wallpaper shows every edge in it as a cloud.
    Shape {
        id: scrim

        anchors.fill: parent
        opacity: Dial.clamp01(root.t / 0.47) * (1 - root.closeT)

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.sw
                centerY: root.cy
                centerRadius: 1.5 * root.g.R
                focalX: centerX
                focalY: centerY

                GradientStop { position: 0; color: Qt.alpha(Base16.base01, 0.92) }
                GradientStop { position: 0.3; color: Qt.alpha(Base16.base01, 0.86) }
                GradientStop { position: 0.45; color: Qt.alpha(Base16.base01, 0.74) }
                GradientStop { position: 0.58; color: Qt.alpha(Base16.base01, 0.55) }
                GradientStop { position: 0.7; color: Qt.alpha(Base16.base01, 0.34) }
                GradientStop { position: 0.82; color: Qt.alpha(Base16.base01, 0.15) }
                GradientStop { position: 0.92; color: Qt.alpha(Base16.base01, 0.04) }
                GradientStop { position: 1; color: Qt.alpha(Base16.base01, 0) }
            }

            PathPolyline {
                path: [Qt.point(0, 0), Qt.point(scrim.width, 0), Qt.point(scrim.width, scrim.height), Qt.point(0, scrim.height), Qt.point(0, 0)]
            }
        }
    }

    // the focus line runs on as a ticked horizon to the far screen edge
    Item {
        id: horizon

        readonly property real end: root.slotX - 28

        anchors.fill: parent
        opacity: root.sweep * (1 - root.closeT)

        Rectangle {
            x: 20
            y: root.cy
            width: Math.max(0, horizon.end - 20)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Look.line, 0) }
                GradientStop { position: 1; color: Look.line }
            }
        }

        Repeater {
            model: Math.max(0, Math.floor((horizon.end - 20) / 40))

            delegate: Rectangle {
                required property int index

                x: horizon.end - index * 40
                y: root.cy - height / 2
                width: 1
                height: index % 5 === 0 ? 18 : 8
                color: Look.line
                opacity: 0.25 + 0.6 * (1 - index * 40 / (horizon.end - 20))
            }
        }
    }

    Item {
        id: instrument

        anchors.fill: parent
        opacity: 1 - root.closeT
        // shrinks into the screen edge
        transform: Scale {
            origin.x: root.sw
            origin.y: root.cy
            xScale: 1 - 0.1 * root.closeT
            yScale: 1 - 0.1 * root.closeT
        }

        // clicks inside the orbit do not close the panel
        MouseArea {
            readonly property real r: root.g.R + 40

            x: root.sw - r
            y: root.cy - r
            width: r
            height: 2 * r
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const r = root.g.R + 40;
                    return Math.hypot(point.x - r, point.y - r) <= r;
                }
            }
            onClicked: root.takeKeys()
        }

        // nor clicks into the gaps between the rows
        MouseArea {
            readonly property real up: (root.tools ? root.taskUp : root.fitUp).end
            readonly property real down: (root.tools ? root.taskDown : root.fitDown).end

            x: root.reticleX - 40 - root.g.row
            y: root.cy - up
            width: root.sw - x
            height: up + down
            onClicked: root.takeKeys()
        }

        // the wheel turns the dial anywhere over the instrument
        MouseArea {
            property real acc: 0

            x: root.slotX
            y: root.cy - root.g.R - 40
            width: root.sw - x
            height: 2 * (root.g.R + 40)
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                acc += wheel.angleDelta.y;
                while (Math.abs(acc) >= 120) {
                    root.step(acc > 0 ? -1 : 1);
                    acc -= Math.sign(acc) * 120;
                }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.sweep

            ShapePath {
                fillColor: Qt.alpha(Base16.crust, Theme.light ? 0.55 : 0.6)
                strokeColor: Qt.alpha(Look.line, 0.5)
                strokeWidth: 1

                PathAngleArc {
                    centerX: root.sw
                    centerY: root.cy
                    radiusX: root.g.face
                    radiusY: root.g.face
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            // drawn from the top of the screen edge down and around
            ShapePath {
                fillColor: "transparent"
                strokeColor: Look.line
                strokeWidth: 1.5

                PathAngleArc {
                    centerX: root.sw
                    centerY: root.cy
                    radiusX: root.g.R
                    radiusY: root.g.R
                    startAngle: 270
                    sweepAngle: -180 * root.sweep
                }
            }
        }

        Repeater {
            model: root.controls.ids

            delegate: Wedge {
                required property string modelData
                required property int index
                readonly property real e: Dial.ease(Dial.clamp01((root.sweep - index % 3 * 0.12) / 0.64))

                cx: root.sw
                cy: root.cy
                inner: root.g.r1
                outer: root.g.r2
                mid: 180 + (root.wedgeAngle(index) - 180) * e
                fan: e
                opacity: e * (enabled ? 1 : 0.45)
                compact: root.compact
                enabled: root.controls.available(modelData)
                glyph: root.controls.glyph(modelData)
                title: root.controls.title(modelData)
                status: root.controls.status(modelData)
                on: root.controls.on(modelData)
                onClicked: {
                    root.controls.toggle(modelData);
                    root.takeKeys();
                }
                onRightClicked: root.controls.configure(modelData)
                onHoveredChanged: {
                    if (hovered) root.pointed = modelData;
                    else if (root.pointed === modelData) root.pointed = "";
                }
            }
        }

        // the timer drains along the rim of the hub
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.sweep

            ShapePath {
                fillColor: "transparent"
                strokeColor: Look.hairline
                strokeWidth: 1

                PathAngleArc {
                    centerX: root.sw
                    centerY: root.cy
                    radiusX: root.g.hub + 8
                    radiusY: root.g.hub + 8
                    startAngle: 270
                    sweepAngle: -180
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.timerLeft > 0 ? Look.accent : "transparent"
                strokeWidth: 3
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: root.sw
                    centerY: root.cy
                    radiusX: root.g.hub + 8
                    radiusY: root.g.hub + 8
                    startAngle: 270
                    sweepAngle: -180 * root.timerLeft
                }
            }
        }

        Item {
            id: hub

            x: root.sw - root.g.hub
            y: root.cy - root.g.hub
            width: 2 * root.g.hub
            height: width
            // its centre is the screen edge, so it grows out of it
            scale: 0.86 + 0.14 * root.sweep
            opacity: root.sweep

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                border.color: Look.line
                gradient: Gradient {
                    GradientStop { position: 0.55; color: Base16.base00 }
                    GradientStop { position: 1; color: Qt.tint(Base16.base00, Qt.alpha(Base16.base01, 0.4)) }
                }
            }

            Rectangle {
                anchors {
                    fill: parent
                    margins: 1
                }
                radius: width / 2
                color: "transparent"
                border.width: 9
                border.color: Qt.alpha(Base16.base01, 0.55)
            }

            Rectangle {
                anchors {
                    fill: parent
                    margins: 10
                }
                radius: width / 2
                color: "transparent"
                border.color: Look.hairline
            }
        }

        Item {
            id: readings

            x: root.sw - root.g.hub + 14
            y: root.cy - root.g.hub
            width: root.g.hub - 22
            height: 2 * root.g.hub
            opacity: root.sweep

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                visible: opacity > 0
                opacity: 1 - root.toolsT
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.host.query !== "" || (root.host.entries.length === 0 && Notifs.dnd)
                    text: root.host.query !== "" ? "\u{F0349}" : "\u{F009B}"
                    color: root.host.query !== "" ? Look.dim : Look.accent
                    font.family: Theme.iconFamily
                    font.pixelSize: root.host.query !== "" ? 22 : 34
                }

                // what is typed, always from its end
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.host.query !== ""
                    spacing: 2

                    Mono {
                        id: typed

                        width: Math.min(implicitWidth, readings.width - 8)
                        text: root.host.query
                        color: Look.strong
                        elide: Text.ElideLeft
                        font.pixelSize: Math.round(Math.max(17, Math.min(36, readings.width * 0.9 / (Math.max(1, root.host.query.length) * 0.6))))
                        font.weight: Font.Light
                    }

                    Rectangle {
                        width: 3
                        height: typed.height
                        radius: 1.5
                        color: Look.accent
                    }
                }

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.host.query === "" && !quiet.visible
                    text: Notifs.count
                    color: Look.strong
                    font.pixelSize: 60
                    font.weight: 300
                }

                Name {
                    id: quiet

                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.host.query === "" && Notifs.count === 0 && Notifs.dnd
                    text: "Quiet"
                    color: Look.strong
                    font.pixelSize: 18
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.host.query !== "" ? `${root.host.entries.length} found`
                        : quiet.visible ? "critical only"
                        : Notifs.count === 1 ? "notification" : "notifications"
                }

                Item {
                    width: 1
                    height: 6
                }

                Chip {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.host.entries.length > 0
                    implicitHeight: 30
                    textSize: 14
                    glyph: "\u{F05E9}"
                    text: root.host.query === "" ? "Clear all" : "Clear found"
                    onClicked: root.host.clear()
                }

                Item {
                    width: 1
                    height: 4
                }

                Hint {
                    anchors.horizontalCenter: parent.horizontalCenter
                    key: "Tab"
                    label: "tools"
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                visible: opacity > 0
                opacity: root.toolsT
                spacing: 4

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: ShellTimer.phase === "paused" ? "Timer, paused" : "Timer"
                }

                Name {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !root.timerIdle
                    text: root.timerClock
                    color: Look.strong
                    font.pixelSize: text.length > 5 ? 34 : 46
                    font.weight: 300
                }

                // idle: the clock is the field for a custom time
                TextInput {
                    id: clock

                    function run() {
                        const duration = Duration.parseDuration(text);
                        if (duration > 0) {
                            ShellTimer.select(duration);
                            ShellTimer.start();
                            clear();
                        }
                        root.takeKeys();
                    }

                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.timerIdle
                    width: parent.width - 12
                    horizontalAlignment: TextInput.AlignHCenter
                    color: Look.strong
                    selectionColor: Look.accent
                    selectedTextColor: Theme.onAccent
                    font.family: "Archivo"
                    font.pixelSize: text.length > 5 ? 34 : 46
                    font.weight: 300
                    maximumLength: 8
                    validator: RegularExpressionValidator {
                        regularExpression: /[0-9:]*/
                    }
                    cursorDelegate: Rectangle {
                        width: 3
                        radius: 1.5
                        color: Look.accent
                        visible: clock.activeFocus
                    }
                    Keys.onPressed: event => {
                        event.accepted = true;
                        if (event.key === Qt.Key_Escape) {
                            clear();
                            root.takeKeys();
                        }
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) run();
                        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) root.closeTools();
                        else event.accepted = false;
                    }

                    Name {
                        anchors.centerIn: parent
                        visible: clock.text === "" && !clock.activeFocus
                        text: "0:00"
                        color: Look.dim
                        font.pixelSize: 46
                        font.weight: 300
                    }
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: ShellTimer.phase === "running" ? `until ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")}`
                        : root.timerIdle ? (clock.activeFocus ? "5 or 1:30" : "minutes")
                        : `of ${Duration.label(ShellTimer.durationMs)}`
                }

                Item {
                    width: 1
                    height: 4
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Round {
                        size: 34
                        enabled: !root.timerIdle || clock.text !== ""
                        active: enabled && ShellTimer.phase !== "running"
                        glyph: ShellTimer.phase === "running" ? "\u{F03E4}" : "\u{F040A}"
                        onClicked: {
                            if (root.timerIdle) clock.run();
                            else if (ShellTimer.phase === "running") ShellTimer.pause();
                            else ShellTimer.start();
                        }
                    }

                    Round {
                        size: 34
                        enabled: !root.timerIdle
                        glyph: "\u{F04DB}"
                        onClicked: ShellTimer.stop()
                    }
                }

                Item {
                    width: 1
                    height: 4
                }

                Hint {
                    anchors.horizontalCenter: parent.horizontalCenter
                    key: "Tab"
                    label: "back"
                }
            }
        }

        // sliders on the rim of the face: volume above the horizon, microphone and brightness below
        Item {
            id: rims

            readonly property bool shared: root.controls.hasMic && root.controls.hasBrightness

            anchors.fill: parent
            opacity: root.sweep

            RimSlider {
                visible: root.controls.hasVolume
                cx: root.sw
                cy: root.cy
                r: root.g.rim
                from: 198
                to: 265
                value: root.controls.volume
                glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
                tone: root.controls.muted ? Theme.overlay0 : Base16.base0D
                onMoved: value => root.controls.setVolume(value)
            }

            RimSlider {
                visible: root.controls.hasMic
                cx: root.sw
                cy: root.cy
                r: root.g.rim
                from: 162
                to: rims.shared ? 130 : 95
                value: root.controls.micVolume
                glyph: root.controls.glyph("mic")
                tone: root.controls.micMuted ? Theme.overlay0 : Base16.sapphire
                onMoved: value => root.controls.setMicVolume(value)
            }

            RimSlider {
                visible: root.controls.hasBrightness
                cx: root.sw
                cy: root.cy
                r: root.g.rim
                from: rims.shared ? 121 : 162
                to: 95
                value: root.controls.brightness
                glyph: "\u{F00DF}"
                tone: Base16.base07
                onMoved: value => root.controls.setBrightness(value)
            }

            // one more arc per playing app, its icon is the knob
            Repeater {
                model: root.mixed

                delegate: Item {
                    id: stream

                    required property var modelData
                    required property int index
                    readonly property real r: root.g.face + 26 + 38 * index
                    readonly property real from: 200 + 7 * index
                    readonly property string name: root.controls.streamName(modelData)

                    anchors.fill: parent

                    NumberAnimation on opacity {
                        from: 0
                        to: 1
                        duration: Theme.animNormal
                    }

                    RimSlider {
                        id: level

                        cx: root.sw
                        cy: root.cy
                        r: stream.r
                        from: stream.from
                        to: 262
                        thickness: 8
                        ticks: false
                        value: stream.modelData.audio.volume
                        glyph: "\u{F075A}"
                        icon: root.streamIcon(stream.modelData)
                        tone: Base16.sapphire
                        onMoved: value => stream.modelData.audio.volume = value
                    }

                    Plate {
                        x: root.px(stream.r, stream.from) - 22 - width
                        y: root.py(stream.r, stream.from) - height / 2
                        width: streamText.width + 26
                        height: 28
                        tail: 14

                        Mono {
                            id: streamText

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 130)
                            elide: Text.ElideMiddle
                            text: `${root.compact ? "" : `${stream.name} `}${Math.round(level.level * 100)}${root.compact ? "" : " "}%`
                            color: Base16.base05
                        }
                    }
                }
            }
        }

        Readout {
            x: root.sw - root.g.r2 + 2 - width
            y: root.cy - 48 - height / 2
            visible: root.controls.hasVolume
            opacity: root.sweep
            glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
            label: "Volume"
            on: !root.controls.muted
            value: root.controls.volume
            onSwitched: root.controls.toggleMute()

            Round {
                visible: root.controls.streams.length > 0
                size: 26
                glyph: root.mixer ? "\u{F0140}" : "\u{F0143}"
                onClicked: root.mixer = !root.mixer
            }
        }

        Readout {
            x: root.sw - root.g.r2 + 2 - width
            y: root.cy + 48 - height / 2
            visible: root.controls.hasMic
            opacity: root.sweep
            glyph: root.controls.glyph("mic")
            label: "Microphone"
            on: root.controls.on("mic")
            value: root.controls.micVolume
            onSwitched: root.controls.toggle("mic")
        }

        Plate {
            x: root.sw - 16 - width
            y: root.py(root.g.face + 24, 101) - height / 2
            visible: root.controls.hasBrightness
            opacity: root.sweep
            width: brightness.width + 26
            height: 28
            tail: 14

            Mono {
                id: brightness

                anchors.centerIn: parent
                text: `\u{F00DF}  ${Math.round(root.controls.brightness * 100)} %`
                color: Base16.base05
            }
        }

        Chip {
            readonly property int more: root.controls.streams.length - root.mixed.length

            x: root.sw - 24 - width
            y: root.py(root.g.face + 26 + 38 * root.mixed.length + 4, 266) - height / 2
            visible: root.mixer && root.controls.streams.length > 0
            implicitHeight: 32
            textSize: 14
            glyph: "\u{F066A}"
            // the album cover is close by on the laptop
            text: more === 0 ? "Open mixer" : root.compact ? `Mixer +${more}` : `Open mixer, ${more} more`
            onClicked: root.controls.openMixer()
        }

        // timer presets inside the orbit while the tools are up
        Repeater {
            model: [1, 3, 5, 10, 25, 0]

            delegate: Rectangle {
                id: bead

                required property int modelData
                required property int index
                readonly property real r: root.g.face + (root.compact ? 34 : 40)
                readonly property real angle: 160 + (153 - 7.8 * index - 160) * root.toolsT
                readonly property bool chosen: modelData > 0 && !root.timerIdle && ShellTimer.durationMs === modelData * 60000

                x: root.px(r, angle) - width / 2
                y: root.py(r, angle) - height / 2
                width: 40
                height: 40
                radius: 20
                visible: opacity > 0
                opacity: root.toolsT * (root.timerIdle || chosen ? 1 : 0.5)
                enabled: root.timerIdle
                color: beadArea.containsMouse ? Qt.tint(Base16.base00, Qt.alpha(Look.accent, 0.2)) : Base16.base00
                border.width: chosen ? 2 : 1
                border.color: chosen || beadArea.containsMouse ? Look.accent : Look.line

                Name {
                    anchors.centerIn: parent
                    visible: bead.modelData > 0
                    text: bead.modelData
                    font.pixelSize: 16
                    font.weight: 560
                }

                Text {
                    anchors.centerIn: parent
                    visible: bead.modelData === 0
                    text: "\u{F0415}"
                    color: Base16.base05
                    font.family: Theme.iconFamily
                    font.pixelSize: 18
                }

                MouseArea {
                    id: beadArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (bead.modelData === 0) {
                            clock.forceActiveFocus();
                            return;
                        }
                        ShellTimer.select(bead.modelData * 60000);
                        ShellTimer.start();
                        root.takeKeys();
                    }
                }
            }
        }

        // the focus slot: the plate behind the reticle never moves, the rings turn through it
        Rectangle {
            id: slot

            x: root.slotX
            y: root.cy - height / 2
            width: root.reticleX + 72 - x
            height: root.cardH
            topLeftRadius: 18
            bottomLeftRadius: 18
            topRightRadius: 72
            bottomRightRadius: 72
            opacity: root.dealT(0)
            border.color: root.critical ? Qt.alpha(Theme.stCritical, 0.7) : Look.hairline
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Base16.base01, 0.95) }
                GradientStop { position: 0.55; color: Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(Look.accent, 0.08)), 0.95) }
                GradientStop { position: 1; color: Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(Look.accent, 0.2)), 0.96) }
            }

            RectangularShadow {
                z: -1
                anchors.fill: parent
                offset.y: 14
                radius: 40
                blur: 50
                color: Qt.alpha(Base16.crust, 0.45)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: !root.tools && root.host.currentEntry ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (!root.tools && root.host.currentEntry) Notifs.activate(root.host.currentEntry.newest, null);
                    else root.takeKeys();
                }
            }
        }

        // nothing there, or nothing that matches
        Column {
            x: root.slotX + 30
            y: root.cy - height / 2
            width: root.g.inner
            visible: opacity > 0
            opacity: root.host.entries.length === 0 ? root.fanT * (1 - root.toolsT) : 0

            Name {
                width: parent.width
                text: root.host.query !== "" ? "Nothing matches" : "Nothing new"
                color: Look.strong
                font.pixelSize: 34
                font.weight: 620
            }

            Text {
                topPadding: 6
                width: parent.width
                text: root.host.query !== "" ? "No notification contains what you typed."
                    : Notifs.dnd ? "Popups stay hidden while Do Not Disturb is on. Critical ones still come through."
                    : "New notifications turn up here."
                color: Look.dim
                font.family: Theme.fontFamily
                font.pixelSize: 17
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }

            Item {
                width: 1
                height: 16
            }

            Chip {
                primary: true
                key: root.host.query !== "" ? "Esc" : Notifs.dnd ? "Ctrl D" : "Tab"
                text: root.host.query !== "" ? "Show all" : Notifs.dnd ? "Turn off Do Not Disturb" : "To-dos and timer"
                onClicked: {
                    if (root.host.query !== "") root.host.setQuery("");
                    else if (Notifs.dnd) Notifs.toggleDnd();
                    else root.openTools("todo");
                }
            }
        }

        Rectangle {
            x: root.reticleX - 46
            y: root.cy - 46
            visible: opacity > 0
            opacity: root.host.entries.length === 0 ? root.fanT * (1 - root.toolsT) : 0
            width: 92
            height: 92
            radius: 46
            color: Base16.base00

            Text {
                anchors.centerIn: parent
                text: root.host.query !== "" ? "\u{F0349}" : Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
                color: Look.dim
                font.family: Theme.iconFamily
                font.pixelSize: 34
            }
        }

        // the arm from the hub to the reticle, with the filter echoed on it
        Rectangle {
            x: root.reticleX + 57
            y: root.cy - 1.25
            width: root.sw - root.g.hub - 14 - x
            height: 2.5
            color: Look.accent
            opacity: root.sweep
        }

        Rectangle {
            x: root.sw - root.g.hub - 18.5
            y: root.cy - 4.5
            width: 9
            height: 9
            radius: 4.5
            color: Look.accent
            opacity: root.sweep
        }

        Rectangle {
            readonly property real from: root.reticleX + 80
            readonly property real to: root.sw - root.g.face - 8

            visible: root.host.query !== "" && !root.tools
            x: (from + to) / 2 - width / 2
            y: root.cy - height / 2
            width: echo.width + 24
            height: 28
            radius: 14
            color: Base16.base01
            border.color: Look.accent

            Mono {
                id: echo

                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.to - parent.from - 24)
                text: root.host.query
                color: Look.strong
                font.pixelSize: 15
            }
        }

        Repeater {
            model: KeyedModel {
                items: root.host.entries.slice(root.lo, root.lo + 19)
            }

            delegate: EntryOrb {
                panel: root
                first: root.lo
                current: root.host.current
                heights: root.entryHeights
                fitAbove: root.fitUp.count
                fitBelow: root.fitDown.count
                away: -2.2 * root.toolsT
                ringFade: 1 - root.toolsT
            }
        }

        Repeater {
            model: KeyedModel {
                items: root.tasks
            }

            delegate: TaskOrb {
                panel: root
                current: root.taskAt
                heights: root.taskHeights
                fitAbove: root.taskUp.count
                fitBelow: root.taskDown.count
                away: 2.2 * (1 - root.toolsT)
                ringFade: root.toolsT
            }
        }

        More {
            fit: root.tools ? root.taskDown : root.fitDown
            opacity: fit.hidden > 0 && !turning.running ? root.fanT : 0
        }

        More {
            dir: -1
            fit: root.tools ? root.taskUp : root.fitUp
            opacity: fit.hidden > 0 && !turning.running ? root.fanT : 0
        }

        // the notes step aside while the ring turns
        Timer {
            id: turning

            interval: 170
        }

        Connections {
            target: root.host

            function onCurrentChanged() {
                turning.restart();
                pulse.restart();
            }
        }

        Connections {
            target: root

            function onTaskAtChanged() {
                turning.restart();
                pulse.restart();
            }

            function onToolsChanged() {
                turning.restart();
            }
        }

        // the reticle stays put and pulses once when an entry locks in
        Item {
            id: reticle

            readonly property color tone: root.critical ? Theme.stCritical : Look.accent

            x: root.reticleX
            y: root.cy
            opacity: root.fanT

            SequentialAnimation on scale {
                id: pulse

                running: false

                NumberAnimation { to: 1.06; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { to: 1; duration: 90; easing.type: Easing.InQuad }
            }

            Rectangle {
                x: -55
                y: -55
                width: 110
                height: 110
                radius: 55
                color: "transparent"
                border.width: 8
                border.color: Qt.alpha(reticle.tone, 0.18)
            }

            Rectangle {
                x: -57.25
                y: -57.25
                width: 114.5
                height: 114.5
                radius: width / 2
                color: "transparent"
                border.width: 2.5
                border.color: reticle.tone
            }

            Repeater {
                model: [-1, 1]

                delegate: Rectangle {
                    required property int modelData

                    x: -1
                    y: modelData * 65 - 4.5
                    width: 2
                    height: 9
                    color: reticle.tone
                }
            }
        }

        // the player rides the top of the orbit
        Item {
            id: media

            readonly property var player: root.controls.player
            readonly property real angle: 270 + (root.mediaAngle - 270) * root.shelfT
            readonly property bool seekable: (player?.canSeek ?? false) && root.controls.mediaLength > 0

            function clockOf(seconds) {
                return Duration.formatClock(Math.floor(seconds) * 1000).replace(/^0(?=\d:)/, "");
            }

            x: root.px(root.g.R, angle)
            y: root.py(root.g.R, angle)
            visible: player !== null
            opacity: root.shelfT

            Plate {
                x: -55 - width
                y: -53
                width: root.g.media
                height: 106
                tail: 14

                MouseArea {
                    anchors.fill: parent
                }

                Name {
                    x: 20
                    y: 12
                    width: parent.width - 74
                    text: media.player?.trackTitle ?? ""
                    color: Look.strong
                    font.pixelSize: 19
                }

                Mono {
                    x: 20
                    y: 37
                    width: parent.width - 74
                    text: media.player?.trackArtist ?? ""
                }

                Row {
                    x: 20
                    y: 64
                    spacing: 8

                    Round {
                        size: 30
                        glyph: "\u{F04AE}"
                        onClicked: media.player?.previous()
                    }

                    Round {
                        size: 30
                        active: true
                        glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                        onClicked: media.player?.togglePlaying()
                    }

                    Round {
                        size: 30
                        glyph: "\u{F04AD}"
                        onClicked: media.player?.next()
                    }
                }

                Row {
                    x: parent.width - 54 - width
                    y: 70
                    visible: root.controls.mediaLength > 0

                    Mono {
                        text: media.clockOf(root.controls.mediaPosition)
                        color: Base16.base05
                    }

                    Mono {
                        text: ` / ${media.clockOf(root.controls.mediaLength)}`
                    }
                }
            }

            Gauge {
                r: 48
                value: root.controls.mediaLength > 0 ? Dial.clamp01(root.controls.mediaPosition / root.controls.mediaLength) : 0
            }

            ClippingRectangle {
                x: -39
                y: -39
                width: 78
                height: 78
                radius: 39
                color: Base16.base00

                Text {
                    anchors.centerIn: parent
                    text: "\u{F075A}"
                    color: Look.dim
                    font.family: Theme.iconFamily
                    font.pixelSize: 30
                }

                Image {
                    anchors.fill: parent
                    source: media.player?.trackArtUrl ?? ""
                    sourceSize: Qt.size(160, 160)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            // the ring around the cover seeks
            MouseArea {
                x: -56
                y: -56
                width: 112
                height: 112
                enabled: media.seekable
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    const turn = (Math.atan2(event.y - 56, event.x - 56) / (2 * Math.PI) + 1.25) % 1;
                    media.player.position = turn * root.controls.mediaLength;
                    root.controls.mediaPosition = turn * root.controls.mediaLength;
                }
            }
        }

        Socket {
            index: 0
            tool: "calendar"
            glyph: "\u{F0E17}"
            label: "Calendar"
            value: root.dayName(Todos.today, "ddd d. MMM")
        }

        Socket {
            index: 1
            tool: "timer"
            glyph: "\u{F051B}"
            label: "Timer"
            value: root.timerIdle ? "" : `${root.timerClock} ${ShellTimer.phase === "paused" ? "paused" : "left"}`
            ring: root.timerLeft
        }

        Socket {
            readonly property int open: Todos.items.filter(item => !item.done).length

            index: 2
            tool: "todo"
            glyph: "\u{F0756}"
            label: "To do"
            value: open > 0 ? `${open} open` : ""
        }

        // the whole name and state of the toggle under the pointer, where the segment has to cut it
        Plate {
            readonly property int at: root.controls.ids.indexOf(root.pointed)
            readonly property real angle: root.wedgeAngle(Math.max(0, at))

            x: root.px(root.g.face + 8, angle) - width
            y: root.py(root.g.face + 8, angle) - height / 2
            width: cueRow.width + 32
            height: 34
            tail: 17
            visible: at >= 0

            Row {
                id: cueRow

                anchors.centerIn: parent
                spacing: 10

                Name {
                    id: cueName

                    text: root.controls.title(root.pointed)
                    color: Look.strong
                    font.pixelSize: 16
                    wide: true
                }

                Mono {
                    anchors.baseline: cueName.baseline
                    width: Math.min(implicitWidth, 260)
                    text: root.controls.status(root.pointed)
                    color: Base16.base05
                }
            }
        }
    }
}
