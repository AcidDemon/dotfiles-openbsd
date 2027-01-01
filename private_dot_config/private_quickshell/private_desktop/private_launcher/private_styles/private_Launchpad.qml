import QtQuick
import Quickshell
import qs.bar
import qs.theme
import "launchpad"
import "launchpad/Layout.js" as Layout

// Full screen, no panel: the query is the headline, every app keeps its place in a band of category
// sections and what does not match fades where it stands. Modes are pages behind the dots, the shelf is a dock.
Item {
    id: root

    required property var host
    readonly property bool big: width >= 3400 && height >= 1300
    readonly property real k: big ? 1 : 0.7
    readonly property real q: big ? 128 : 80
    readonly property real headerTop: big ? 116 : 80
    readonly property real dot: big ? 44 : 36
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    readonly property var mode: host.modes.find(m => m.id === host.tabMode)
    readonly property var view: ({ apps: appsView, windows: windowsView, clipboard: clipView, emoji: emojiView })[shown]?.item ?? null
    readonly property var windowSections: sectionsOf(host.sources.windowItems)
    // DesktopEntries fills one entry at a time; lay the band out once the list has settled
    property var appSections: []
    property bool opened: false
    // the pages are built once the first frame is out, so the surface maps and takes the keyboard at once
    property bool ready: false
    property int closeDuration: 160
    property Region blurRegion: host.closing ? null : wholeScreen
    // the page on screen and which way the pages go
    property string shown: ""
    property int dir: 1
    property real slide: 1

    function setQuery(text) {
        search.text = text;
        search.forceActiveFocus();
    }

    // windows grouped by niri workspace; elsewhere one group
    function sectionsOf(windows) {
        if (windows.length === 0) return [];
        if (!Niri.active) return [{ key: "all", title: host.launcher.mode === "windows-here" ? "This workspace" : "All windows", items: windows }];
        const pool = Niri.windows.slice();
        const groups = [];
        for (const window of windows) {
            let at = pool.findIndex(w => w.app_id === window.detail && w.title === window.title);
            if (at < 0) at = pool.findIndex(w => w.app_id === window.detail);
            const ws = at < 0 ? null : Niri.workspaces.find(w => w.id === pool[at].workspace_id) ?? null;
            if (at >= 0) pool.splice(at, 1);
            let group = groups.find(g => g.ws === ws);
            if (!group) groups.push(group = { ws, items: [] });
            group.items.push(window);
        }
        const outputs = new Set(Niri.workspaces.map(w => w.output)).size;
        return groups
            .sort((a, b) => !a.ws - !b.ws || (a.ws?.output ?? "").localeCompare(b.ws?.output ?? "") || (a.ws?.idx ?? 0) - (b.ws?.idx ?? 0))
            .map(g => ({
                key: g.ws ? `${g.ws.id}` : "other",
                title: g.ws ? `${g.ws.name || `Workspace ${g.ws.idx}`}${outputs > 1 ? ` · ${g.ws.output}` : ""}` : "Other",
                note: g.ws?.is_focused ? "current" : `${g.items.length} ${g.items.length === 1 ? "window" : "windows"}`,
                accent: g.ws?.is_focused ?? false,
                items: g.items
            }));
    }

    function keyPressed(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (host.tabMode === "calc" && ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
            const entry = host.sources.shelfItems[event.key - Qt.Key_1];
            if (entry) host.pick(entry, null);
            event.accepted = true;
            return;
        }
        if (view?.key(event)) {
            event.accepted = true;
            return;
        }
        host.handleKey(event, view?.pageSize ?? 10);
    }

    Component.onCompleted: {
        appSections = Layout.appSections(host.sources.appItems);
        shown = host.tabMode;
        search.forceActiveFocus();
        opened = true;
    }

    Connections {
        target: root.Window.window
        enabled: !root.ready

        function onFrameSwapped() {
            root.ready = true;
        }
    }

    Region {
        id: wholeScreen

        item: root
    }

    // modes are pages: Tab slides this one out and the next one in from the side it lies on
    Connections {
        target: root.host

        function onTabModeChanged() {
            const ids = root.host.modes.map(m => m.id);
            const d = ids.indexOf(root.host.tabMode) - ids.indexOf(root.shown);
            // a Tab during the slide carries every page on from where it is; pages on screen stay visible throughout
            const pages = [appsPage, windowsPage, clipPage, emojiPage, calcPage];
            const was = pages.map(page => page.visible ? [page.opacity, page.x] : null);
            root.dir = Math.abs(d) === ids.length - 1 ? -Math.sign(d) : Math.sign(d) || 1;
            pages.forEach((page, i) => page.start(was[i]?.[0] ?? 0, was[i]?.[1] ?? root.dir * page.width * 0.4, was[i] !== null));
            root.slide = 0;
            root.shown = root.host.tabMode;
            turn.restart();
        }
    }

    Timer {
        id: settle

        interval: 40
        onTriggered: root.appSections = Layout.appSections(root.host.sources.appItems)
    }

    Connections {
        target: root.host.sources

        function onAppItemsChanged() {
            settle.restart();
        }
    }

    NumberAnimation {
        id: turn

        target: root
        property: "slide"
        from: 0
        to: 1
        duration: 300
        easing.type: Easing.OutQuart
    }

    // the dim over the blurred desktop
    Rectangle {
        anchors.fill: parent
        visible: root.host.dimmed
        color: Theme.light ? Qt.alpha(Base16.base00, 0.64) : Qt.alpha(Theme.crust, 0.77)
        opacity: root.opened && !root.host.closing ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.host.closing ? 140 : 240
                easing.type: root.host.closing ? Easing.InCubic : Easing.OutCubic
            }
        }
    }

    // closing scales the whole stage towards you while it fades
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

        Item {
            id: header

            // what the query may take: the row is centred, so the count's width is kept free on both sides
            readonly property real room: width - 2 * (meta.width + root.q * 0.4 + 80 * root.k) - glyph.width - root.q * 0.32
            // a long query shrinks to half size to stay on one line, and past that scrolls under the caret
            readonly property real size: Math.max(root.q * 0.5, Math.min(root.q, room / (search.text.length * 0.58 + 0.12)))

            y: root.headerTop
            width: parent.width
            height: root.q * 1.3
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

            // keeps clicks on the search from closing the launcher
            MouseArea {
                x: query.x
                width: meta.x + meta.width - query.x
                height: parent.height
                onClicked: search.forceActiveFocus()
            }

            Row {
                id: query

                anchors.centerIn: parent

                Glyph {
                    id: glyph

                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 2
                    text: root.mode?.glyph ?? ""
                    size: root.q * 0.42
                    color: Theme.accClock
                }

                Item {
                    width: root.q * 0.32
                    height: 1
                }

                TextInput {
                    id: search

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(contentWidth + header.size * 0.12, header.room)
                    clip: true
                    color: root.ink
                    selectionColor: Theme.accClock
                    selectedTextColor: Theme.onAccent
                    font.family: Theme.fontFamily
                    font.pixelSize: header.size
                    font.weight: Font.Thin
                    font.letterSpacing: -header.size * 0.02
                    cursorDelegate: Item {
                        width: header.size * 0.12

                        Rectangle {
                            x: header.size * 0.05
                            y: (search.height - height) / 2 - parent.y
                            width: Math.max(3, header.size * 0.045)
                            height: header.size * 0.92
                            radius: 3
                            color: Theme.accClock
                        }
                    }

                    onTextChanged: root.host.query = text
                    Keys.onPressed: event => root.keyPressed(event)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    leftPadding: root.q * 0.02
                    text: root.mode?.hint ?? ""
                    font.family: Theme.fontFamily
                    font.pixelSize: root.q
                    font.weight: Font.Thin
                    font.letterSpacing: -root.q * 0.02
                    color: Theme.overlay0
                }
            }

            Column {
                id: meta

                readonly property var count: {
                    const n = root.host.sources.items.length;
                    switch (root.host.tabMode) {
                    // the grid counts every match, Sources only the first 100
                    case "apps": return [root.view?.hits ?? (root.host.sources.query.trim() ? n : root.host.sources.appItems.length), "apps"];
                    case "windows": {
                        const spaces = Niri.active ? root.windowSections.length : 0;
                        return [n, spaces > 1 ? `windows on ${spaces} workspaces` : n === 1 ? "window" : "windows"];
                    }
                    case "clipboard": return [n, n === 1 ? "entry" : "entries"];
                    case "emoji": return [n, "emoji"];
                    }
                    return null;
                }

                anchors {
                    left: query.right
                    leftMargin: root.q * 0.4
                    verticalCenter: query.verticalCenter
                }
                spacing: 10 * root.k

                Row {
                    visible: meta.count !== null
                    spacing: root.q * 0.08

                    Txt {
                        text: meta.count?.[0] ?? ""
                        font.pixelSize: root.q * 0.19
                        font.weight: Font.Medium
                    }

                    Txt {
                        anchors.baseline: parent.children[0].baseline
                        text: meta.count?.[1] ?? ""
                        font.pixelSize: root.q * 0.19
                        font.weight: Font.Normal
                        color: Theme.fgDim
                    }
                }

                Row {
                    spacing: root.q * 0.11

                    Kbd {
                        key: "↵"
                        label: root.host.tabMode === "apps" ? "open" : root.host.tabMode === "windows" ? "switch" : "copy"
                        size: root.q * 0.12
                    }

                    Kbd {
                        key: "Esc"
                        label: "close"
                        size: root.q * 0.12
                    }
                }
            }
        }

        Item {
            id: pages

            x: 80 * root.k
            y: header.y + header.height + 24 * root.k
            width: parent.width - 2 * x
            height: pager.y - (root.big ? 18 : 10) - y

            Page {
                id: appsPage

                pad: root
                mode: "apps"
                kind: "app"

                Loader {
                    id: appsView

                    anchors.fill: parent
                    active: appsPage.visible && root.ready
                    sourceComponent: SectionGrid {
                        host: root.host
                        kind: "app"
                        big: root.big
                        sections: root.appSections
                        items: appsPage.items
                        active: appsPage.current
                    }
                }
            }

            Page {
                id: windowsPage

                pad: root
                mode: "windows"
                kind: "window"

                Loader {
                    id: windowsView

                    anchors.fill: parent
                    active: windowsPage.visible && root.ready
                    sourceComponent: SectionGrid {
                        host: root.host
                        kind: "window"
                        big: root.big
                        sections: root.windowSections
                        items: windowsPage.items
                        active: windowsPage.current
                    }
                }
            }

            Page {
                id: clipPage

                pad: root
                mode: "clipboard"
                kind: "clip"

                Loader {
                    id: clipView

                    anchors.fill: parent
                    active: clipPage.visible && root.ready
                    sourceComponent: ClipPage {
                        host: root.host
                        big: root.big
                        items: clipPage.items
                        active: clipPage.current
                    }
                }
            }

            Page {
                id: emojiPage

                pad: root
                mode: "emoji"
                kind: "emoji"

                Loader {
                    id: emojiView

                    anchors.fill: parent
                    active: emojiPage.visible && root.ready
                    sourceComponent: SectionGrid {
                        host: root.host
                        kind: "emoji"
                        big: root.big
                        // grouped when the emoji data carries Unicode groups, else one ranked grid
                        sections: {
                            const items = emojiPage.items;
                            if (items.length === 0) return [];
                            if (items[0].group === undefined) return [{ key: "all", title: root.host.sources.query.trim() ? "Matches" : "Emoji", items }];
                            const groups = [];
                            for (const item of items) {
                                let group = groups.find(g => g.key === item.group);
                                if (!group) groups.push(group = { key: item.group, title: item.group, items: [] });
                                group.items.push(item);
                            }
                            return groups;
                        }
                        items: emojiPage.items
                        active: emojiPage.current
                    }
                }
            }

            Page {
                id: calcPage

                readonly property string result: root.host.sources.calcResult
                readonly property real s: root.big ? 1 : 0.55
                readonly property real digits: Math.min(460 * s, (width - 300 * s) / Math.max(1, result.length * 0.56), height * 0.62)

                pad: root
                mode: "calc"
                kind: "calc"

                MouseArea {
                    anchors.fill: sum
                    visible: sum.visible
                }

                Column {
                    id: sum

                    anchors.centerIn: parent
                    visible: calcPage.result !== ""
                    // the thin digits sit low in their line box; pull the expression and the hints in
                    spacing: -calcPage.digits * 0.15

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Layout.pretty(root.host.sources.query)
                        textFormat: Text.PlainText
                        font.pixelSize: 34 * calcPage.s
                        font.weight: Font.Light
                        font.letterSpacing: 34 * calcPage.s * 0.02
                        color: Theme.fgDim
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 60 * calcPage.s

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "="
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.min(190 * calcPage.s, calcPage.digits * 0.42)
                            font.weight: Font.Thin
                            color: Theme.accClock
                        }

                        Text {
                            id: digits

                            text: calcPage.result
                            textFormat: Text.PlainText
                            font.family: Theme.fontFamily
                            font.pixelSize: calcPage.digits
                            font.weight: Font.Thin
                            font.letterSpacing: -calcPage.digits * 0.04
                            lineHeightMode: Text.FixedHeight
                            lineHeight: calcPage.digits * 1.05
                            color: root.ink

                            // the number copies on click too
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.host.run(root.host.currentItem)
                            }
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: 26 * calcPage.s
                        spacing: 28 * calcPage.s

                        Kbd {
                            key: "↵"
                            label: `copy ${calcPage.result.length > 24 ? calcPage.result.slice(0, 23) + "…" : calcPage.result}`
                            size: Math.max(13, 20 * calcPage.s)
                        }

                        Kbd {
                            visible: root.host.sources.shelfItems.length > 0
                            key: `Ctrl 1–${Math.min(5, root.host.sources.shelfItems.length)}`
                            label: "recall from history"
                            size: Math.max(13, 20 * calcPage.s)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: calcPage.result === ""
                    text: root.host.sources.emptyText
                    font.family: Theme.fontFamily
                    font.pixelSize: 64 * calcPage.s
                    font.weight: Font.Thin
                    color: Theme.overlay0
                }
            }

            // nothing matched: the faded map stays, this says why
            Rectangle {
                anchors.centerIn: parent
                width: none.implicitWidth + 72 * root.k
                height: none.implicitHeight + 36 * root.k
                radius: height / 2
                color: Theme.light ? Qt.alpha(Base16.base00, 0.85) : Qt.alpha(Base16.mantle, 0.85)
                border.width: 1
                border.color: Qt.alpha(Theme.fg, 0.12)
                opacity: root.view?.empty && root.slide === 1 ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                MouseArea {
                    anchors.fill: parent
                }

                Txt {
                    id: none

                    anchors.centerIn: parent
                    text: root.host.sources.emptyText
                    textFormat: Text.PlainText
                    font.pixelSize: 28 * root.k
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }
            }
        }

        MouseArea {
            x: pager.x
            y: pager.y
            width: pager.width
            height: pager.height
        }

        // the page dots are the modes; the active one widens into a labelled capsule
        Row {
            id: pager

            anchors.horizontalCenter: parent.horizontalCenter
            y: dock.y - (root.big ? 22 : 14) - height
            height: root.dot
            spacing: 14 * root.k
            opacity: root.opened ? 1 : 0
            transform: Translate {
                y: root.opened ? 0 : 40

                Behavior on y {
                    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            Kbd {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 12 * root.k
                key: "⇧ Tab"
                size: Math.max(11, 14 * root.k)
            }

            Repeater {
                model: root.host.modes

                delegate: Rectangle {
                    id: dot

                    required property var modelData
                    readonly property bool on: root.host.tabMode === modelData.id

                    width: on ? label.implicitWidth + glyph.width + 46 * root.k : root.dot
                    height: root.dot
                    radius: height / 2
                    clip: true
                    color: on ? Theme.accClock : dotMouse.containsMouse ? Qt.alpha(Theme.fg, 0.16) : Qt.alpha(Theme.fg, 0.09)

                    Behavior on width {
                        NumberAnimation { duration: 300; easing.type: Easing.OutQuart }
                    }

                    Glyph {
                        id: glyph

                        x: dot.on ? 16 * root.k : (dot.width - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        text: dot.modelData.glyph
                        size: (dot.on ? 22 : 20) * root.k
                        color: dot.on ? Theme.onAccent : dotMouse.containsMouse ? Theme.fg : Theme.fgDim
                    }

                    Txt {
                        id: label

                        anchors {
                            left: glyph.right
                            leftMargin: 10 * root.k
                            verticalCenter: parent.verticalCenter
                        }
                        opacity: dot.on ? 1 : 0
                        text: dot.modelData.label
                        textFormat: Text.PlainText
                        font.pixelSize: 17 * root.k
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
                        onClicked: root.host.setMode(dot.modelData.id)
                    }
                }
            }

            Kbd {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 12 * root.k
                key: "Tab"
                size: Math.max(11, 14 * root.k)
            }
        }

        Dock {
            id: dock

            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - (root.big ? 36 : 22) - implicitHeight
            width: implicitWidth
            height: implicitHeight
            host: root.host
            size: root.big ? 68 : 50
            transform: Translate {
                y: root.opened ? 0 : 40

                Behavior on y {
                    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    // one mode's page; one that is leaving keeps the items it showed while it slides out
    component Page: Item {
        id: page

        property var pad
        property string mode
        property string kind
        readonly property bool current: pad.shown === mode
        readonly property bool leaving: out && !current && pad.slide < 1
        property var items: []
        // where the slide started this page, and whether it was on screen then
        property bool out: false
        property real o0: 0
        property real x0: 0

        function start(opacity, x, out) {
            o0 = opacity;
            x0 = x;
            page.out = out;
        }

        width: parent.width
        height: parent.height
        x: current ? x0 * (1 - pad.slide) : leaving ? x0 - pad.slide * pad.dir * width * 0.4 : 0
        opacity: current ? o0 + (1 - o0) * pad.slide : leaving ? o0 * (1 - pad.slide) : 0
        visible: current || leaving

        Binding on items {
            when: page.current && (page.pad.host.sources.items.length === 0 || page.pad.host.sources.items[0].kind === page.kind)
            value: page.pad.host.sources.items
            restoreMode: Binding.RestoreNone
        }
    }
}
