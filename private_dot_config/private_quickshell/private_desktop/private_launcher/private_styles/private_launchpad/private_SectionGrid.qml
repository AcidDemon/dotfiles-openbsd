import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Match.js" as Match
import "Layout.js" as Layout

// sections of tiles in fixed places: apps by category, emoji, windows by workspace. The cell size is the
// largest at which every section fits; typing fades what does not match in place, and one plate marks the
// selection and glides between cells.
Item {
    id: grid

    required property var host
    required property string kind
    required property bool big
    property var sections: []
    property var items: []
    property bool active: true
    readonly property string query: host.sources.query.trim()
    readonly property bool filtering: kind !== "emoji" && query !== ""
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    // what is left of a tile that does not match; light themes need more of it to stay legible
    readonly property real faded: Theme.light ? 0.4 : 0.22
    readonly property var size: ({
        id: `${kind} ${big}`,
        max: kind === "emoji" ? (big ? 196 : 120) : kind === "window" ? (big ? 490 : 330) : (big ? 276 : 150),
        min: kind === "emoji" ? (big ? 120 : 84) : kind === "window" ? (big ? 300 : 230) : (big ? 120 : 88),
        at: p => grid.metrics(p)
    })
    readonly property var lay: Layout.fit(sections.map(s => ({ count: s.items.length, label: s.title.length + 10 })), width, height, size)
    readonly property var cells: Layout.cells(sections, lay, width)
    readonly property var byKey: {
        const out = {};
        for (const cell of cells) out[cell.key] = cell;
        return out;
    }
    readonly property var ranks: {
        const out = {};
        items.forEach((item, i) => out[item.key] = i);
        return out;
    }
    // Sources ranks only the first 100 apps; the fade, the counts and the arrows need every match
    readonly property var matches: {
        if (kind !== "app" || !filtering) return ranks;
        const out = {};
        for (const item of Match.rank(host.sources.appItems, query, Infinity)) out[item.key] = true;
        return out;
    }
    readonly property int hits: filtering ? cells.filter(c => c.key in matches).length : cells.length
    readonly property var headers: sections.filter(s => s.items.length > 0).map((section, i) => ({ key: section.key, section, box: lay.boxes[i] })).filter(h => h.box)
    property string selKey: ""
    readonly property var selected: byKey[selKey] ?? null
    readonly property bool empty: hits === 0
    readonly property int pageSize: 10

    // cell measures at pitch p; the app sizes run from the laptop design (150) to the ultrawide one (276)
    function metrics(p) {
        const name = big ? 20 : 15;
        if (kind === "emoji") {
            const k = p / 196;
            return { w: p, h: p * 1.43, rowGap: p * 0.43, header: name * 1.35 + 26, gap: 120 * k, lineGap: 24 * k, char: name * 0.6, name, k, glyph: Math.min(110, p * 0.61), radius: 40 * k };
        }
        if (kind === "window") {
            const k = p / 490;
            return { w: p, h: p * 0.6 + 30 * k, rowGap: 30 * k, header: name * 1.35 + 26, gap: 90 * k, lineGap: 36 * k, char: name * 0.6, name, k, inset: 12 * k, radius: 24 * k };
        }
        const t = Math.max(0, Math.min(1, (p - 150) / 126));
        const ic = p >= 150 ? 84 + 84 * t : p * 0.56;
        // below the laptop design's cell the padding gives way before the type does
        const small = Math.max(0, Math.min(1, (p - 88) / 62));
        const label = p >= 150 ? 15 + 5 * t : Math.max(12, p * 0.1);
        const pad = p >= 150 ? 8 + 10 * t : 4 + 4 * small;
        const gapName = p >= 150 ? 6 + 8 * t : 4;
        const rowGap = p >= 150 ? 8 + 6 * t : 4 + 4 * small;
        return {
            w: p,
            h: pad + ic + gapName + label * 2.7 + 6 + pad + rowGap,
            rowGap,
            header: name * 1.35 + 26,
            gap: p >= 150 ? 60 + 90 * t : p * 0.4,
            lineGap: 24 + 12 * t,
            char: name * 0.6,
            name,
            k: p / 276,
            ic,
            label,
            detail: p >= 150 ? 12.5 + 3.5 * t : Math.max(11, p * 0.083),
            pad,
            gapName,
            radius: ic * 0.26
        };
    }

    function follow() {
        if (active) selKey = host.currentItem?.key ?? "";
    }

    // ranked entries go through the host so Ctrl+J/K and Enter agree; apps past the host's 100 are held here
    function pick(cell) {
        if (cell.key in ranks) host.select(ranks[cell.key]);
        else selKey = cell.key;
    }

    function step(dx, dy) {
        const rects = cells.filter(c => !filtering || c.key in matches);
        if (rects.length === 0) return;
        const from = rects.findIndex(c => c.key === selKey);
        if (from < 0) {
            pick(rects[0]);
            return;
        }
        let to = Layout.neighbour(rects, from, dx, dy, dx ? 10 : 0.25);
        if (to < 0 && dx) to = Layout.reading(rects, from, dx);
        if (to >= 0) pick(rects[to]);
    }

    function key(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (ctrl && filtering && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            const item = items[event.key - Qt.Key_1];
            if (item) host.run(item);
            return true;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false;
        switch (event.key) {
        case Qt.Key_Left: step(-1, 0); return true;
        case Qt.Key_Right: step(1, 0); return true;
        case Qt.Key_Up: step(0, -1); return true;
        case Qt.Key_Down: step(0, 1); return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (!selected) return false;
            host.run(selected.item);
            return true;
        }
        return false;
    }

    // scrolls only as far as the selection needs, and back to the top when everything fits
    function reveal() {
        let y = flick.contentY;
        if (selected) {
            const top = content.y + selected.y - lay.m.header;
            const bottom = content.y + selected.y + selected.h + lay.m.rowGap;
            if (top < y) y = top;
            else if (bottom > y + flick.height) y = bottom - flick.height;
        }
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, y));
    }

    Component.onCompleted: follow()
    onActiveChanged: follow()
    onSelectedChanged: reveal()
    onHeightChanged: reveal()
    onLayChanged: reveal()

    Connections {
        target: grid.host

        function onCurrentChanged() {
            grid.follow();
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, grid.lay.height)
        interactive: grid.lay.height > height
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds

        Behavior on contentY {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        // a scrolling band takes the presses, so its empty space closes like the window's does
        MouseArea {
            width: flick.contentWidth
            height: flick.contentHeight
            onClicked: grid.host.close()
        }

        Item {
            id: content

            y: Math.max(0, (flick.height - grid.lay.height) / 2)
            width: flick.width
            height: grid.lay.height

            Repeater {
                model: grid.headers

                delegate: Item {
                    id: header

                    required property var modelData
                    readonly property var section: modelData.section
                    readonly property int hits: grid.filtering ? section.items.filter(i => i.key in grid.matches).length : -1

                    x: modelData.box.x
                    y: modelData.box.y
                    width: modelData.box.width
                    height: grid.lay.m.header
                    opacity: hits === 0 ? 0.45 : 1

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }

                    Txt {
                        id: title

                        x: 18 * grid.lay.m.name / 20
                        y: 0
                        text: header.section.title
                        textFormat: Text.PlainText
                        font.pixelSize: grid.lay.m.name
                        font.weight: Font.DemiBold
                        color: header.section.accent ? Theme.accClock : Theme.fg
                    }

                    Txt {
                        anchors {
                            left: title.right
                            leftMargin: 12 * grid.lay.m.name / 20
                            baseline: title.baseline
                        }
                        text: header.hits >= 0 ? `${header.hits} of ${header.section.items.length}` : header.section.note ?? `${header.section.items.length}`
                        textFormat: Text.PlainText
                        font.pixelSize: grid.lay.m.name * 0.8
                        font.weight: Font.Normal
                        color: Theme.fgDim
                    }

                    Rectangle {
                        y: title.height + 12 * grid.lay.m.name / 20
                        width: parent.width
                        height: 1
                        color: Qt.alpha(Theme.fg, 0.14)
                    }
                }
            }

            // the one plate: it glides between cells, and only appears without gliding
            Rectangle {
                id: plate

                readonly property var at: grid.selected

                x: at?.x ?? 0
                y: at?.y ?? 0
                width: at?.w ?? 0
                height: at?.h ?? 0
                radius: grid.lay.m.radius
                color: Qt.alpha(Theme.accClock, 0.16)
                border.width: 3
                border.color: Theme.accClock
                opacity: at && (!grid.filtering || at.key in grid.matches) ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                Behavior on x {
                    enabled: plate.opacity > 0.99
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                Behavior on y {
                    enabled: plate.opacity > 0.99
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }
            }

            Repeater {
                model: ScriptModel {
                    values: grid.cells
                    objectProp: "key"
                }
                delegate: grid.kind === "emoji" ? emojiTile : grid.kind === "window" ? windowTile : appTile
            }
        }
    }

    Component {
        id: appTile

        AppTile {
            view: grid
        }
    }

    Component {
        id: emojiTile

        EmojiTile {
            view: grid
        }
    }

    Component {
        id: windowTile

        WindowTile {
            view: grid
        }
    }

    // what every tile shares: its cell, rank, the fade for non-matches and the ripple on open
    component Tile: Item {
        id: tile

        required property var modelData
        property var view
        readonly property var cell: view.byKey[modelData.key] ?? modelData
        readonly property var m: view.lay.m
        readonly property int rank: view.ranks[modelData.key] ?? -1
        readonly property bool matched: !view.filtering || modelData.key in view.matches
        readonly property bool selected: view.selKey === modelData.key
        readonly property string typed: matched ? view.query : ""
        property real fade: matched ? 1 : 0
        property real intro: 0

        x: cell.x
        y: cell.y
        width: cell.w
        height: cell.h
        z: selected ? 2 : 0
        opacity: intro * (view.faded + (1 - view.faded) * fade)
        scale: (0.88 + 0.12 * intro) * (0.84 + 0.16 * fade)

        Behavior on fade {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        // ripples out from the middle of the band, 6 ms per cell
        SequentialAnimation on intro {
            PauseAnimation { duration: Math.min(240, tile.cell.dist * 6) }
            NumberAnimation { to: 1; duration: 240; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: if (tile.matched) tile.view.pick(tile.cell)
            onClicked: tile.view.host.run(tile.cell.item)
        }
    }

    // the top nine matches carry their rank; the best one in accent, so the order shows while fixed places stay
    component Rank: Rectangle {
        property int rank: -1

        visible: rank >= 0 && rank < 9
        radius: width / 2
        color: rank === 0 ? Theme.accClock : Theme.light ? Base16.base00 : Base16.base02
        border.width: rank === 0 ? 0 : 1
        border.color: Qt.alpha(Theme.fg, 0.25)

        Txt {
            anchors.centerIn: parent
            text: parent.rank + 1
            font.pixelSize: parent.width * 0.55
            font.weight: Font.Bold
            color: parent.rank === 0 ? Theme.onAccent : Theme.fg
        }
    }

    component AppTile: Tile {
        id: app

        IconImage {
            anchors.horizontalCenter: parent.horizontalCenter
            y: app.m.pad - (app.selected ? 2 : 0)
            width: app.m.ic
            height: app.m.ic
            asynchronous: true
            source: (Quickshell.iconPath(app.cell.item.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true))
            scale: app.selected ? 1.06 : 1

            Behavior on scale {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Behavior on y {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }

        Rank {
            x: (app.width - app.m.ic) / 2 - width * 0.3
            y: app.m.pad - width * 0.3
            width: Math.max(24, app.m.ic * 0.28)
            height: width
            rank: app.view.filtering ? app.rank : -1
        }

        Rectangle {
            id: chip

            // inside the plate's 3 px ring
            readonly property real most: app.width - 10
            readonly property real inner: most - app.m.label * 0.5

            anchors.horizontalCenter: parent.horizontalCenter
            y: app.m.pad + app.m.ic + app.m.gapName
            width: Math.min(most, name.contentWidth + app.m.label * 1.2)
            height: name.height + app.m.label * 0.3
            radius: app.m.label * 0.5
            color: app.selected ? Theme.accClock : "transparent"

            Txt {
                id: name

                anchors.centerIn: parent
                width: Math.min(implicitWidth, chip.inner)
                // two lines cut around the match, never through it
                text: Layout.mark(Layout.nameCut(app.cell.item.title, app.typed, Math.floor(chip.inner / (app.m.label * 0.6))), app.typed, app.selected ? Theme.onAccent : Theme.matchOnDark)
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: app.m.label
                font.weight: app.selected ? Font.Bold : Font.Medium
                color: app.selected ? Theme.onAccent : app.view.ink
            }
        }

        // cut around the match, never through it
        Txt {
            id: detail

            anchors.horizontalCenter: parent.horizontalCenter
            y: chip.y + chip.height + 3
            width: app.width - 16
            visible: app.matched && name.lineCount < 2
            horizontalAlignment: Text.AlignHCenter
            text: Layout.mark(Layout.excerpt(app.cell.item.detail ?? "", app.typed, Math.floor(width / Math.ceil(app.m.detail * 0.6))), app.typed, Theme.matchOnDark)
            textFormat: Text.StyledText
            elide: Text.ElideRight
            font.pixelSize: app.m.detail
            font.weight: Font.Normal
            color: app.selected ? Theme.fg : Theme.fgDim
        }
    }

    component EmojiTile: Tile {
        id: emoji

        Text {
            anchors.centerIn: parent
            text: emoji.cell.item.glyph
            font.family: "Noto Color Emoji"
            font.pixelSize: emoji.m.glyph
            scale: emoji.selected ? 1.06 : 1

            Behavior on scale {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }

        MouseArea {
            anchors.fill: label
            visible: emoji.selected
            onClicked: emoji.view.host.run(emoji.cell.item)
        }

        // the name only under the selected one
        Column {
            id: label

            anchors {
                top: parent.bottom
                topMargin: 12 * emoji.m.k
                horizontalCenter: parent.horizontalCenter
            }
            visible: emoji.selected
            spacing: 6 * emoji.m.k

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: name.implicitWidth + 28 * emoji.m.k
                height: name.implicitHeight + 4 * emoji.m.k
                radius: 10 * emoji.m.k

                color: Theme.accClock

                Txt {
                    id: name

                    anchors.centerIn: parent
                    text: Layout.mark(emoji.cell.item.title, emoji.view.query, Theme.onAccent)
                    textFormat: Text.StyledText
                    font.pixelSize: Math.max(13, 20 * emoji.m.k)
                    font.weight: Font.Bold
                    color: Theme.onAccent
                }
            }

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, emoji.width * 3)
                text: `U+${emoji.cell.item.glyph.codePointAt(0).toString(16).toUpperCase()}  ${emoji.cell.item.detail}`
                textFormat: Text.PlainText
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Math.max(11, 15 * emoji.m.k)
                font.weight: Font.Normal
                color: Theme.fgDim
            }
        }
    }

    // niri has no per-window capture, so the card carries the window instead: a title bar, the app's icon, its title
    component WindowTile: Tile {
        id: win

        readonly property string app: DesktopEntries.heuristicLookup(cell.item.detail)?.name ?? cell.item.detail
        readonly property real k: m.k

        Rectangle {
            id: card

            anchors {
                fill: parent
                margins: win.m.inset
            }
            radius: 14 * win.k
            color: Base16.base00
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.1)

            Rectangle {
                id: bar

                x: 1
                y: 1
                width: parent.width - 2
                height: 40 * win.k
                topLeftRadius: card.radius - 1
                topRightRadius: card.radius - 1
                color: Base16.mantle

                IconImage {
                    id: small

                    x: 16 * win.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20 * win.k
                    height: width
                    source: (Quickshell.iconPath(win.cell.item.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true))
                }

                Txt {
                    anchors {
                        left: small.right
                        leftMargin: 10 * win.k
                        right: space.left
                        rightMargin: 12 * win.k
                        verticalCenter: parent.verticalCenter
                    }
                    text: Layout.mark(win.app, win.typed, Theme.matchOnDark)
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(12, 16 * win.k)
                    color: win.selected ? Theme.fg : Theme.fgDim
                }

                // the workspace, where niri tells it
                Txt {
                    id: space

                    anchors {
                        right: parent.right
                        rightMargin: 16 * win.k
                        verticalCenter: parent.verticalCenter
                    }
                    text: win.cell.group !== "all" ? win.view.sections.find(s => s.key === win.cell.group)?.title ?? "" : ""
                    textFormat: Text.PlainText
                    font.pixelSize: Math.max(11, 14 * win.k)
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }
            }

            IconImage {
                id: icon

                x: 30 * win.k
                y: bar.height + (parent.height - bar.height - height) / 2
                width: 120 * win.k
                height: width
                asynchronous: true
                source: (Quickshell.iconPath(win.cell.item.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true))
                scale: win.selected ? 1.06 : 1

                Behavior on scale {
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }
            }

            Column {
                anchors {
                    left: icon.right
                    leftMargin: 28 * win.k
                    right: parent.right
                    rightMargin: 26 * win.k
                    verticalCenter: icon.verticalCenter
                }
                spacing: 8 * win.k

                Txt {
                    width: parent.width
                    text: Layout.mark(win.cell.item.title, win.typed, Theme.matchOnDark)
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(14, 22 * win.k)
                    font.weight: win.selected ? Font.DemiBold : Font.Medium
                    color: win.view.ink
                }

                Txt {
                    width: parent.width
                    text: Layout.mark(win.cell.item.detail, win.typed, Theme.matchOnDark)
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(11, 15 * win.k)
                    font.weight: Font.Normal
                    color: Theme.fgDim
                }
            }
        }

        Rank {
            x: win.m.inset - width * 0.35
            y: win.m.inset - width * 0.35
            width: Math.max(18, 30 * win.k)
            height: width
            rank: win.view.filtering ? win.rank : -1
        }
    }
}
