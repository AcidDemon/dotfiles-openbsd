pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../notifications/Notify.js" as Notify

Singleton {
    id: root

    property bool panelOpen: false
    // where the compositor put the panel
    property string panelScreen: ""
    property var popups: []
    // the one that just arrived, for the few seconds the bar mentions it
    property var note: null
    property var arrivals: ({})
    property real now: Date.now()
    // the centre pill of every bar; the island style grows out of the one on its screen
    property var islands: []
    // the Chamfer bar's bell plates; the Chamfer panel and toasts drop from the one on their screen
    property var bells: []
    // shown instead of the real ones in the style pictures
    property var sample: null
    readonly property var stored: sample ?? server.trackedNotifications.values.filter(n => !n.transient).reverse()
    readonly property var groups: Notify.groupByApp(stored)
    readonly property var entries: Notify.entriesOf(stored)
    readonly property int count: stored.length
    readonly property bool dnd: saved.dnd
    // style name to the files in notifications/styles/: <Name>.qml is the panel, <Name>Toasts.qml the popups
    readonly property var styles: ({
        bento: "Bento",
        capsule: "Capsule",
        chamfer: "Chamfer",
        classic: "Classic",
        dayboard: "DayBoard",
        island: "Island",
        orrery: "Orrery",
        sidecar: "Sidecar",
        timeline: "Timeline"
    })
    readonly property string style: saved.style

    function setStyle(name) {
        if (!(name in styles)) return;
        saved.style = name;
        savedFile.writeAdapter();
    }

    function bypassesDnd(n) {
        return n.urgency === NotificationUrgency.Critical || !!n.hints.SWAYNC_BYPASS_DND;
    }

    function showPopup(n) {
        if (panelOpen || (dnd && !bypassesDnd(n)) || popups.includes(n)) return;
        popups = [n].concat(popups);
        note = n;
        noteTimer.restart();
    }

    function removePopup(n) {
        popups = popups.filter(p => p !== n);
    }

    function add(n) {
        const key = Notify.syncKey(n.hints);
        if (key) {
            for (const other of server.trackedNotifications.values.filter(o => Notify.syncKey(o.hints) === key)) other.dismiss();
        }
        arrivals[n.id] = Date.now();
        n.tracked = true;
        n.closed.connect(() => root.removePopup(n));
        n.bodyChanged.connect(() => root.showPopup(n));
        n.summaryChanged.connect(() => root.showPopup(n));
        showPopup(n);
    }

    // timeout hides the popup; only transient ones are gone for good
    function popupExpired(n) {
        if (n.transient) n.expire();
        else removePopup(n);
    }

    function hideAllPopups() {
        for (const n of popups.filter(p => p.transient)) n.expire();
        popups = [];
    }

    // critical stays until dismissed and ignores the sender's timeout
    function timeoutOf(n) {
        if (n.urgency === NotificationUrgency.Critical) return 0;
        // milliseconds, although quickshell documents seconds
        if (n.expireTimeout > 0) return n.expireTimeout;
        return n.urgency === NotificationUrgency.Low ? 2000 : 4000;
    }

    function ageOf(n) {
        return Notify.ageLabel(now - (arrivals[n?.id] ?? now));
    }

    // the sender's picture, or an icon sent as one; an unknown icon name would draw a checkerboard
    function imageOf(n) {
        const sent = n?.image ?? "";
        const name = sent.startsWith("image://icon/") ? sent.slice(13) : "";
        return name === "" ? sent : Notify.iconUrl(name) || Quickshell.iconPath(name, true);
    }

    // the first that resolves: the sender's icon, its desktop entry's, then one found by app name
    function iconOf(n) {
        const names = [n?.appIcon, DesktopEntries.byId(n?.desktopEntry ?? "")?.icon, n?.appName ? DesktopEntries.heuristicLookup(n.appName)?.icon : ""];
        for (const name of names.filter(Boolean)) {
            const source = Notify.iconUrl(name) || Quickshell.iconPath(name, true);
            if (source) return source;
        }
        return "";
    }

    function actionsOf(n) {
        const actions = n?.actions ?? [];
        const result = [];
        for (let i = 0; i < actions.length; i++) result.push(actions[i]);
        return result;
    }

    function activate(n, action) {
        const target = action ?? actionsOf(n).find(a => a.identifier === "default");
        if (target) {
            target.invoke();
            panelOpen = false;
        } else if (!n.resident) {
            n.dismiss();
        }
    }

    // the actions shown as buttons; "default" is what a click on the card does
    function buttonsOf(n) {
        return actionsOf(n).filter(a => a.identifier !== "default");
    }

    function dismissEntry(entry) {
        for (const n of entry.items.slice()) n.dismiss();
    }

    function clearAll() {
        for (const n of stored) n.dismiss();
    }

    function toggleDnd() {
        saved.dnd = !saved.dnd;
        savedFile.writeAdapter();
    }

    Timer {
        id: noteTimer

        interval: 4000
        onTriggered: root.note = null
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => root.add(n)
    }

    // the lock screen is a process of its own; it gets the number, never the content
    FileView {
        id: unreadFile

        // the style pictures have no say in it
        path: Quickshell.env("QS_PICTURES_STATE") ? "" : `${Quickshell.env("XDG_RUNTIME_DIR")}/quickshell-lock-unread`
        printErrors: false
        Component.onCompleted: setText(String(root.count))
    }

    onCountChanged: unreadFile.setText(String(count))

    FileView {
        id: savedFile

        path: Quickshell.statePath("notifications.json")
        blockWrites: true
        printErrors: false

        JsonAdapter {
            id: saved

            property bool dnd: false
            property string style: "classic"
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.count > 0
        onTriggered: root.now = Date.now()
    }
}
