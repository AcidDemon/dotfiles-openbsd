import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.bar
import qs.notifications
import qs.theme
import "../../launcher/styles/sidecar"
import "../Duration.js" as Duration
import "../Notify.js" as Notify
import "../Todo.js" as Todo
import "sidecar"

// The Sidecar launcher mirrored to the right edge: page rail, list with the quick controls, and a stage
// with the selected row in full. The sheet is only as tall as what it shows.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property int closeDuration: 240
    readonly property bool keepSelection: true
    readonly property real sw: host.screen?.width ?? 1920
    readonly property real sh: host.screen?.height ?? 1080
    // the laptop's are multiples of four, whole pixels at its scale of 1.25
    readonly property var g: {
        const compact = sw < 3000;
        const m = compact
            ? { rail: 68, list: 380, stage: 460, pad: 28, lpad: 18, rowI: 32, rowH: 72, lineH: 56, quietH: 44, stackH: 20, sectH: 40, head: 80, navH: 56, modeH: 68, shH: 52, shI: 30, R: 16, heroI: 76, titleS: 72, cellH: 44, query: 21 }
            : { rail: 88, list: 540, stage: 940, pad: 44, lpad: 28, rowI: 36, rowH: 74, lineH: 64, quietH: 50, stackH: 24, sectH: 44, head: 90, navH: 60, modeH: 78, shH: 64, shI: 40, R: 18, heroI: 132, titleS: 128, cellH: 70, query: 27 };
        m.compact = compact;
        m.sheet = m.rail + m.list + m.stage;
        m.top = Theme.railMarginTop + Theme.railHeight + 12;
        m.max = sh - m.top - 24;
        return m;
    }
    readonly property real contentWidth: g.stage - 2 * g.pad
    // three matte tones stepping lighter from the screen edge; light themes need wider steps
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color stageBg: Base16.base00
    readonly property color card: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02
    readonly property color accent: Theme.accClock
    readonly property color dim: Theme.fgDim

    readonly property var pages: [
        { id: "inbox", glyph: "\u{F009A}", label: "Inbox", hint: g.compact ? "Filter" : "Filter notifications" },
        { id: "agenda", glyph: "\u{F00ED}", label: "Agenda", hint: "New to-do" },
        { id: "timer", glyph: "\u{F051B}", label: "Timer", hint: g.compact ? "45 or 1:30" : "Type a time, 45 or 1:30" },
        { id: "controls", glyph: "\u{F062E}", label: "Controls", hint: g.compact ? "Filter" : "Filter controls" }
    ]
    property string mode: "inbox"
    // the selected row's key on each page but the inbox, whose selection the host keeps
    property var picks: ({ controls: "volume" })
    // the calendar's chosen day, "" for none, and its month as year * 12 + month
    property string day: ""
    property int month: 0
    // a new to-do is never overdue from the start
    readonly property string newDue: day && day < Todos.today ? Todos.today : day

    readonly property string typed: host.query.trim()
    readonly property var rows: mode === "inbox" ? noteRows() : mode === "agenda" ? todoRows() : mode === "timer" ? timerRows() : controlRows()
    readonly property int index: {
        if (mode === "inbox") return host.current;
        const found = rows.findIndex(r => r.key === picks[mode]);
        // "" is a day without to-dos
        return found < 0 && rows.length > 0 && picks[mode] !== "" ? 0 : found;
    }
    readonly property var row: rows[index] ?? null
    // by key: the rows are new objects with every arrival and every minute
    readonly property string rowKey: row?.key ?? ""
    property string shownKey: ""
    // what the stage's footer offers; the first one runs on Enter
    readonly property var actions: mode === "inbox" ? noteActions() : mode === "agenda" ? todoActions() : mode === "timer" ? timerActions() : controlActions()
    readonly property var presets: [1, 2, 5, 10, 15, 30]
    readonly property string timerClock: clock(ShellTimer.remainingMs)
    readonly property string ringText: ShellTimer.phase === "paused" ? "Paused" : `Rings at ${Qt.formatTime(new Date(ShellTimer.endsAt), "HH:mm")}`

    readonly property real railNeed: 18 + pages.length * g.modeH + (shelf.length > 0 ? 42 + shelf.length * g.shH : 0) + 96
    readonly property real listNeed: g.head + (quick.visible ? quick.implicitHeight : 0) + Math.max(rowColumn.implicitHeight, emptyNote.visible ? emptyNote.implicitHeight : 0) + 24 + g.navH
    readonly property real stageNeed: g.pad + page.implicitHeight + 28 + (liveStrip.empty ? 0 : liveStrip.implicitHeight + 24) + foot.height
    readonly property real need: snap(Math.min(g.max, Math.max(railNeed, listNeed, stageNeed)))
    // where the sheet is going; everything that follows it starts at the same time
    property real sheetTarget: 600
    property real sheetHeight: sheetTarget
    // the stage is as tall as the entry needs and follows the row it is plugged into; small steps are closed.
    // The calendar must not move away under the pointer
    readonly property real stageHeight: mode === "agenda" || stageNeed > sheetTarget - 80 ? sheetTarget : snap(stageNeed)
    readonly property real stageY: {
        const room = sheetTarget - stageHeight;
        const y = plug.target ? body.y + plug.target.y + plug.target.height - rowView.contentY + 60 - stageHeight : 0;
        return y < 40 ? 0 : y > room - 60 ? room : snap(y);
    }
    readonly property var shelf: mode === "inbox" ? Notifs.groups.slice(0, Math.max(0, Math.floor((g.max - 18 - pages.length * g.modeH - 42 - 96) / g.shH))) : []

    // whole device pixels, so the edges stay sharp on the laptop's fractional scale
    function snap(value) {
        return Math.round(value * host.devicePixelRatio) / host.devicePixelRatio;
    }

    function clock(ms) {
        return Duration.formatClock(ms).replace(/^0(?=\d:)/, "");
    }

    function age(n) {
        return Notifs.ageOf(n).toLowerCase().replace(" ago", "").replace(/mins?/, "min").replace(/hours?/, "h").replace(/days?/, "d");
    }

    // notify-send puts the icon it was given into the image, so only a file or sent pixels are a picture
    function pictureOf(n) {
        const image = Notifs.imageOf(n);
        return image.startsWith("image://icon/") ? "" : image;
    }

    function iconOf(n) {
        return Notifs.iconOf(n) || (pictureOf(n) ? "" : Notifs.imageOf(n));
    }

    // senders put line breaks anywhere
    function flat(text) {
        return (text ?? "").replace(/\s+/g, " ").trim();
    }

    function titleOf(entry) {
        return flat(entry?.newest?.summary) || flat(entry?.name);
    }

    function oneLine(body) {
        return Notify.sanitizeBody(flat(body)).replace(/<br>/g, " ");
    }

    function dateOf(iso) {
        const parts = iso.split("-").map(Number);
        return new Date(parts[0], parts[1] - 1, parts[2]);
    }

    function sameDay(a, b) {
        return Todo.toIso(a) === Todo.toIso(b);
    }

    function longDate(date) {
        return date.toLocaleDateString(Qt.locale("de_DE"), "dddd, d. MMMM");
    }

    function relative(iso) {
        const days = Math.round((dateOf(iso) - dateOf(Todos.today)) / 86400000);
        return days === 0 ? "today" : days === 1 ? "tomorrow" : days === -1 ? "yesterday" : days > 0 ? `in ${days} days` : `${-days} days ago`;
    }

    // a heading above the first row of each group
    function grouped(list) {
        const counts = {};
        for (const r of list) counts[r.group.label] = (counts[r.group.label] ?? 0) + 1;
        return list.map((r, i) => i > 0 && list[i - 1].group.label === r.group.label ? r
            : Object.assign(r, { section: Object.assign({ count: r.group.counted ? counts[r.group.label] : "" }, r.group) }));
    }

    function noteRows() {
        return grouped(host.entries.map(entry => {
            const n = entry.newest;
            const bodies = entry.items.map(item => oneLine(item?.body)).filter(Boolean);
            const critical = entry.level === "critical";
            const low = entry.level === "low";
            const recent = sameDay(new Date(Notifs.arrivals[n?.id] ?? Date.now()), new Date());
            return {
                key: entry.key,
                entry,
                group: critical ? { glyph: "\u{F0026}", label: "Critical", critical, counted: true }
                    : low ? { glyph: "\u{F0150}", label: "Low urgency", counted: true }
                    : { glyph: "\u{F009A}", label: recent ? "Today" : "Earlier", counted: true },
                icon: iconOf(n) || pictureOf(n) || undefined,
                glyph: "\u{F009A}",
                title: titleOf(entry),
                lines: bodies.length > 3 ? bodies.slice(0, 2).concat(`${bodies.length - 2} more`) : bodies,
                side: age(n),
                critical,
                alert: critical,
                quiet: low,
                closable: true
            };
        }));
    }

    function todoRows() {
        return grouped(Todos.sorted.map(item => {
            const overdue = !item.done && !!item.due && item.due < Todos.today;
            return {
                key: `todo ${item.id}`,
                check: item.id,
                due: item.due,
                group: item.done ? { glyph: "\u{F012C}", label: "Done", counted: true }
                    : overdue ? { glyph: "\u{F0026}", label: "Overdue", critical: true }
                    : { glyph: "\u{F00ED}", label: !item.due ? "No date" : (item.due === Todos.today ? "Today, " : "") + longDate(dateOf(item.due)) },
                glyph: item.done ? "\u{F0132}" : "\u{F0131}",
                title: item.text,
                done: item.done,
                side: item.due ? relative(item.due) : "",
                now: !item.done && item.due === Todos.today,
                alert: overdue,
                closable: true
            };
        }));
    }

    function timerRows() {
        if (typed !== "") {
            const ms = Duration.parseDuration(typed);
            return ms > 0 ? grouped([{ key: "typed", kind: "preset", ms, group: { glyph: "\u{F0415}", label: "New timer" }, glyph: "\u{F051B}", title: Duration.label(ms) }]) : [];
        }
        const running = ShellTimer.phase === "idle" ? [] : [{
            key: "running",
            kind: "running",
            group: { glyph: "\u{F051B}", label: ShellTimer.phase === "paused" ? "Paused" : "Running" },
            glyph: "\u{F051B}",
            title: `${Duration.label(ShellTimer.durationMs)}, ${timerClock} left`,
            meter: ShellTimer.durationMs > 0 ? Math.ceil(ShellTimer.remainingMs / 1000) * 1000 / ShellTimer.durationMs : 0,
            side: ringText
        }];
        return grouped(running.concat(presets.map((minutes, i) => ({
            key: `preset ${minutes}`,
            kind: "preset",
            ms: minutes * 60000,
            group: { glyph: "\u{F02DA}", label: "Presets" },
            title: `${minutes} min`,
            hint: `Alt ${i + 1}`
        }))));
    }

    function controlRows() {
        const net = { glyph: "\u{F05A9}", label: "Connections" };
        const desktop = { glyph: "\u{F062E}", label: "Desktop" };
        const sound = { glyph: "\u{F057E}", label: "Sound" };
        const list = controls.ids.map(id => ({
            key: id,
            group: ["wifi", "bluetooth", "vpn"].includes(id) ? net : desktop,
            glyph: controls.glyph(id),
            title: controls.title(id),
            side: id === "screenshot" ? "" : controls.status(id),
            locked: !controls.available(id),
            on: id === "screenshot" ? undefined : controls.on(id),
            hint: id === "screenshot" ? "↵" : undefined
        }));
        const level = (key, group, glyph, title, meter, off) => list.push({ key, group, glyph, title, meter, off, side: off ? "Muted" : `${Math.round(meter * 100)} %` });
        if (controls.hasBrightness) level("brightness", desktop, "\u{F00DF}", "Brightness", controls.brightness, false);
        if (controls.hasVolume) level("volume", sound, controls.muted ? "\u{F075F}" : "\u{F057E}", "Volume", controls.volume, controls.muted);
        if (controls.hasMic) level("mic", sound, controls.glyph("mic"), "Microphone", controls.micVolume, !controls.on("mic"));
        return grouped(list.filter(r => r.title.toLowerCase().includes(typed.toLowerCase())));
    }

    function noteActions() {
        const entry = host.currentEntry;
        if (!entry) return host.query !== ""
            ? [{ hint: "Esc", label: "Clear the filter", primary: true, run: () => host.setQuery("") }]
            : [{ hint: "↵", label: Notifs.dnd ? "Turn off" : "Do Not Disturb", primary: true, run: () => Notifs.toggleDnd() }];
        const several = entry.items.length > 1;
        const enter = host.enterAction(entry);
        const list = [];
        if (enter) {
            const text = flat(enter.text);
            list.push({ hint: "↵", label: text && text.toLowerCase() !== "default" ? text : "Open", primary: true, sender: true, run: () => host.run(entry) });
        } else if (!entry.newest?.resident) {
            list.push({ hint: "↵", label: several ? "Dismiss newest" : "Dismiss", primary: true, run: () => several ? host.run(entry) : dismiss(entry) });
        }
        Notifs.buttonsOf(entry.newest).forEach((button, i) => {
            if (button.identifier !== enter?.identifier) list.push({ hint: host.query === "" ? `${i + 1}` : `Alt ${i + 1}`, label: flat(button.text), sender: true, run: () => host.run(entry, button) });
        });
        if (enter || several || entry.newest?.resident) list.push({ hint: "Del", label: several ? "Dismiss all" : "Dismiss", run: () => dismiss(entry) });
        return list;
    }

    function todoActions() {
        if (typed !== "") return [{ hint: "↵", label: newDue ? `Add for ${shortDate(newDue)}` : "Add without a date", primary: true, run: () => addTodo() }];
        if (!row) return [];
        const id = row.check;
        const list = [
            { hint: "↵", label: row.done ? "Not done" : "Done", primary: true, run: () => toggleTodo(id) },
            { hint: "Del", label: "Delete", key: Qt.Key_Delete, mods: 0, run: () => removeRow(row) }
        ];
        if (row.due) list.push({ hint: "Alt←→", label: "Move a day", key: Qt.Key_Right, mods: Qt.AltModifier, run: () => postpone(1) });
        return list;
    }

    function timerActions() {
        if (row?.kind === "running") return [
            { hint: "↵", label: ShellTimer.phase === "running" ? "Pause" : "Resume", primary: true, run: () => toggleTimer() },
            { hint: "⌃+", label: "Add 1 min", run: () => ShellTimer.add(60000) },
            { hint: "Del", label: "Stop", key: Qt.Key_Delete, mods: 0, run: () => ShellTimer.stop() }
        ];
        return row ? [{ hint: "↵", label: ShellTimer.phase === "idle" ? "Start" : "Start instead", primary: true, run: () => startTimer(row.ms) }] : [];
    }

    function controlActions() {
        if (!row || row.locked) return [];
        const id = row.key;
        const mixer = { hint: "⌃O", label: "Open mixer", key: Qt.Key_O, mods: Qt.ControlModifier, run: () => controls.openMixer() };
        if (id === "volume") return [{ hint: "↵", label: controls.muted ? "Unmute" : "Mute", primary: true, run: () => controls.toggleMute() }, mixer];
        if (id === "mic") return [{ hint: "↵", label: controls.on("mic") ? "Mute" : "Unmute", primary: true, run: () => controls.toggle("mic") }, mixer];
        if (id === "brightness") return [];
        const list = [{ hint: "↵", label: id === "screenshot" ? "Select an area" : controls.on(id) ? "Turn off" : "Turn on", primary: true, run: () => controls.toggle(id) }];
        if (["wifi", "bluetooth", "vpn"].includes(id)) list.push({ hint: "⌃O", label: "Settings", key: Qt.Key_O, mods: Qt.ControlModifier, run: () => controls.configure(id) });
        return list;
    }

    function shortDate(iso) {
        return dateOf(iso).toLocaleDateString(Qt.locale("de_DE"), "ddd d. MMM").replace(/\./, "").replace(/\.$/, "");
    }

    function setMode(id) {
        if (id === mode) return;
        setDay(Todos.today);
        mode = id;
        host.setQuery("");
        if (id === "agenda") chooseDay(Todos.today);
        swap.restart();
    }

    function cycle(step) {
        setMode(pages[(pages.findIndex(p => p.id === mode) + step + pages.length) % pages.length].id);
    }

    function pick(target) {
        if (!target) return;
        if (mode === "inbox") {
            host.select(target.entry);
            return;
        }
        picks = Object.assign({}, picks, { [mode]: target.key });
        if (mode === "agenda") setDay(target.due);
    }

    // after the rows have changed; until then the index can point at a neighbour
    function settle() {
        // also the row that is only selected because it is the first, or the next arrival takes its place
        if (row && (mode === "inbox" || mode === "agenda")) pick(row);
        plug.target = rowRepeater.itemAt(index);
        if (rowKey === shownKey) return;
        shownKey = rowKey;
        scrollAnim.stop();
        view.contentY = 0;
        if (mode === "inbox" && !openAnim.running) swap.restart();
        list.reveal();
    }

    function move(step) {
        pick(rows[Math.max(0, Math.min(rows.length - 1, index + step))]);
    }

    function clickRow(target, right) {
        if (right && mode === "controls") controls.configure(target.key);
        if (right || target.locked) return;
        pick(target);
        // a control is switched where it is clicked; the others wait for Enter or a double click
        if (mode === "controls" && target.meter === undefined) controls.toggle(target.key);
        host.focusKeys();
    }

    function runRow(target) {
        if (mode === "controls") clickRow(target, false);
        else actions.find(action => action.primary)?.run();
    }

    function removeRow(target) {
        if (mode === "inbox") {
            dismiss(target.entry);
            return;
        }
        if (target.key === row?.key) pick(rows[index + 1] ?? rows[index - 1]);
        Todos.remove(target.check);
    }

    // the selection moves on at once, so Delete can be pressed again while the row leaves
    function dismiss(entry) {
        const at = host.entries.findIndex(e => e.key === entry?.key);
        const item = rowRepeater.itemAt(at);
        if (!item || item.leaving) return;
        if (at === host.current) {
            const stays = i => !(rowRepeater.itemAt(i)?.leaving ?? true);
            let next = at + 1;
            while (next < host.entries.length && !stays(next)) next++;
            if (next >= host.entries.length) {
                next = at - 1;
                while (next >= 0 && !stays(next)) next--;
            }
            if (next >= 0) host.select(host.entries[next]);
        }
        item.leave(() => host.dismiss(entry));
    }

    function setDay(iso) {
        day = iso;
        if (iso) month = dateOf(iso).getFullYear() * 12 + dateOf(iso).getMonth();
    }

    // the selection follows, so the actions belong to what the stage shows
    function chooseDay(iso) {
        setDay(iso);
        picks = Object.assign({}, picks, { agenda: rows.find(r => r.due === iso)?.key ?? "" });
    }

    function addTodo() {
        const id = Todo.nextId(Todos.items);
        Todos.add(typed, newDue);
        picks = Object.assign({}, picks, { agenda: `todo ${id}` });
        host.setQuery("");
    }

    // sorted into another group, so the list may have to follow
    function toggleTodo(id) {
        Todos.toggle(id);
        Qt.callLater(list.reveal);
    }

    function postpone(days) {
        const due = Todo.addDays(row.due, days);
        const id = row.check;
        Todos.store(Todos.items.map(item => item.id === id ? Object.assign({}, item, { due }) : item));
        setDay(due);
        Qt.callLater(list.reveal);
    }

    function startTimer(ms) {
        ShellTimer.stop();
        ShellTimer.select(ms);
        ShellTimer.start();
        host.setQuery("");
        picks = Object.assign({}, picks, { timer: "running" });
    }

    function toggleTimer() {
        if (ShellTimer.phase === "running") ShellTimer.pause();
        else ShellTimer.start();
    }

    function setLevel(id, value) {
        if (id === "volume") controls.setVolume(value);
        else if (id === "mic") controls.setMicVolume(value);
        else if (id === "brightness") controls.setBrightness(value);
    }

    function keyPressed(event) {
        const key = event.key;
        const mods = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier);
        const enter = key === Qt.Key_Return || key === Qt.Key_Enter;
        const shared = mode === "inbox";

        if (key === Qt.Key_Tab && mods === 0) cycle(1);
        else if (key === Qt.Key_Backtab || key === Qt.Key_Tab) cycle(-1);
        else if (shared && key === Qt.Key_Delete && mods === 0) dismiss(host.currentEntry);
        else if (shared && key === Qt.Key_PageDown) view.scroll(0.8);
        else if (shared && key === Qt.Key_PageUp) view.scroll(-0.8);
        else if (enter && mods === 0 && (!shared || !host.enterAction(host.currentEntry))) actions.find(action => action.primary)?.run();
        else if (shared || key === Qt.Key_Escape || (mods === Qt.ControlModifier && key === Qt.Key_D)) return false;
        else if (key === Qt.Key_Down || (mods === Qt.ControlModifier && key === Qt.Key_J)) move(1);
        else if (key === Qt.Key_Up || (mods === Qt.ControlModifier && key === Qt.Key_K)) move(-1);
        else if (!pageKey(key, mods)) {
            const action = typed === "" || mods !== 0 ? actions.find(a => a.key === key && a.mods === mods) : undefined;
            if (action) action.run();
            // the rest is typed into the host's field, whose caret stays at the end
            else event.accepted = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Home, Qt.Key_End].includes(key);
        }
        return true;
    }

    function pageKey(key, mods) {
        const step = key === Qt.Key_Left ? -1 : key === Qt.Key_Right ? 1 : 0;
        if (mode === "agenda") {
            if (step !== 0 && mods === 0) chooseDay(Todo.addDays(day || Todos.today, day ? step : 0));
            else if (step < 0 && mods === Qt.AltModifier && row?.due) postpone(-1);
            else if (key === Qt.Key_PageUp) month -= 1;
            else if (key === Qt.Key_PageDown) month += 1;
            else if (key === Qt.Key_Home) chooseDay(Todos.today);
            else if (key === Qt.Key_Backspace && host.query === "") chooseDay("");
            else if (key === Qt.Key_Delete && mods === Qt.ShiftModifier) Todos.clearDone();
            else return false;
            return true;
        }
        if (mode === "timer") {
            const preset = presets[key - Qt.Key_1];
            if (mods === Qt.AltModifier && preset) startTimer(preset * 60000);
            else if (mods & Qt.ControlModifier && (key === Qt.Key_Plus || key === Qt.Key_Equal) && ShellTimer.phase !== "idle") ShellTimer.add(60000);
            else return false;
            return true;
        }
        if (step === 0 || row?.meter === undefined) return false;
        setLevel(row.key, Math.max(0, Math.min(1, row.meter + step * 0.05)));
        return true;
    }

    onRowKeyChanged: Qt.callLater(settle)

    Connections {
        target: root.host

        function onClosingChanged() {
            if (!root.host.closing) return;
            openAnim.stop();
            closeAnim.start();
        }
    }

    // typing narrows the list, but the sheet keeps its size
    Binding {
        target: root
        property: "sheetTarget"
        value: root.need
        when: root.host.query === ""
        restoreMode: Binding.RestoreNone
    }

    Behavior on sheetHeight {
        enabled: !openAnim.running
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Item {
        id: sheet

        x: root.width - root.g.sheet
        y: root.g.top
        width: root.g.sheet
        height: root.sheetHeight

        // of list and rail, under the stage
        RectangularShadow {
            x: list.x + listShift.x
            width: root.g.list + root.g.rail + 60
            height: parent.height
            radius: 26
            blur: 70
            offset: Qt.vector2d(-8, 10)
            color: Qt.alpha(Theme.crust, Theme.light ? 0.45 : 0.6)
        }

        Rectangle {
            id: stage

            readonly property real stepAbove: Math.max(0, Math.min(26, y))
            readonly property real stepBelow: Math.max(0, Math.min(26, sheet.height - y - height))

            y: root.stageY
            z: 1
            width: root.g.stage
            height: root.stageHeight
            color: root.stageBg
            topLeftRadius: 26
            bottomLeftRadius: 26
            transform: Translate {
                id: stageShift

                x: root.g.sheet + 120
            }

            Behavior on height {
                enabled: !openAnim.running
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            Behavior on y {
                enabled: !openAnim.running
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            // where the list goes on above or below, the stage runs into it
            Fillet {
                x: parent.width - width
                y: -height
                visible: size > 0
                size: stage.stepAbove
                color: root.stageBg
            }

            Fillet {
                x: parent.width - width
                y: parent.height
                visible: size > 0
                size: stage.stepBelow
                below: true
                color: root.stageBg
            }

            RectangularShadow {
                z: -1
                width: parent.width + 60
                height: parent.height
                radius: 26
                blur: 70
                offset: Qt.vector2d(-8, 10)
                color: Qt.alpha(Theme.crust, Theme.light ? 0.45 : 0.6)
            }

            Rectangle {
                x: -1
                y: 26
                width: 1
                height: parent.height - 52
                color: Qt.alpha(Base16.base03, 0.7)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }

            Item {
                id: content

                property real drift: -36

                width: parent.width
                height: parent.height
                opacity: 0
                transform: Translate { x: content.drift }

                Flickable {
                    id: view

                    readonly property real below: foot.height + (liveStrip.empty ? 0 : liveStrip.height + 24) + 12
                    // once the stage has grown
                    readonly property bool overflows: contentHeight > root.stageHeight - y - below + 1

                    function scroll(pages) {
                        scrollAnim.to = Math.max(0, Math.min(contentHeight - height, contentY + pages * height));
                        if (overflows) scrollAnim.restart();
                    }

                    x: root.g.pad
                    y: root.g.pad
                    width: root.contentWidth
                    height: parent.height - y - below
                    contentWidth: width
                    contentHeight: page.height
                    clip: contentHeight > height + 1
                    interactive: overflows
                    boundsBehavior: Flickable.StopAtBounds

                    NumberAnimation on contentY {
                        id: scrollAnim

                        running: false
                        duration: 200
                        easing.type: Easing.OutCubic
                    }

                    Loader {
                        id: page

                        width: root.contentWidth
                        sourceComponent: ({ inbox: inboxPage, agenda: agendaPage, timer: timerPage, controls: controlsPage })[root.mode]
                    }
                }

                // more below: the text fades out at the lower edge
                Rectangle {
                    x: view.x
                    y: view.y + view.height - height
                    width: view.width
                    height: 48
                    opacity: view.overflows && !view.atYEnd ? 1 : 0
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(root.stageBg, 0) }
                        GradientStop { position: 1; color: root.stageBg }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }
                }
            }

            LiveStrip {
                id: liveStrip

                x: root.g.pad
                y: foot.y - height - 24
                sc: root
            }

            Item {
                id: foot

                y: parent.height - height
                width: parent.width
                height: Math.max(actionFlow.implicitHeight, root.g.compact ? 40 : 46) + (root.g.compact ? 26 : 38)

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Flow {
                    id: actionFlow

                    x: root.g.pad
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.contentWidth
                    spacing: root.g.compact ? 8 : 12

                    Repeater {
                        model: root.actions

                        delegate: Rectangle {
                            id: act

                            required property var modelData
                            readonly property color fill: modelData.primary ? root.stageBg : Base16.base02

                            width: actLabel.x + actLabel.width + (root.g.compact ? 10 : 18)
                            height: root.g.compact ? 40 : 46
                            radius: 12
                            color: actMouse.containsMouse ? Qt.tint(fill, Qt.alpha(Theme.fg, 0.07)) : fill
                            border.width: modelData.primary ? 2 : 0
                            border.color: root.accent

                            Kbd {
                                id: actKey

                                x: root.g.compact ? 6 : 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: act.modelData.hint
                                lip: false
                                fill: act.modelData.primary ? root.accent : root.stageBg
                                ink: act.modelData.primary ? Theme.onAccent : root.dim
                            }

                            Txt {
                                id: actLabel

                                x: actKey.x + actKey.width + (root.g.compact ? 7 : 12)
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, root.contentWidth * 0.6)
                                text: act.modelData.label
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: root.g.compact ? 14 : 15
                                font.weight: act.modelData.primary ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                id: actMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    act.modelData.run();
                                    root.host.focusKeys();
                                }
                            }
                        }
                    }
                }

                Txt {
                    anchors {
                        right: parent.right
                        rightMargin: root.g.pad
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.rows.length > 1 && !root.g.compact && actionFlow.childrenRect.width + implicitWidth + 40 < root.contentWidth
                    text: root.index < 0 ? "" : `${root.index + 1} of ${root.rows.length}`
                    font.pixelSize: 14
                    font.weight: Font.Normal
                    color: root.dim
                }
            }
        }

        Rectangle {
            id: list

            function reveal() {
                if (root.index < 0) return;
                // counted, because the rows may still be on their way
                const ends = [0];
                for (let i = 0; i < rowRepeater.count; i++) ends.push(ends[i] + (rowRepeater.itemAt(i)?.height ?? 0));
                const most = ends[rowRepeater.count] + 24 - rowView.room;
                // clear of the fade at the lower edge
                const lowest = rowColumn.y + ends[root.index + 1] + 48 - rowView.room;
                rowView.contentY = Math.max(0, Math.min(most, ends[root.index], Math.max(rowView.contentY, lowest)));
            }

            x: root.g.stage
            z: 2
            width: root.g.list
            height: parent.height
            topLeftRadius: stage.stepAbove
            bottomLeftRadius: stage.stepBelow
            color: root.listBg
            transform: Translate {
                id: listShift

                x: root.g.rail + root.g.list
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }

            Item {
                width: parent.width
                height: root.g.head

                Glyph {
                    id: lens

                    x: root.g.lpad
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.mode === "agenda" || root.mode === "timer" ? "\u{F0415}" : "\u{F0349}"
                    size: root.g.compact ? 22 : 26
                    color: root.dim
                }

                Txt {
                    id: query

                    anchors {
                        left: lens.right
                        leftMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    width: Math.min(implicitWidth, count.x - x - 24)
                    text: root.host.query || (root.mode !== "agenda" ? root.pages.find(p => p.id === root.mode).hint : root.newDue ? `New to-do for ${root.shortDate(root.newDue)}` : "New to-do, no date")
                    textFormat: Text.PlainText
                    elide: root.host.query ? Text.ElideLeft : Text.ElideRight
                    font.pixelSize: root.host.query ? root.g.query : root.g.compact ? 16 : 21
                    font.weight: root.host.query ? Font.Medium : Font.Normal
                    color: root.host.query ? Theme.fg : root.dim
                }

                Rectangle {
                    x: query.x + (root.host.query ? query.width + 3 : -6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: root.g.compact ? 26 : 34
                    radius: 2
                    color: root.accent
                }

                Txt {
                    id: count

                    readonly property int open: Todos.sorted.filter(item => !item.done).length

                    anchors {
                        right: parent.right
                        rightMargin: root.g.lpad
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.mode === "agenda" ? `${open} open`
                        : root.mode === "timer" ? (ShellTimer.phase === "idle" ? "" : ShellTimer.phase)
                        : root.mode === "controls" ? `${root.rows.length}`
                        : root.host.query !== "" ? `${root.rows.length} found`
                        : Notifs.count > 0 ? `${Notifs.count} from ${Notifs.groups.length} ${Notifs.groups.length === 1 ? "app" : "apps"}`
                        : ""
                    font.pixelSize: root.g.compact ? 13 : 15
                    font.weight: Font.Normal
                    color: root.dim
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }
            }

            Item {
                id: body

                y: root.g.head + (quick.visible ? quick.implicitHeight : 0)
                width: parent.width
                height: parent.height - y - root.g.navH
                clip: true

                Flickable {
                    id: rowView

                    // once the sheet has grown
                    readonly property real room: root.sheetTarget - body.y - root.g.navH
                    readonly property bool overflows: contentHeight > room + 1

                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: rowColumn.height + 24
                    interactive: overflows
                    boundsBehavior: Flickable.StopAtBounds

                    Behavior on contentY {
                        enabled: !rowView.moving
                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }

                    // the selected row is plugged into the stage
                    Plug {
                        id: plug

                        property Item target: null

                        y: target ? rowColumn.y + target.y + target.heading : 0
                        width: root.g.list
                        height: target?.body ?? 0
                        visible: target !== null
                        color: root.accent
                        spine: true
                        spineColor: root.accent
                        fillet: root.g.R
                        transform: Scale {
                            origin.x: plug.width / 2
                            xScale: -1
                        }

                        Behavior on y {
                            enabled: !openAnim.running
                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }

                        Behavior on height {
                            enabled: !openAnim.running
                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }
                    }

                    Column {
                        id: rowColumn

                        y: 12
                        width: root.g.list
                        move: Transition {
                            NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                        }

                        Repeater {
                            id: rowRepeater

                            model: KeyedModel {
                                items: root.rows
                            }

                            delegate: ListRow {
                                sc: root
                            }
                        }
                    }
                }

                Column {
                    id: emptyNote

                    x: root.g.lpad
                    width: parent.width - 2 * x
                    visible: root.rows.length === 0
                    topPadding: root.g.compact ? 28 : 40
                    bottomPadding: root.g.compact ? 28 : 40
                    spacing: 12

                    Glyph {
                        text: root.mode === "agenda" ? "\u{F012C}" : root.mode === "inbox" && root.host.query === "" ? (Notifs.dnd ? "\u{F009B}" : "\u{F009A}") : "\u{F0349}"
                        size: root.g.compact ? 44 : 56
                        color: Base16.base03
                    }

                    Txt {
                        topPadding: 6
                        text: root.mode === "agenda" ? "Nothing to do"
                            : root.mode === "timer" ? "Not a time"
                            : root.host.query !== "" ? "Nothing matches"
                            : "No notifications"
                        font.pixelSize: root.g.compact ? 17 : 20
                        font.weight: Font.DemiBold
                    }

                    Txt {
                        width: parent.width
                        text: root.mode === "agenda" ? "Type to add one. It is due on the day chosen in the calendar."
                            : root.mode === "timer" ? "45 is minutes, 1:30 is minutes and seconds."
                            : root.host.query !== "" ? "Esc clears the filter."
                            : Notifs.dnd ? "Pop-ups are paused. Anything that arrives still lands here, and critical ones pop up anyway."
                            : "Anything that arrives lands here."
                        wrapMode: Text.Wrap
                        lineHeight: 1.2
                        font.pixelSize: root.g.compact ? 14 : 15
                        font.weight: Font.Normal
                        color: root.dim
                    }
                }

                Rectangle {
                    y: parent.height - height
                    width: parent.width
                    height: 40
                    opacity: rowView.overflows && !rowView.atYEnd ? 1 : 0
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(root.listBg, 0) }
                        GradientStop { position: 1; color: root.listBg }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }
                }
            }

            // the controls page lists the same toggles as rows
            QuickStrip {
                id: quick

                y: root.g.head
                width: parent.width
                visible: root.mode !== "controls"
                sc: root
            }

            Item {
                y: parent.height - root.g.navH
                width: parent.width
                height: root.g.navH

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Row {
                    x: root.g.lpad
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Repeater {
                        model: {
                            const compact = root.g.compact;
                            const select = [["↑", ""], ["↓", "select"]];
                            const sideways = label => [["←", ""], ["→", label]];
                            if (root.rows.length === 0) return [["Tab", "page"], ["Esc", root.host.query !== "" ? "clear" : "close"]];
                            // the key that clears takes the room of one hint
                            if (root.mode === "agenda") return (clearKey.visible ? [] : select).concat(sideways("day"), compact ? [] : [["⌫", "no date"]]);
                            if (root.mode === "controls") return select.concat(sideways("adjust"), compact ? [] : [["Tab", "page"]]);
                            if (root.mode === "inbox" && view.overflows) return (compact ? [] : select).concat([["PgDn", "read on"]]);
                            return select.concat(compact && clearKey.visible ? [] : [["Tab", "page"]]);
                        }

                        delegate: Row {
                            id: legend

                            required property var modelData

                            spacing: 8
                            rightPadding: modelData[1] ? 10 : 0

                            Kbd {
                                text: legend.modelData[0]
                            }

                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: text !== ""
                                text: legend.modelData[1]
                                font.pixelSize: 13
                                font.weight: Font.Normal
                                color: root.dim
                            }
                        }
                    }
                }

                Rectangle {
                    id: clearKey

                    readonly property bool done: root.mode === "agenda"

                    anchors {
                        right: parent.right
                        rightMargin: root.g.lpad
                        verticalCenter: parent.verticalCenter
                    }
                    visible: done ? Todos.items.some(item => item.done) : root.mode === "inbox" && root.rows.length > 0
                    width: clearRow.implicitWidth + 20
                    height: 36
                    radius: 10
                    color: clearMouse.containsMouse ? Qt.tint(root.raised, Qt.alpha(Theme.fg, 0.08)) : root.raised

                    Row {
                        id: clearRow

                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            text: clearKey.done ? "Clear done" : root.host.query !== "" ? "Clear found" : "Clear all"
                            font.pixelSize: 13
                        }

                        Kbd {
                            text: "⇧Del"
                        }
                    }

                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: clearKey.done ? Todos.clearDone() : root.host.clear()
                    }
                }
            }
        }

        Rectangle {
            id: rail

            x: root.g.stage + root.g.list
            z: 3
            width: root.g.rail
            height: parent.height
            color: root.railBg
            transform: Translate {
                id: railShift

                x: root.g.rail
            }

            Fillet {
                x: parent.width - width
                y: parent.height
                size: root.g.R
                below: true
                color: root.railBg
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.host.focusKeys()
            }

            // the open page is cut from the list colour and merges into the column
            Plug {
                id: tab

                y: 18 + root.pages.findIndex(p => p.id === root.mode) * root.g.modeH
                width: parent.width
                height: root.g.modeH
                color: root.listBg
                inset: root.g.compact ? 6 : 10
                fillet: root.g.R - 2
                transform: Scale {
                    origin.x: tab.width / 2
                    xScale: -1
                }

                Behavior on y {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            Repeater {
                model: root.pages

                delegate: Item {
                    id: pageTab

                    required property var modelData
                    required property int index
                    readonly property bool active: root.mode === modelData.id
                    readonly property bool counting: modelData.id === "timer" && ShellTimer.phase !== "idle"

                    y: 18 + index * root.g.modeH
                    width: parent.width
                    height: root.g.modeH

                    Column {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: root.g.compact ? -3 : -5
                        spacing: 7

                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: pageTab.modelData.glyph
                            size: root.g.compact ? 24 : 28
                            color: pageTab.active ? root.accent : tabMouse.containsMouse ? Theme.fg : root.dim
                        }

                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: pageTab.counting ? root.timerClock : pageTab.modelData.label
                            font.pixelSize: pageTab.counting ? 12 : 11
                            font.weight: pageTab.counting ? Font.Bold : Font.Normal
                            color: pageTab.active || pageTab.counting || tabMouse.containsMouse ? Theme.fg : root.dim
                        }
                    }

                    MouseArea {
                        id: tabMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.setMode(pageTab.modelData.id)
                    }
                }
            }

            Rectangle {
                x: root.g.compact ? 16 : 22
                y: shelfColumn.y - 20
                width: parent.width - 2 * x
                height: 1
                visible: root.shelf.length > 0
                color: Theme.light ? Base16.base04 : Base16.base02
            }

            // one key per app with something in the list; it filters to that app
            Column {
                id: shelfColumn

                y: 18 + root.pages.length * root.g.modeH + 42
                width: parent.width

                Repeater {
                    model: KeyedModel {
                        items: root.shelf
                    }

                    delegate: Item {
                        id: dock

                        required property var modelData
                        readonly property bool active: root.typed !== "" && root.typed.toLowerCase() === modelData.name.toLowerCase()
                        readonly property bool critical: modelData.items.some(n => n?.urgency === 2)

                        width: root.g.rail
                        height: root.g.shH

                        Rectangle {
                            x: root.g.compact ? 8 : 12
                            width: parent.width - 2 * x
                            height: parent.height
                            radius: 14
                            visible: dock.active || dockMouse.containsMouse
                            color: dock.active ? root.raised : Qt.tint(root.railBg, Qt.alpha(Theme.fg, 0.06))
                        }

                        Rectangle {
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            visible: dock.active
                            width: 5
                            height: 26
                            topLeftRadius: 4
                            bottomLeftRadius: 4
                            color: root.accent
                        }

                        IconImage {
                            id: dockIcon

                            anchors.centerIn: parent
                            implicitSize: root.g.shI
                            source: root.iconOf(dock.modelData.items[0]) || root.pictureOf(dock.modelData.items[0])
                        }

                        Glyph {
                            anchors.centerIn: parent
                            visible: dockIcon.source.toString() === ""
                            text: "\u{F009A}"
                            size: root.g.shI * 0.8
                            color: root.dim
                        }

                        Rectangle {
                            x: dockIcon.x + dockIcon.width + 12 - width
                            y: dockIcon.y - 10
                            visible: dock.critical || dock.modelData.items.length > 1
                            width: Math.max(26, badge.implicitWidth + 14)
                            height: 26
                            radius: 13
                            color: dock.critical ? Theme.stCritical : dock.active ? Base16.base03 : root.raised
                            border.width: 3
                            border.color: dock.active ? root.raised : root.railBg

                            Txt {
                                id: badge

                                anchors.centerIn: parent
                                text: dock.critical ? "!" : dock.modelData.items.length
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: dock.critical ? Base16.base00 : Theme.fg
                            }
                        }

                        MouseArea {
                            id: dockMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.host.setQuery(dock.active ? "" : dock.modelData.name)
                        }
                    }
                }
            }

            Column {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 20
                }
                spacing: 6

                Kbd {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Tab"
                    fill: root.raised
                }

                Glyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "\u{F04E1}"
                    size: 16
                    color: root.dim
                }
            }

            MouseArea {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 76
                onClicked: root.cycle(1)
            }
        }
    }

    Component {
        id: inboxPage

        InboxStage { sc: root }
    }

    Component {
        id: agendaPage

        AgendaStage { sc: root }
    }

    Component {
        id: timerPage

        TimerStage { sc: root }
    }

    Component {
        id: controlsPage

        ControlsStage { sc: root }
    }

    // the sheet unfolds column by column from the edge: rail, list from under it, stage last
    ParallelAnimation {
        id: openAnim

        running: true

        NumberAnimation { target: railShift; property: "x"; to: 0; duration: 220; easing.type: Easing.OutQuint }

        SequentialAnimation {
            PauseAnimation { duration: 40 }
            NumberAnimation { target: listShift; property: "x"; to: 0; duration: 260; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: stageShift; property: "x"; to: 0; duration: 300; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }

            ParallelAnimation {
                NumberAnimation { target: content; property: "opacity"; to: 1; duration: 220 }
                NumberAnimation { target: content; property: "drift"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            }
        }
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation { target: stageShift; property: "x"; to: root.g.sheet + 120; duration: 170; easing.type: Easing.InCubic }

        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation { target: listShift; property: "x"; to: root.g.rail + root.g.list; duration: 160; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: railShift; property: "x"; to: root.g.rail + root.g.R; duration: 150; easing.type: Easing.InCubic }
        }
    }

    // a new selection drifts in on the stage
    ParallelAnimation {
        id: swap

        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 120 }
        NumberAnimation { target: content; property: "drift"; from: -14; to: 0; duration: 140; easing.type: Easing.OutCubic }
    }
}
