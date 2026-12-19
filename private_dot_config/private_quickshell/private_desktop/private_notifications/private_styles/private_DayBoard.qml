import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "dayboard"

// The Launchpad launcher's layout holding the day: the clock stands where its query does, the notifications
// are a masonry between month and to-dos on the left and music and timer on the right, the controls are the dock.
// Only the glass is blurred, the desktop around it stays as it is.
Item {
    id: root

    required property var host
    // the window has no size yet when the cards are built
    readonly property size screen: Qt.size(host.screen.width, host.screen.height)
    readonly property bool big: screen.width >= 3400 && screen.height >= 1300
    readonly property real k: big ? 1 : Math.min(1, (screen.width - 96) / 2442, screen.height / 1640)
    readonly property real q: 148 * k
    readonly property real zoneGap: (big ? 150 : 76) * k
    readonly property real boardTop: header.y + header.height + 34 * k
    readonly property real bottomLimit: screen.height - (big ? 36 : 28 * k)
    // at least the month and four to-dos, so checking things off does not pull the dock away from the pointer
    readonly property real sideHeight: Math.max(780 * k, left.implicitHeight, right.implicitHeight)
    // under the masonry, between the side zones where there is room, else under everything
    readonly property real dockBlock: pager.height + dock.height + 14 * k
    readonly property real dockTop: big
        ? boardTop + Math.max(notesHeight + 26 * k, sideHeight - dockBlock)
        : boardTop + Math.max(notesHeight, sideHeight) + 24 * k
    readonly property real notesHeight: Math.min(notes.implicitHeight, bottomLimit - dockBlock - 26 * k - boardTop)
    readonly property bool empty: Notifs.entries.length === 0
    readonly property int closeDuration: 160
    readonly property bool keepSelection: true
    readonly property Region blurRegion: solid && !host.closing ? ui.blur : null

    readonly property var zones: [
        { id: "notes", glyph: "\u{F009A}", label: "Notifications", item: notes },
        { id: "month", glyph: "\u{F00ED}", label: "Calendar", item: month },
        { id: "tasks", glyph: "\u{F0756}", label: "To do", item: tasks },
        ...(host.controls.player ? [{ id: "media", glyph: "\u{F075A}", label: "Media", item: player }] : []),
        { id: "timer", glyph: "\u{F051B}", label: "Timer", item: timer },
        { id: "controls", glyph: "\u{F062E}", label: "Controls", item: dock }
    ]
    property string zone: "notes"
    readonly property string enterLabel: {
        const action = host.enterAction(host.currentEntry);
        return !action ? "dismiss" : action.identifier === "default" ? "open" : action.text.toLowerCase();
    }
    readonly property var hints: {
        const close = ["Esc", host.query ? "clear" : "close"];
        switch (zone) {
        case "month": return [["← ↑ ↓ →", "day"], ["↵", "add a to-do"], close];
        case "tasks": return tasks.cursor < 0 ? [["↵", "add"], ["… 24.12.", "due date"], ["↑", "list"]] : [["Space", "check"], ["Del", "remove"], close];
        case "media": return [["Space", host.controls.playing ? "pause" : "play"], ["← →", "track"], close];
        case "timer": return timer.idle ? [["0–9", "minutes"], ["↵", "start"], close] : [["Space", timer.running ? "pause" : "resume"], ["+", "1 min"], ["Del", "stop"], close];
        case "controls":
            return dock.current === "volume" ? [["↑ ↓", "level"], ["Space", "mute"], ...(dock.canMix ? [["↵", "apps"]] : []), close]
                : dock.current === "brightness" ? [["↑ ↓", "level"], close]
                : [["← →", "choose"], ["↵", "switch"], close];
        }
        return host.entries.length === 0 ? [close] : [...(enterLabel === "dismiss" ? [] : [["↵", enterLabel]]), ["Del", "dismiss"], ["⇧ Del", host.query ? "clear found" : "clear all"], close];
    }
    // entries on their way out; they go for real once they have faded
    property var leaving: ({})
    property point pointer: Qt.point(-1, -1)
    property bool opened: false
    // the blur cannot fade: it comes when the glass is half there
    property bool solid: false
    property real lift: opened ? 0 : 40

    function setZone(id) {
        zone = id;
        if (id === "tasks") tasks.focusField();
        else host.focusKeys();
    }

    function turn(direction) {
        const at = zones.findIndex(z => z.id === zone);
        setZone(zones[(at + direction + zones.length) % zones.length].id);
    }

    // a card that slides under a resting pointer is not pointed at
    function point(entry, event, area) {
        const at = area.mapToItem(null, event.x, event.y);
        const moved = pointer.x >= 0 && (at.x !== pointer.x || at.y !== pointer.y);
        pointer = at;
        if (!moved || tasks.editing) return;
        zone = "notes";
        if (host.currentEntry?.key !== entry.key) host.select(entry);
    }

    // the selection moves on to the neighbour, so Delete can be pressed again
    function dismiss(entries) {
        const next = Object.assign({}, leaving);
        for (const entry of entries) if (entry) next[entry.key] = true;
        leaving = next;
        if (next[host.currentEntry?.key]) {
            const list = host.entries, at = host.current;
            host.select(list.slice(at).concat(list.slice(0, at).reverse()).find(e => !next[e.key]) ?? null);
        }
        sweep.restart();
    }

    function clear() {
        dismiss(host.entries);
        host.setQuery("");
    }

    function flush() {
        for (const entry of Notifs.entries.filter(e => leaving[e.key])) Notifs.dismissEntry(entry);
        leaving = {};
    }

    function keyPressed(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false;
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            turn(event.key === Qt.Key_Tab ? 1 : -1);
            return true;
        }
        if (event.key === Qt.Key_Escape) {
            if (dock.mixerOpen) dock.mixerOpen = false;
            else if (month.picked) month.picked = "";
            else if (timer.typed) timer.type("");
            else return false;
            return true;
        }
        if (zone === "notes") {
            const dir = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[event.key];
            if (dir) notes.move(dir[0], dir[1]);
            else if (event.key === Qt.Key_Delete && event.modifiers & Qt.ShiftModifier) clear();
            else if (event.key === Qt.Key_Delete) dismiss([host.currentEntry]);
            else return false;
            return true;
        }
        // a zone's unused keys must not reach the selected notification; letters still filter
        return zones.find(z => z.id === zone).item.key(event)
            || [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Delete, Qt.Key_Up, Qt.Key_Down].includes(event.key)
            || (event.key >= Qt.Key_0 && event.key <= Qt.Key_9);
    }

    Behavior on lift {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    Component.onCompleted: {
        opened = true;
        appear.start();
    }
    Component.onDestruction: flush()

    Look {
        id: ui

        k: root.k
        onBare: root.setZone("notes")
    }

    Timer {
        id: appear

        interval: 130
        onTriggered: {
            root.solid = true;
            ui.settle();
        }
    }

    Timer {
        id: sweep

        interval: 150
        onTriggered: root.flush()
    }

    Connections {
        target: root.host

        function onQueryChanged() {
            if (root.host.query !== "") root.zone = "notes";
        }
    }

    // the player can go while its zone has the keys
    Connections {
        target: root.host.controls

        function onPlayerChanged() {
            if (root.zone === "media" && !root.host.controls.player) root.setZone("notes");
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // closing scales the whole stage towards you while it fades, as the launcher does
    Item {
        id: stage

        anchors.fill: parent
        opacity: root.host.closing ? 0 : 1
        transform: Scale {
            origin.x: stage.width / 2
            origin.y: stage.height * 0.4
            xScale: root.host.closing ? 1.045 : 1
            yScale: xScale

            Behavior on xScale {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.InCubic }
        }

        Glass {
            id: header

            readonly property string query: root.host.query
            readonly property var german: Qt.locale("de_DE")
            // what is left for the query beside the bell and the hints
            readonly property real room: width - bell.width - 610 * root.k - 2 * headline.x - 38 * root.k
            // a long query shrinks to half size, past that its end stays in view
            readonly property real size: Math.max(root.q * 0.45, Math.min(root.q * 0.86, room / (query.length * 0.59 + 0.2)))

            look: ui
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.big ? 190 : 184) * root.k
            width: root.big ? notes.width : 1900 * root.k
            height: 164 * root.k
            radius: 30 * root.k
            opacity: root.opened ? 1 : 0
            transform: Translate {
                y: root.opened ? 0 : -14

                Behavior on y {
                    NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Row {
                id: headline

                x: 42 * root.k
                height: parent.height
                spacing: 38 * root.k

                Glyph {
                    id: bell

                    anchors.verticalCenter: parent.verticalCenter
                    width: 60 * root.k
                    horizontalAlignment: Text.AlignHCenter
                    text: Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
                    size: 56 * root.k
                    color: Theme.accClock
                }

                Headline {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: header.query === ""
                    text: Qt.formatTime(clock.date, "HH:mm")
                    size: root.q
                    color: ui.ink
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: header.query === ""
                    spacing: -4 * root.k

                    Headline {
                        text: clock.date.toLocaleDateString(header.german, "dddd")
                        size: 52 * root.k
                        color: ui.soft
                    }

                    Headline {
                        text: clock.date.toLocaleDateString(header.german, "d. MMMM")
                        size: 52 * root.k
                        color: ui.soft
                    }
                }

                // the keys go to the host's invisible field, the caret always stands at the end
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: header.query !== ""
                    width: Math.min(typed.implicitWidth, header.room) + header.size * 0.12
                    height: typed.implicitHeight
                    clip: true

                    Headline {
                        id: typed

                        anchors {
                            right: parent.right
                            rightMargin: header.size * 0.12
                        }
                        text: header.query
                        size: header.size
                        color: ui.ink
                    }

                    Rectangle {
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        width: Math.max(3, header.size * 0.045)
                        height: header.size * 0.92
                        radius: 3
                        color: Theme.accClock
                    }
                }
            }

            Column {
                id: meta

                readonly property int total: Notifs.count
                readonly property int found: root.host.entries.reduce((n, e) => n + e.items.length, 0)
                readonly property int apps: new Set(Notifs.entries.map(e => e.app)).size
                readonly property string noun: total === 1 ? "notification" : "notifications"

                anchors {
                    right: parent.right
                    rightMargin: 42 * root.k
                    verticalCenter: parent.verticalCenter
                }
                spacing: 16 * root.k

                Txt {
                    anchors.right: parent.right
                    text: header.query !== "" ? `${meta.found} of ${meta.total} ${meta.noun}`
                        : meta.total === 0 ? "No notifications"
                        : `${meta.total} ${meta.noun} from ${meta.apps} ${meta.apps === 1 ? "app" : "apps"}`
                    font.pixelSize: ui.px(24)
                }

                Row {
                    anchors.right: parent.right
                    spacing: 20 * root.k

                    Repeater {
                        model: root.hints

                        delegate: Hint {
                            required property var modelData

                            look: ui
                            cap: modelData[0]
                            label: modelData[1]
                            clickable: modelData[0] === "⇧ Del" || modelData[0] === "Esc"
                            onClicked: {
                                if (modelData[0] === "⇧ Del") root.clear();
                                else if (root.host.query) root.host.setQuery("");
                                else root.host.close();
                            }
                        }
                    }
                }
            }
        }

        Rise {
            id: left

            shown: root.opened
            spacing: 30 * root.k
            x: (parent.width - notes.width) / 2 - root.zoneGap - width
            y: root.boardTop
            width: 560 * root.k

            Month {
                id: month

                look: ui
                active: root.zone === "month"
                width: parent.width
                onPickedChanged: tasks.picked = picked
                onDayPicked: iso => {
                    picked = iso;
                    root.setZone("tasks");
                }
            }

            Tasks {
                id: tasks

                look: ui
                active: root.zone === "tasks"
                width: parent.width
                maxHeight: (root.big ? root.bottomLimit : root.bottomLimit - root.dockBlock - 24 * root.k) - root.boardTop - month.height - 30 * root.k
                onPickedChanged: month.picked = picked
                onEditingChanged: if (editing) root.zone = "tasks"
                onReleased: root.host.focusKeys()
                onQuit: root.setZone("notes")
                onTab: direction => root.turn(direction)
            }
        }

        Notes {
            id: notes

            board: root
            look: ui
            maxCols: root.big ? 3 : 2
            active: root.zone === "notes"
            x: (parent.width - width) / 2
            y: root.boardTop
            width: implicitWidth
            height: root.notesHeight
        }

        Rise {
            id: right

            shown: root.opened
            spacing: 30 * root.k
            x: (parent.width + notes.width) / 2 + root.zoneGap
            y: root.boardTop
            width: 620 * root.k

            Player {
                id: player

                look: ui
                controls: root.host.controls
                active: root.zone === "media"
                visible: root.host.controls.player !== null
                width: parent.width
            }

            Countdown {
                id: timer

                look: ui
                active: root.zone === "timer"
                width: parent.width
                onWanted: root.setZone("timer")
            }
        }

        Glass {
            id: none

            readonly property real space: root.dockTop - root.boardTop

            look: ui
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.boardTop + (space - height) / 2
            width: nothing.implicitWidth + 120 * root.k
            height: nothing.implicitHeight + 80 * root.k
            visible: root.empty
            blurred: opacity > 0.5

            NumberAnimation on opacity {
                running: root.empty
                from: 0
                to: 1
                duration: Theme.animNormal
            }

            Column {
                id: nothing

                anchors.centerIn: parent
                spacing: 16 * root.k

                Glyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Notifs.dnd ? "\u{F009B}" : "\u{F009A}"
                    size: 60 * root.k
                    color: Theme.accClock
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Nothing new"
                    font.family: Theme.fontFamily
                    font.pixelSize: 72 * root.k
                    font.weight: Font.Thin
                    font.letterSpacing: -1.4 * root.k
                    color: ui.ink
                }

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: Notifs.dnd ? "Do Not Disturb is on. Popups stay quiet,\ncritical alerts still come through." : "Whatever comes in lands here."
                    lineHeight: 1.2
                    font.pixelSize: ui.px(20)
                    font.weight: Font.Normal
                    color: ui.soft
                }

                Key {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: Notifs.dnd
                    look: ui
                    glyph: "\u{F009A}"
                    label: "Turn off Do Not Disturb"
                    onClicked: Notifs.toggleDnd()
                }
            }
        }

        // the faded cards stay, this says why
        Glass {
            look: ui
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.boardTop + notes.height / 2 - height / 2
            width: nomatch.implicitWidth + 72 * root.k
            height: 76 * root.k
            radius: height / 2
            visible: !root.empty && root.host.entries.length === 0

            Txt {
                id: nomatch

                anchors.centerIn: parent
                text: "Nothing matches"
                font.pixelSize: ui.px(28)
                font.weight: Font.Normal
            }
        }

        // the dots are the board's parts; the one with the keys widens into a labelled capsule
        Glass {
            id: pager

            look: ui
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.dockTop
            width: dots.implicitWidth + 24 * root.k
            height: 56 * root.k
            radius: height / 2
            opacity: root.opened ? 1 : 0
            transform: Translate {
                y: root.lift
            }

            Behavior on opacity {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            Behavior on y {
                enabled: root.solid
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Row {
                id: dots

                anchors.centerIn: parent
                height: 44 * root.k
                spacing: 10 * root.k

                Hint {
                    anchors.verticalCenter: parent.verticalCenter
                    look: ui
                    cap: "⇧ Tab"
                }

                Repeater {
                    model: root.zones.map(z => z.id)

                    delegate: Rectangle {
                        id: dot

                        required property string modelData
                        readonly property var zone: root.zones.find(z => z.id === modelData) ?? root.zones[0]
                        readonly property bool on: root.zone === modelData

                        width: on ? label.implicitWidth + glyph.width + 42 * root.k : height
                        height: dots.height
                        radius: height / 2
                        clip: true
                        color: on ? Theme.accClock : Qt.alpha(Theme.fg, dotMouse.containsMouse ? 0.18 : 0.09)
                        onWidthChanged: ui.settle()

                        Behavior on width {
                            NumberAnimation { duration: 300; easing.type: Easing.OutQuart }
                        }

                        Glyph {
                            id: glyph

                            x: dot.on ? 15 * root.k : (dot.width - width) / 2
                            anchors.verticalCenter: parent.verticalCenter
                            text: dot.zone.glyph
                            size: 21 * root.k
                            color: dot.on ? Theme.onAccent : dotMouse.containsMouse ? Theme.fg : ui.soft
                        }

                        Txt {
                            id: label

                            anchors {
                                left: glyph.right
                                leftMargin: 9 * root.k
                                verticalCenter: parent.verticalCenter
                            }
                            opacity: dot.on ? 1 : 0
                            text: dot.zone.label
                            font.pixelSize: ui.px(17)
                            font.weight: Font.Bold
                            color: Theme.onAccent

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animNormal }
                            }
                        }

                        MouseArea {
                            id: dotMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.setZone(dot.modelData)
                        }
                    }
                }

                Hint {
                    anchors.verticalCenter: parent.verticalCenter
                    look: ui
                    cap: "Tab"
                }
            }
        }

        Dock {
            id: dock

            look: ui
            controls: root.host.controls
            stacked: root.big
            span: header.width
            active: root.zone === "controls"
            anchors.horizontalCenter: parent.horizontalCenter
            y: pager.y + pager.height + 14 * root.k
            opacity: pager.opacity
            transform: Translate {
                y: root.lift
            }
        }
    }

    component Headline: Text {
        property real size

        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: size
        font.weight: Font.Thin
        font.letterSpacing: -size * 0.02
    }

    // a side zone, rippling in after the cards
    component Rise: Column {
        id: rise

        property bool shown: false
        property real value: 0

        opacity: value
        scale: 0.94 + 0.06 * value
        onShownChanged: grow.start()

        SequentialAnimation {
            id: grow

            PauseAnimation { duration: 80 }
            NumberAnimation { target: rise; property: "value"; to: 1; duration: 240; easing.type: Easing.OutCubic }
        }
    }
}
