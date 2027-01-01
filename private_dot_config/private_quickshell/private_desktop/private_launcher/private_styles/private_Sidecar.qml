import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../Match.js" as Match
import "sidecar"
import "sidecar/crop.js" as Crop

// A sheet docked to the left edge below the bar: mode rail, result column and a preview stage.
// The selected row plugs into the stage; the stage shows the selection once it rests.
Item {
    id: root

    required property var host
    readonly property var screen: host.screen
    // only calc entries: right after a mode switch Sources can still hold the previous mode's shelf
    readonly property var calcHistory: host.sources.shelfItems.filter(item => item.kind === "calc")
    readonly property real sw: screen?.width ?? 1920
    readonly property real sh: screen?.height ?? 1080
    // the mockup's measures, drawn 1:1 for 5120x1440 and for the laptop's 2048x1280 logical
    readonly property var g: {
        const compact = sw < 3000;
        const m = compact
            ? { rail: 74, list: 520, stage: 940, pad: 44, rowH: 60, head: 100, foot: 72, navH: 54, modeH: 72, shH: 56, shI: 34, R: 16, cellH: 68, resH: 84, heroI: 116, titleS: 104, thumbW: 852, thumbH: 460, query: 26 }
            : { rail: 88, list: 640, stage: 1512, pad: 64, rowH: 70, head: 116, foot: 84, navH: 60, modeH: 78, shH: 64, shI: 40, R: 18, cellH: 84, resH: 96, heroI: 168, titleS: 168, thumbW: 960, thumbH: 600, query: 30 };
        m.compact = compact;
        // about three quarters of a narrow screen at most
        m.stage = Math.min(m.stage, Math.floor(sw * 0.75) - m.rail - m.list);
        m.top = Theme.railMarginTop + Theme.railHeight + 12;
        m.height = sh - m.top;
        m.sheet = m.rail + m.list + m.stage;
        m.body = m.height - m.head - m.navH;
        return m;
    }
    // three matte tones stepping lighter from the screen edge; light themes need wider steps
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color stageBg: Base16.base00
    readonly property color card: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02
    readonly property color accent: Theme.accClock
    readonly property color dim: Theme.fgDim
    readonly property string mode: host.tabMode
    readonly property var items: host.sources.items
    readonly property int pageSize: mode === "emoji" ? Math.max(1, Math.floor((g.body - 12) / g.cellH)) * 7 : Math.max(1, Math.floor((g.body - 12) / g.rowH))
    readonly property var stageFiles: ({ app: "AppStage.qml", window: "WindowStage.qml", clip: "ClipStage.qml", emoji: "EmojiStage.qml", calc: "CalcStage.qml" })
    readonly property var actions: actionsFor(shown)
    // the item on the stage; it follows the selection once that rests
    property var shown: null
    // a Shot in the current preview that wants the screen capture
    property Item shotSlot: null
    // niri gives a screen position to floating windows only, so only then is the screen captured
    property bool wantsCapture: false
    property bool opened: false
    readonly property int closeDuration: 240

    function setQuery(text) {
        search.text = text;
        search.forceActiveFocus();
    }

    // matched letters bold and underlined, so they still read in the muted themes
    function mark(text, selected) {
        return Match.highlight(text ?? "", host.sources.query, selected ? Theme.onAccent : Base16.base08)
            .replace(/<font /g, "<u><b><font ").replace(/<\/font>/g, "</font></b></u>");
    }

    // cliphist lists images as "[[ binary data 1.4 MiB png 1600x450 ]]"
    function imageInfo(item) {
        const m = item.title.match(/binary data ([\d.]+ \w+) (\w+) (\d+)x(\d+)/);
        return m ? { size: m[1], format: m[2].toUpperCase(), width: m[3], height: m[4] } : { size: "", format: "", width: "?", height: "?" };
    }

    // the engine's string iterator walks UTF-16 units, so astral code points are joined by hand
    function codePoints(text) {
        const points = [];
        for (let i = 0; i < text.length; i++) {
            const point = text.codePointAt(i);
            points.push(point);
            if (point > 0xFFFF) i++;
        }
        return points;
    }

    function appName(appId) {
        return DesktopEntries.heuristicLookup(appId)?.name ?? appId;
    }

    function windowInfo(toplevel) {
        const niri = Niri.active && toplevel ? Crop.niriWindow(toplevel, Niri.windows) : null;
        const workspace = niri ? Niri.workspaces.find(w => w.id === niri.workspace_id) ?? null : null;
        const rect = niri && capture.hasContent ? Crop.windowRect(niri, Niri.workspaces, screen?.name ?? "", sw, sh) : null;
        return { niri, workspace, rect };
    }

    function windowFacts(toplevel) {
        const info = windowInfo(toplevel);
        const facts = [["App", toplevel.appId]];
        if (info.workspace) facts.push(["Workspace", `${info.workspace.name ?? info.workspace.idx}`]);
        const column = info.niri?.layout?.pos_in_scrolling_layout;
        if (column) {
            const columns = Math.max(...Niri.windows.filter(w => w.workspace_id === info.niri.workspace_id).map(w => w.layout?.pos_in_scrolling_layout?.[0] ?? 0));
            facts.push(["Column", `${column[0]} of ${columns}`]);
        } else if (info.niri?.is_floating) {
            facts.push(["Column", "floating"]);
        }
        const size = info.niri?.layout?.window_size;
        if (size) facts.push(["Size", `${size[0]} × ${size[1]}`]);
        return facts;
    }

    function windowReason(toplevel) {
        if (!Niri.active) return "No preview without niri";
        const info = windowInfo(toplevel);
        if (!info.workspace) return "niri does not list this window";
        if (info.workspace.output !== screen?.name) return `On ${info.workspace.output}`;
        if (!info.workspace.is_active) return `On workspace ${info.workspace.name ?? info.workspace.idx}, not on screen`;
        if (info.niri.layout?.pos_in_scrolling_layout) return "niri gives no screen position for tiled windows";
        if (!capture.hasContent) return "The screen capture failed";
        return "Mostly off screen";
    }

    // through Sources.launch, so actions leave this service's cgroup like apps do
    function runAction(entry, action) {
        host.sources.launch({ id: entry.id, workingDirectory: entry.workingDirectory, runInTerminal: entry.runInTerminal, command: action.command });
        host.close();
    }

    function copy(text) {
        Quickshell.execDetached([Tools.copy, text]);
    }

    // the stage's action bar; the first runs on Enter through the host, the rest have their own keys
    function actionsFor(item) {
        if (!item) return [];
        const primary = label => ({ hint: "↵", label, primary: true, run: () => host.run(item) });
        switch (item.kind) {
        case "app":
            return [primary("Open")].concat(item.entry.actions.slice(0, 9).map((action, i) => ({
                hint: `Alt ${i + 1}`, key: Qt.Key_1 + i, mods: Qt.AltModifier, label: action.name,
                run: () => runAction(item.entry, action)
            })));
        case "window":
            return [primary("Focus"), { hint: "⌃W", key: Qt.Key_W, mods: Qt.ControlModifier, label: "Close window", run: () => item.toplevel.close() }];
        case "clip":
            return [primary("Copy")];
        case "emoji":
            return [primary("Copy"), {
                hint: "⌃U", key: Qt.Key_U, mods: Qt.ControlModifier, label: "Copy code points",
                run: () => {
                    copy(codePoints(item.glyph).map(p => `U+${p.toString(16).toUpperCase().padStart(4, "0")}`).join(" "));
                    host.close();
                }
            }];
        case "calc": {
            const value = Number(item.title.replace(/[\s,]/g, ""));
            const list = [primary(`Copy ${item.title.length > 14 ? "result" : item.title}`), {
                hint: "⌃E", key: Qt.Key_E, mods: Qt.ControlModifier, label: "Copy expression",
                run: () => {
                    copy(host.query.trim());
                    host.close();
                }
            }];
            if (Number.isSafeInteger(value)) list.push({
                hint: "⌃X", key: Qt.Key_X, mods: Qt.ControlModifier, label: "Copy as hex",
                run: () => {
                    copy(`${value < 0 ? "-" : ""}0x${Math.abs(value).toString(16).toUpperCase()}`);
                    host.close();
                }
            });
            const history = root.calcHistory;
            if (history.length > 0) list.push({ hint: `Alt 1–${Math.min(9, history.length)}`, label: "Recall", run: () => host.pick(history[0]) });
            return list;
        }
        }
        return [];
    }

    function present(item) {
        const url = item ? Qt.resolvedUrl(`sidecar/${stageFiles[item.kind]}`) : "";
        if (item && stageLoader.item && stageLoader.source.toString() === url.toString()) stageLoader.item.item = item;
        else if (item) stageLoader.setSource(url, { sc: root, item });
        else stageLoader.source = "";
        shown = item;
        if (opened) swap.restart();
    }

    function open() {
        if (opened || host.closing) return;
        opened = true;
        openAnim.start();
    }

    function keyPressed(event) {
        const mods = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier);
        if (mode === "calc" && mods === Qt.AltModifier && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            const entry = root.calcHistory[event.key - Qt.Key_1];
            if (entry) host.pick(entry);
            event.accepted = true;
            return;
        }
        const action = actionsFor(host.currentItem).find(a => a.key !== undefined && a.key === event.key && a.mods === mods);
        if (action) {
            action.run();
            event.accepted = true;
            return;
        }
        // the emoji grid moves by rows on Up and Down
        if (mode === "emoji") {
            const ctrl = mods === Qt.ControlModifier;
            const step = event.key === Qt.Key_Left && mods === 0 ? -1
                : event.key === Qt.Key_Right && mods === 0 ? 1
                : (event.key === Qt.Key_Up && mods === 0) || (ctrl && event.key === Qt.Key_K) ? -7
                : (event.key === Qt.Key_Down && mods === 0) || (ctrl && event.key === Qt.Key_J) ? 7 : 0;
            if (step !== 0) {
                host.move(step);
                event.accepted = true;
                return;
            }
        }
        host.handleKey(event, pageSize);
    }

    Component.onCompleted: {
        search.forceActiveFocus();
        present(host.currentItem);
        wantsCapture = Niri.active && Niri.windows.some(w => w.is_floating && Niri.workspaces.some(ws => ws.id === w.workspace_id && ws.is_active && ws.output === screen?.name));
        // the screen is captured before the sheet shows, so the capture never holds the launcher
        if (!wantsCapture) open();
    }

    Connections {
        target: root.host

        function onCurrentItemChanged() {
            rest.restart();
        }

        function onClosingChanged() {
            if (!root.host.closing) return;
            openAnim.stop();
            closeAnim.start();
        }
    }

    Timer {
        id: rest

        interval: 60
        onTriggered: if (root.host.currentItem !== root.shown) root.present(root.host.currentItem)
    }

    // never waits long for a capture that does not come
    Timer {
        running: root.wantsCapture && !root.opened
        interval: 300
        onTriggered: root.open()
    }

    // off screen until a Shot takes it; the one frame is what every window crop cuts from
    Item {
        id: holder

        x: -2 * root.sw
        width: root.sw
        height: root.sh
    }

    ScreencopyView {
        id: capture

        readonly property var rect: root.shotSlot?.rect ?? null
        readonly property real fit: rect ? root.shotSlot.width / rect.width : 1

        parent: rect ? root.shotSlot.contentItem : holder
        x: rect ? -rect.x * fit : 0
        y: rect ? -rect.y * fit : 0
        width: root.sw * fit
        height: root.sh * fit
        captureSource: root.wantsCapture ? root.screen : null
        live: false
        onHasContentChanged: if (hasContent) root.open()
        onStopped: root.open()
    }

    Rectangle {
        id: dim

        anchors.fill: parent
        visible: root.host.dimmed
        opacity: 0
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop { position: 0; color: Qt.alpha(Theme.crust, 0.82) }
            GradientStop { position: Math.min(0.95, (root.g.sheet + 40) / Math.max(1, root.width)); color: Qt.alpha(Theme.crust, 0.64) }
            GradientStop { position: 1; color: Qt.alpha(Theme.crust, 0.4) }
        }
    }

    Item {
        id: sheet

        y: root.g.top
        width: root.g.sheet
        height: root.g.height

        Rectangle {
            id: stage

            x: root.g.rail + root.g.list
            z: 1
            width: root.g.stage
            height: parent.height
            color: root.stageBg
            topRightRadius: 26
            transform: Translate {
                id: stageShift

                x: -(root.g.sheet + 140)
            }

            // a soft shadow onto the dimmed desktop, and a hairline edge
            Rectangle {
                x: parent.width
                width: 120
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop { position: 0; color: Qt.alpha(Theme.crust, Theme.light ? 0.3 : 0.55) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.crust, 0) }
                }
            }

            Rectangle {
                x: parent.width
                y: 26
                width: 1
                height: parent.height - 26
                color: Qt.alpha(Base16.base03, 0.7)
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                id: content

                property real drift: 36

                x: root.g.pad
                y: root.g.pad
                width: parent.width - 2 * root.g.pad
                height: parent.height - root.g.foot - root.g.pad - (root.g.compact ? 28 : 40)
                opacity: 0
                clip: true
                transform: Translate { x: content.drift }

                Loader {
                    id: stageLoader

                    anchors.fill: parent
                }

                Column {
                    anchors.centerIn: parent
                    visible: !root.shown
                    spacing: 20

                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.host.modes.find(m => m.id === root.mode)?.glyph ?? ""
                        size: root.g.compact ? 96 : 132
                        color: Qt.alpha(root.dim, 0.35)
                    }

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.host.sources.emptyText
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.compact ? 22 : 26
                        color: root.dim
                    }

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.mode === "calc"
                            ? (root.calcHistory.length > 0 ? "Alt 1 to 5 recall a saved calculation" : "")
                            : root.host.query.trim() && !(results.footerItem?.visible ?? false) ? "Tab tries the next mode" : ""
                        textFormat: Text.PlainText
                        font.pixelSize: 15
                        font.weight: Font.Normal
                        color: Base16.overlay0
                    }
                }
            }

            Item {
                y: parent.height - root.g.foot
                width: parent.width
                height: root.g.foot

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Row {
                    id: actionBar

                    x: root.g.pad
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    opacity: content.opacity

                    Repeater {
                        model: root.actions

                        delegate: Rectangle {
                            id: act

                            required property var modelData
                            // the stage lists every action with its key, so the bar stops before the counter
                            readonly property bool fits: x + width <= counter.x - 24 - actionBar.x

                            width: actRow.implicitWidth + (root.g.compact ? 22 : 28)
                            opacity: fits ? 1 : 0
                            enabled: fits
                            height: root.g.compact ? 42 : 46
                            radius: 12
                            color: modelData.primary ? root.stageBg : actMouse.containsMouse ? Qt.tint(Base16.base02, Qt.alpha(Theme.fg, 0.06)) : Base16.base02
                            border.width: modelData.primary ? 2 : 0
                            border.color: root.accent

                            Row {
                                id: actRow

                                x: root.g.compact ? 8 : 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 12

                                Kbd {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: act.modelData.hint
                                    lip: false
                                    fill: act.modelData.primary ? root.accent : root.stageBg
                                    ink: act.modelData.primary ? Theme.onAccent : root.dim
                                }

                                Txt {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: act.modelData.label
                                    textFormat: Text.PlainText
                                    font.pixelSize: root.g.compact ? 14 : 15
                                    font.weight: act.modelData.primary ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: actMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: act.modelData.run()
                            }
                        }
                    }
                }

                Txt {
                    id: counter

                    anchors {
                        right: parent.right
                        rightMargin: root.g.pad
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.mode === "calc" ? `${root.calcHistory.length} saved` : root.items.length > 0 ? `${root.host.current + 1} of ${root.items.length}` : ""
                    textFormat: Text.PlainText
                    font.pixelSize: 14
                    font.weight: Font.Normal
                    color: root.dim
                }
            }
        }

        Rectangle {
            id: list

            x: root.g.rail
            z: 2
            width: root.g.list
            height: parent.height
            color: root.listBg
            transform: Translate {
                id: listShift

                x: -(root.g.rail + root.g.list)
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                width: parent.width
                height: root.g.head

                Glyph {
                    id: magnifier

                    x: 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.mode === "calc" ? "\u{F00EC}" : "\u{F0349}"
                    size: 26
                    color: root.dim
                }

                TextInput {
                    id: search

                    anchors {
                        left: magnifier.right
                        right: count.left
                        leftMargin: 16
                        rightMargin: 16
                        verticalCenter: parent.verticalCenter
                    }
                    color: Theme.fg
                    selectionColor: root.accent
                    selectedTextColor: Theme.onAccent
                    font.family: Theme.fontFamily
                    font.pixelSize: root.g.query
                    font.weight: Font.Medium
                    clip: true
                    cursorDelegate: Rectangle {
                        width: 3
                        radius: 2
                        color: root.accent
                    }

                    onTextChanged: root.host.query = text
                    Keys.onPressed: event => root.keyPressed(event)

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 6
                        visible: search.text === ""
                        text: root.host.modes.find(m => m.id === root.mode)?.hint ?? ""
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.compact ? 21 : 24
                        font.weight: Font.Normal
                        color: Base16.overlay0
                    }
                }

                Txt {
                    id: count

                    anchors {
                        right: parent.right
                        rightMargin: 28
                        verticalCenter: parent.verticalCenter
                    }
                    text: {
                        const s = root.host.sources;
                        const n = s.items.length;
                        const b = x => `<b><font color="${Theme.fg}">${x}</font></b>`;
                        switch (root.mode) {
                        case "apps": return root.host.query.trim() ? `${b(n)} of ${s.appItems.length} apps` : `${b(s.appItems.length)} apps`;
                        case "windows": return `${b(n)} ${n === 1 ? "window" : "windows"}, ${root.host.launcher.mode === "windows-here" && Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "this workspace" : "all workspaces"}`;
                        case "clipboard": return `${b(n)} ${n === 1 ? "entry" : "entries"}, ${s.clipFilter === "all" ? "all types" : s.clipFilter}`;
                        case "emoji": return `${b(n)} emoji`;
                        case "calc": return `${b(root.calcHistory.length)} saved`;
                        }
                        return "";
                    }
                    textFormat: Text.StyledText
                    font.pixelSize: 15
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

                y: root.g.head
                width: parent.width
                height: root.g.body
                clip: true

                ListView {
                    id: results

                    anchors.fill: parent
                    topMargin: 12
                    visible: root.mode !== "emoji" && root.mode !== "calc"
                    // buffered rows incubate asynchronously and warn when a query empties the model under them
                    cacheBuffer: 0
                    currentIndex: root.host.current
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 140
                    highlightMoveVelocity: -1
                    highlightResizeDuration: 0
                    model: ScriptModel {
                        values: results.visible ? root.items : []
                        objectProp: "key"
                    }

                    highlight: Plug {
                        color: root.accent
                        spine: true
                        spineColor: root.accent
                        fillet: root.g.R
                    }

                    delegate: ResultRow {
                        sc: root
                        width: ListView.view.width
                        selected: ListView.isCurrentItem
                    }

                    // a few hits from the neighbouring mode fill the column under short result lists
                    footer: Column {
                        id: relatedBlock

                        readonly property var related: {
                            const sources = root.host.sources;
                            const query = sources.query.trim();
                            const room = Math.max(3, Math.min(8, root.pageSize - root.items.length - 1));
                            if (root.mode === "apps") return query ? Match.rank(sources.windowItems, query, room) : [];
                            if (root.mode !== "windows") return [];
                            if (query) return Match.rank(sources.appItems, query, room);
                            // without a query: the most used apps that have no window yet
                            const open = sources.windowItems.map(w => DesktopEntries.heuristicLookup(w.detail)?.id);
                            return sources.appItems.filter(app => app.usage > 0 && !open.includes(app.key)).sort((a, b) => b.usage - a.usage).slice(0, room);
                        }

                        width: results.width
                        height: visible ? implicitHeight : 0
                        visible: related.length > 0

                        Item {
                            width: parent.width
                            height: 52

                            Glyph {
                                x: 30
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10
                                text: root.mode === "apps" ? "\u{F05AF}" : "\u{F003B}"
                                size: 15
                                color: root.dim
                            }

                            Txt {
                                x: 56
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                text: root.mode === "apps" ? "Open windows" : root.host.sources.query.trim() ? "Apps" : "Not running"
                                textFormat: Text.PlainText
                                font.pixelSize: 13
                                font.weight: Font.Normal
                                color: root.dim
                            }

                            Kbd {
                                anchors {
                                    right: parent.right
                                    rightMargin: 28
                                    bottom: parent.bottom
                                    bottomMargin: 4
                                }
                                text: root.mode === "apps" ? "Tab" : "⇧ Tab"
                            }
                        }

                        Repeater {
                            model: relatedBlock.related

                            delegate: ResultRow {
                                sc: root
                                width: results.width
                                related: true
                            }
                        }
                    }
                }

                GridView {
                    id: grid

                    anchors.fill: parent
                    topMargin: 12
                    leftMargin: 24
                    rightMargin: 24
                    visible: root.mode === "emoji"
                    cacheBuffer: 0
                    cellWidth: (root.g.list - 48) / 7
                    cellHeight: root.g.cellH
                    currentIndex: root.host.current
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 140
                    model: ScriptModel {
                        values: grid.visible ? root.items : []
                        objectProp: "key"
                    }

                    // the grid row becomes a tinted band plugged into the spine, the cell a solid key
                    highlight: Item {
                        id: cellHighlight

                        Plug {
                            x: -cellHighlight.x - grid.leftMargin
                            width: grid.width
                            height: parent.height
                            color: Qt.tint(root.listBg, Qt.alpha(root.accent, 0.2))
                            spine: true
                            spineColor: root.accent
                            fillet: root.g.R
                        }

                        Rectangle {
                            anchors {
                                fill: parent
                                margins: -4
                            }
                            radius: 18
                            color: Qt.tint(Qt.tint(root.listBg, Qt.alpha(root.accent, 0.2)), Qt.alpha(root.accent, 0.35))
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: root.accent
                        }
                    }

                    delegate: Item {
                        id: cell

                        required property var modelData
                        required property int index
                        readonly property bool current: GridView.isCurrentItem

                        width: grid.cellWidth
                        height: grid.cellHeight
                        opacity: 0

                        NumberAnimation on opacity {
                            to: 1
                            duration: 180
                        }

                        Text {
                            anchors.centerIn: parent
                            text: cell.modelData.glyph
                            font.family: "Noto Color Emoji"
                            font.pixelSize: root.g.compact ? 34 : 42
                        }

                        Rectangle {
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                bottom: parent.bottom
                                bottomMargin: 7
                            }
                            visible: cell.current
                            width: 18
                            height: 3
                            radius: 2
                            color: Theme.onAccent
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onPositionChanged: root.host.select(cell.index)
                            onClicked: root.host.run(cell.modelData)
                        }
                    }
                }

                // the result, then earlier calculations to recall
                Column {
                    y: 12
                    width: parent.width
                    visible: root.mode === "calc"

                    Item {
                        width: parent.width
                        height: root.g.resH
                        visible: root.items.length > 0

                        Plug {
                            anchors.fill: parent
                            color: root.accent
                            spine: true
                            spineColor: root.accent
                            fillet: root.g.R
                        }

                        Txt {
                            x: 30
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 30 - copyHint.width - 50
                            text: `<font color="${Qt.alpha(Theme.onAccent, 0.7)}">=</font> ${Match.highlight(root.items[0]?.title ?? "", "", "")}`
                            textFormat: Text.StyledText
                            elide: Text.ElideRight
                            font.pixelSize: root.g.compact ? 28 : 34
                            font.weight: Font.Bold
                            color: Theme.onAccent
                        }

                        Row {
                            id: copyHint

                            anchors {
                                right: parent.right
                                rightMargin: 28
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 8

                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "copy"
                                textFormat: Text.PlainText
                                font.pixelSize: 13
                                font.weight: Font.Normal
                                color: Qt.tint(Theme.onAccent, Qt.alpha(root.accent, 0.22))
                            }

                            Kbd {
                                text: "↵"
                                lip: false
                                fill: Qt.tint(root.accent, Qt.alpha(Theme.onAccent, 0.18))
                                ink: Theme.onAccent
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.host.run(root.items[0])
                        }
                    }

                    Item {
                        width: parent.width
                        height: 52
                        visible: root.calcHistory.length > 0

                        Glyph {
                            x: 30
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 10
                            text: "\u{F02DA}"
                            size: 15
                            color: root.dim
                        }

                        Txt {
                            x: 54
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            text: "Earlier"
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: Font.Normal
                            color: root.dim
                        }
                    }

                    Repeater {
                        model: root.mode === "calc" ? root.calcHistory : []

                        delegate: Item {
                            id: past

                            required property var modelData
                            required property int index
                            readonly property int split: modelData.title.lastIndexOf(" = ")

                            width: parent.width
                            height: root.g.rowH

                            Rectangle {
                                anchors {
                                    fill: parent
                                    leftMargin: 14
                                    rightMargin: 8
                                }
                                radius: 14
                                color: Qt.tint(root.listBg, Qt.alpha(Theme.fg, 0.05))
                                visible: pastMouse.containsMouse
                            }

                            Txt {
                                x: 30
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 30 - result.implicitWidth - altKey.width - 80
                                text: past.modelData.expression
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.weight: Font.Normal
                            }

                            Txt {
                                id: result

                                anchors {
                                    right: altKey.left
                                    rightMargin: 14
                                    verticalCenter: parent.verticalCenter
                                }
                                text: past.modelData.title.slice(past.split + 3)
                                textFormat: Text.PlainText
                                font.weight: Font.DemiBold
                            }

                            Kbd {
                                id: altKey

                                anchors {
                                    right: parent.right
                                    rightMargin: 28
                                    verticalCenter: parent.verticalCenter
                                }
                                visible: past.index < 9
                                text: `Alt ${past.index + 1}`
                            }

                            MouseArea {
                                id: pastMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: root.host.pick(past.modelData)
                            }
                        }
                    }
                }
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
                    x: 30
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Repeater {
                        model: [["↑", ""], ["↓", "select"], ["PgDn", "page"], ["Tab", "mode"], ["Esc", "close"]]

                        delegate: Row {
                            id: legend

                            required property var modelData

                            spacing: 10
                            rightPadding: modelData[1] ? 12 : 0

                            Kbd {
                                text: legend.modelData[0]
                            }

                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: text !== ""
                                text: legend.modelData[1]
                                textFormat: Text.PlainText
                                font.pixelSize: 13
                                font.weight: Font.Normal
                                color: root.dim
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: rail

            readonly property real shelfTop: 18 + root.host.modes.length * root.g.modeH + 42
            readonly property int shelfRoom: Math.floor((height - shelfTop - 90) / root.g.shH)
            readonly property var shelf: root.host.sources.shelfItems.filter(item => item.kind !== "calc").slice(0, Math.max(0, shelfRoom))

            z: 3
            width: root.g.rail
            height: parent.height
            color: root.railBg
            transform: Translate {
                id: railShift

                x: -root.g.rail
            }

            MouseArea {
                anchors.fill: parent
            }

            // the active mode is cut from the list colour and merges into the column
            Plug {
                y: 18 + root.host.modes.findIndex(m => m.id === root.mode) * root.g.modeH
                width: parent.width
                height: root.g.modeH
                color: root.listBg
                inset: 10
                fillet: root.g.R - 2

                Behavior on y {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            Repeater {
                model: root.host.modes

                delegate: Item {
                    id: modeTab

                    required property var modelData
                    required property int index
                    readonly property bool active: root.mode === modelData.id

                    y: 18 + index * root.g.modeH
                    width: parent.width
                    height: root.g.modeH

                    Column {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 5
                        spacing: 7

                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modeTab.modelData.glyph
                            size: root.g.compact ? 25 : 28
                            color: modeTab.active ? root.accent : tabMouse.containsMouse ? Theme.fg : root.dim
                        }

                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modeTab.modelData.label
                            textFormat: Text.PlainText
                            font.pixelSize: 11
                            font.weight: Font.Normal
                            color: modeTab.active || tabMouse.containsMouse ? Theme.fg : root.dim
                        }
                    }

                    MouseArea {
                        id: tabMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.host.setMode(modeTab.modelData.id)
                    }
                }
            }

            Rectangle {
                x: 22
                y: rail.shelfTop - 20
                width: parent.width - 44
                height: 1
                visible: rail.shelf.length > 0
                color: Base16.base02
            }

            // the shelf as a dock: most used apps or emoji, open apps, clipboard filters
            Column {
                y: rail.shelfTop
                width: parent.width
                spacing: root.mode === "clipboard" ? 8 : 0

                Repeater {
                    model: rail.shelf

                    delegate: Item {
                        id: dock

                        required property var modelData
                        readonly property bool key: modelData.kind === "filter"
                        readonly property var windows: modelData.kind === "app"
                            ? ToplevelManager.toplevels.values.filter(t => t.appId === modelData.entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === modelData.entry.id)
                            : []
                        readonly property int count: modelData.kind === "appfilter" ? modelData.count : windows.length
                        readonly property bool active: modelData.active === true

                        width: rail.width
                        height: root.g.shH

                        Rectangle {
                            x: 12
                            width: parent.width - 24
                            height: parent.height
                            radius: 14
                            visible: dock.active || dockMouse.containsMouse
                            color: dock.active ? root.raised : Qt.tint(root.railBg, Qt.alpha(Theme.fg, 0.06))
                        }

                        // the running pip on the screen edge, taller for several windows
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: dock.active || (dock.modelData.kind === "app" && dock.count > 0)
                            width: 5
                            height: dock.active ? 26 : dock.count > 1 ? 30 : 18
                            topRightRadius: 4
                            bottomRightRadius: 4
                            color: dock.active ? root.accent : Theme.fg
                        }

                        IconImage {
                            id: dockIcon

                            anchors.centerIn: parent
                            visible: dock.modelData.kind === "app" || dock.modelData.kind === "appfilter"
                            implicitSize: root.g.shI
                            source: visible ? Quickshell.iconPath(dock.modelData.icon, true) : ""
                        }

                        Rectangle {
                            x: dockIcon.x + dockIcon.width + 9 - width + 3
                            y: dockIcon.y - 7 - 3
                            visible: dockIcon.visible && dock.count > 1
                            width: Math.max(26, badge.implicitWidth + 14)
                            height: 26
                            radius: 13
                            color: root.raised
                            border.width: 3
                            border.color: root.railBg

                            Txt {
                                id: badge

                                anchors.centerIn: parent
                                text: dock.count
                                textFormat: Text.PlainText
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: dock.modelData.kind === "emoji"
                            text: dock.modelData.glyph ?? ""
                            font.family: "Noto Color Emoji"
                            font.pixelSize: root.g.compact ? 26 : 30
                        }

                        Column {
                            anchors.centerIn: parent
                            visible: dock.key
                            spacing: 4

                            Glyph {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: ({ all: "\u{F0570}", text: "\u{F09A8}", images: "\u{F02E9}", links: "\u{F0337}" })[dock.modelData.key] ?? "\u{F0147}"
                                size: root.g.compact ? 22 : 26
                                color: dock.active ? root.accent : root.dim
                            }

                            Txt {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: dock.modelData.title
                                textFormat: Text.PlainText
                                font.pixelSize: 11
                                font.weight: Font.Normal
                                color: dock.active ? Theme.fg : root.dim
                            }
                        }

                        MouseArea {
                            id: dockMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.host.pick(dock.modelData, dock.windows[0] ?? null)
                        }
                    }
                }
            }

            Column {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 22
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
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 80
                onClicked: root.host.cycleMode(1)
            }
        }
    }

    // the sheet unfolds column by column from the edge: rail, list from under it, stage last
    ParallelAnimation {
        id: openAnim

        NumberAnimation { target: dim; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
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

        NumberAnimation { target: stageShift; property: "x"; to: -(root.g.sheet + 140); duration: 170; easing.type: Easing.InCubic }

        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation { target: listShift; property: "x"; to: -(root.g.rail + root.g.list); duration: 160; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: railShift; property: "x"; to: -root.g.rail; duration: 150; easing.type: Easing.InCubic }
        }

        NumberAnimation { target: dim; property: "opacity"; to: 0; duration: 220 }
    }

    // a new preview drifts in once the selection rests
    ParallelAnimation {
        id: swap

        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 90 }
        NumberAnimation { target: content; property: "drift"; from: 14; to: 0; duration: 120; easing.type: Easing.OutCubic }
    }
}
