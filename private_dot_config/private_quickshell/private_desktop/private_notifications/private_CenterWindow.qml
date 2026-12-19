import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.theme
import "Notify.js" as Notify

// What every panel style shares: the filtered entries, the selection, the keys and the controls.
// A style is an Item in styles/ with `required property var host`. Optional on the style:
// `closeDuration` (ms its exit needs), `blurRegion`, `keepSelection` (an entry is always selected)
// and `function keyPressed(event)` returning true for keys it handles before the shared ones.
PanelWindow {
    id: root

    readonly property alias controls: controls
    readonly property bool closing: !Notifs.panelOpen
    readonly property int closeDuration: style.item?.closeDuration ?? Theme.animNormal

    // typed anywhere in the panel; a style shows it, the field itself is invisible
    readonly property alias query: input.text
    readonly property var entries: Notifs.entries.filter(entry => Notify.matchesEntry(entry, query))
    // by key, so it survives new arrivals and reordering
    property string currentKey: ""
    // where the selection stood last
    property int place: 0
    readonly property int current: {
        const index = entries.findIndex(entry => entry.key === currentKey);
        if (index >= 0 || entries.length === 0) return index;
        // dismissed by a click, Enter or its sender: the neighbour takes over, not the top of the list
        if (isGone()) return Math.min(place, entries.length - 1);
        return query !== "" || style.item?.keepSelection ? 0 : -1;
    }
    readonly property var currentEntry: entries[current] ?? null

    function close() {
        Notifs.panelOpen = false;
    }

    function select(entry) {
        currentKey = entry?.key ?? "";
    }

    // not a property: that would update later than `current`
    function isGone() {
        return currentKey !== "" && !Notifs.entries.some(entry => entry.key === currentKey);
    }

    function remember() {
        const entry = entries[current];
        if (!entry || (entry.key !== currentKey && !isGone())) return;
        place = current;
        select(entry);
    }

    function move(delta) {
        if (entries.length === 0) return;
        const from = current < 0 ? (delta > 0 ? -1 : entries.length) : current;
        select(entries[Math.max(0, Math.min(entries.length - 1, from + delta))]);
    }

    // what Enter runs: the sender's default, else its first button; null when Enter only dismisses
    function enterAction(entry) {
        const actions = Notifs.actionsOf(entry?.newest);
        return actions.find(a => a.identifier === "default") ?? actions[0] ?? null;
    }

    function run(entry, action) {
        if (entry) Notifs.activate(entry.newest, action ?? enterAction(entry));
    }

    // the selection moves on to the neighbour, so Delete can be pressed again
    function dismiss(entry) {
        if (!entry) return;
        const index = entries.findIndex(e => e.key === entry.key);
        if (index === current) select(entries[index + 1] ?? entries[index - 1] ?? null);
        Notifs.dismissEntry(entry);
    }

    // everything shown: all of it, or what the filter left
    function clear() {
        const shown = entries.slice();
        select(null);
        for (const entry of shown) Notifs.dismissEntry(entry);
        input.clear();
    }

    function setQuery(text) {
        input.text = text;
        focusKeys();
    }

    // back from a style's own text field
    function focusKeys() {
        input.forceActiveFocus();
    }

    function handleKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const alt = event.modifiers & Qt.AltModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        const digit = event.key >= Qt.Key_1 && event.key <= Qt.Key_9 ? event.key - Qt.Key_1 : -1;
        const button = digit >= 0 && (alt || query === "") ? Notifs.buttonsOf(currentEntry?.newest)[digit] : undefined;

        event.accepted = true;
        if (typeof style.item?.keyPressed === "function" && style.item.keyPressed(event)) return;
        if (event.key === Qt.Key_Escape) {
            if (query !== "") input.clear();
            else close();
        }
        else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) move(1);
        else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) move(-1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) run(currentEntry);
        else if (event.key === Qt.Key_Delete && shift) clear();
        else if (event.key === Qt.Key_Delete) dismiss(currentEntry);
        else if (ctrl && event.key === Qt.Key_D) Notifs.toggleDnd();
        else if (button) run(currentEntry, button);
        // the caret is drawn by the style and always at the end
        else if ([Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right, Qt.Key_Home, Qt.Key_End].includes(event.key)) return;
        else event.accepted = false;
    }

    function load(name) {
        style.setSource(Qt.resolvedUrl(`styles/${name}.qml`), { host: root });
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    BackgroundEffect.blurRegion: style.item?.blurRegion ?? null

    onScreenChanged: settle.restart()
    onCurrentChanged: remember()
    onCurrentEntryChanged: remember()
    Component.onCompleted: {
        load(Notifs.styles[Notifs.style] ?? "Classic");
        focusKeys();
    }
    Component.onDestruction: Notifs.panelScreen = ""

    // a new window names the first screen until the compositor has placed it
    Timer {
        id: settle

        interval: 120
        running: true
        onTriggered: Notifs.panelScreen = root.screen?.name ?? ""
    }

    Controls {
        id: controls
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        maximumLength: 200
        Keys.onPressed: event => root.handleKey(event)
    }

    Loader {
        id: style

        anchors.fill: parent
        // a style that fails to load would leave an invisible window holding the keyboard
        onStatusChanged: {
            if (status !== Loader.Error) return;
            if (source.toString().endsWith("/Classic.qml")) root.close();
            else root.load("Classic");
        }
    }
}
