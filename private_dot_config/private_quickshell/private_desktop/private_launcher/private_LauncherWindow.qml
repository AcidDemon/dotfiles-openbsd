import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar
import qs.theme

// What every launcher style shares: the search state, selection, keys and actions.
// A style is an Item in styles/ with `required property var host` and `function setQuery(text)`;
// it may set `closeDuration` when its exit animation is not Theme.animNormal long.
PanelWindow {
    id: root

    required property var launcher
    readonly property var modes: [
        { id: "apps", glyph: "\u{F003B}", label: "Apps", hint: "Search apps" },
        { id: "windows", glyph: "\u{F05AF}", label: "Windows", hint: "Search windows" },
        { id: "clipboard", glyph: "\u{F0147}", label: "Clipboard", hint: "Search clipboard" },
        { id: "emoji", glyph: "\u{F01F5}", label: "Emoji", hint: "Search emoji" },
        { id: "calc", glyph: "\u{F00EC}", label: "Calc", hint: "Calculate" }
    ]
    readonly property string tabMode: launcher.mode === "windows-here" ? "windows" : launcher.mode
    readonly property bool closing: launcher.closing
    readonly property alias sources: sources
    property string query: ""
    property int current: 0
    readonly property var currentItem: sources.items[current] ?? null

    function close() {
        launcher.closing = true;
    }

    function run(item) {
        if (!item) return;
        sources.activate(item);
        close();
    }

    // notifies even when the index stays, so views that moved their own index follow again
    function select(index) {
        if (current === index) currentChanged();
        else current = index;
    }

    function move(delta) {
        const count = sources.items.length;
        if (count > 0) select(Math.max(0, Math.min(count - 1, current + delta)));
    }

    function setMode(id) {
        launcher.mode = id;
    }

    function cycleMode(delta) {
        const index = modes.findIndex(m => m.id === tabMode);
        setMode(modes[(index + delta + modes.length) % modes.length].id);
    }

    function setQuery(text) {
        style.item?.setQuery(text);
    }

    // a shelf entry: filters stay open, calculations go back into the search, the rest runs
    function pick(item, window) {
        switch (item.kind) {
        case "appfilter":
            sources.windowFilter = item.active ? "" : item.key;
            return;
        case "filter":
            sources.clipFilter = item.key;
            return;
        case "calc":
            setQuery(item.expression);
            return;
        }
        if (window) window.activate();
        else sources.activate(item);
        close();
    }

    // the keys every style shares; returns false for keys the style should handle itself
    function handleKey(event, page) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Escape) close();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) run(currentItem);
        else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) move(1);
        else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) move(-1);
        else if (event.key === Qt.Key_PageDown) move(page);
        else if (event.key === Qt.Key_PageUp) move(-page);
        else if (event.key === Qt.Key_Tab) cycleMode(1);
        else if (event.key === Qt.Key_Backtab) cycleMode(-1);
        else return false;
        event.accepted = true;
        return true;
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
    WlrLayershell.namespace: "qs-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    // a style may offer `blurRegion`, blurred by niri and Hyprland behind its translucent parts
    BackgroundEffect.blurRegion: style.item?.blurRegion ?? null

    Component.onCompleted: style.setSource(Qt.resolvedUrl(`styles/${launcher.styles[launcher.style] ?? "Drawer"}.qml`), { host: root })
    // decoded clipboard images sit in the runtime dir only while the launcher is open
    Component.onDestruction: if (Object.keys(sources.clipImages).length > 0) Quickshell.execDetached([Tools.clipDecode, "clear"])

    Timer {
        running: root.launcher.closing
        interval: style.item?.closeDuration ?? Theme.animNormal
        onTriggered: {
            root.launcher.loaded = false;
            root.launcher.closing = false;
        }
    }

    Sources {
        id: sources

        mode: root.launcher.mode
        query: root.query
        // after the model has applied the change, or the list keeps following the old first row
        onItemsChanged: Qt.callLater(() => root.select(0))
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Loader {
        id: style

        anchors.fill: parent
        // a style that fails to load would leave an invisible window holding the keyboard
        onStatusChanged: {
            if (status !== Loader.Error) return;
            if (source.toString().endsWith("/Drawer.qml")) root.close();
            else setSource(Qt.resolvedUrl("styles/Drawer.qml"), { host: root });
        }
    }
}
