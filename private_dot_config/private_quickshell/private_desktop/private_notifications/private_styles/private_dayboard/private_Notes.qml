import QtQuick
import qs.bar
import qs.notifications
import qs.theme
import "../../../launcher/styles/launchpad/Layout.js" as Layout
import "Board.js" as Board

// the notifications as a masonry of app sections; filtering sinks what does not match where it stands
Item {
    id: page

    required property var board
    required property var look
    readonly property var host: board.host
    readonly property real k: look.k
    property int maxCols: 3
    readonly property real colW: 540 * k
    readonly property real gap: 30 * k
    readonly property real band: maxCols * colW + (maxCols - 1) * gap
    property bool active: true
    readonly property var groups: Board.sections(Notifs.entries)
    readonly property int cols: Math.max(1, Math.min(maxCols, groups.length))
    property var layout: ({ places: {}, homes: {}, height: 0 })
    // entry key to its card, for the ring and the arrow keys
    property var cards: ({})
    property var ringAt: null
    // the first layout is not a move
    property bool laid: false

    function relayout() {
        const sizes = [];
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (item) sizes.push({ key: item.modelData.key, h: item.implicitHeight });
        }
        layout = Board.arrange(sizes, cols, colW, gap, laid ? layout.homes : {});
        Qt.callLater(follow);
        look.settle();
    }

    function rectOf(key) {
        const card = cards[key];
        const place = card && layout.places[card.home];
        if (!place) return null;
        const at = card.mapToItem(card.holder, 0, 0);
        return { x: place.x + at.x, y: place.y + at.y, w: card.width, h: card.height, r: card.radius, quiet: card.quiet };
    }

    function follow() {
        ringAt = rectOf(host.currentEntry?.key);
        reveal();
        look.settle();
    }

    // scrolls only as far as the selection needs; a section's first card brings its header along
    function reveal() {
        let y = flick.contentY;
        if (ringAt) {
            const top = content.y + ringAt.y - 80 * k;
            const bottom = content.y + ringAt.y + ringAt.h + 14 * k;
            if (top < y) y = top;
            else if (bottom > y + flick.height) y = bottom - flick.height;
        }
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, y));
    }

    function move(dx, dy) {
        const entries = host.entries;
        const rects = entries.map(entry => rectOf(entry.key));
        if (rects.length === 0 || rects.includes(null)) return;
        // Up and Down keep to their column, Left and Right go to the nearest card beside this one
        const to = host.current < 0 ? 0 : Layout.neighbour(rects, host.current, dx, dy, dx ? 1 : 1e6);
        if (to >= 0 && (dx !== 0 || host.current < 0 || Math.abs(rects[to].x - rects[host.current].x) < colW / 2)) host.select(entries[to]);
    }

    implicitWidth: band
    implicitHeight: layout.height + 12 * k

    onGroupsChanged: Qt.callLater(relayout)
    onHeightChanged: reveal()

    Connections {
        target: page.host

        function onCurrentEntryChanged() {
            page.follow();
        }
    }

    Flickable {
        id: flick

        // room for the ring and the lift, which a clip would cut
        x: -10
        y: -10
        width: parent.width + 20
        height: parent.height + 10
        contentWidth: width
        contentHeight: Math.max(height, page.layout.height + 22 * page.k)
        interactive: contentHeight > height + 1
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        onContentYChanged: page.look.settle()

        Component.onCompleted: page.look.viewport = flick

        Behavior on contentY {
            enabled: !flick.moving
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        // a scrolling masonry takes the presses, so its empty space closes like the window's does
        MouseArea {
            width: flick.contentWidth
            height: flick.contentHeight
            onClicked: page.host.close()
        }

        Item {
            id: content

            x: 10 + (page.band - page.cols * (page.colW + page.gap) + page.gap) / 2
            y: 10
            width: page.band
            height: page.layout.height

            Repeater {
                id: repeater

                model: KeyedModel {
                    items: page.groups
                }

                delegate: Section {
                    view: page
                }
            }

            Rectangle {
                id: ring

                readonly property var at: page.ringAt
                readonly property real lift: at?.quiet ? 0 : 6 * page.k
                readonly property bool shown: page.laid && page.active && at !== null && !page.board.leaving[page.host.currentEntry?.key]

                z: 2
                x: (at?.x ?? 0) - 4
                y: (at?.y ?? 0) - lift - 4
                width: (at?.w ?? 0) + 8
                height: (at?.h ?? 0) + 8
                radius: (at?.r ?? 0) + 4
                color: "transparent"
                border.width: 4
                border.color: Theme.accClock
                opacity: shown ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                Behavior on x {
                    enabled: ring.opacity > 0.9
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                Behavior on y {
                    enabled: ring.opacity > 0.9
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                Behavior on height {
                    enabled: ring.opacity > 0.9
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                // what Enter and Delete do, as a tab on the ring
                Rectangle {
                    anchors {
                        right: parent.right
                        rightMargin: ring.at?.quiet ? 10 * page.k : 22 * page.k
                    }
                    y: ring.at?.quiet ? (parent.height - height) / 2 : 2 - height / 2
                    width: tab.implicitWidth
                    height: 32 * Math.max(0.9, page.k)
                    radius: 12 * page.k
                    color: Theme.accClock
                    visible: ring.opacity > 0

                    Row {
                        id: tab

                        height: parent.height

                        TabKey {
                            look: page.look
                            text: `↵ ${page.board.enterLabel}`
                            onClicked: page.host.run(page.host.currentEntry)
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 16 * page.k
                            color: Qt.alpha(Theme.onAccent, 0.4)
                        }

                        TabKey {
                            look: page.look
                            glyph: true
                            text: "\u{F0156}"
                            onClicked: page.board.dismiss([page.host.currentEntry])
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        x: parent.width + 16 * page.k
        y: (parent.height - height) * flick.contentY / Math.max(1, flick.contentHeight - flick.height)
        visible: flick.interactive && page.laid
        width: 5
        height: Math.max(40, parent.height * flick.height / flick.contentHeight)
        radius: 2.5
        color: Theme.accClock
    }

    component TabKey: Item {
        id: tabKey

        property var look
        property string text: ""
        property bool glyph: false

        signal clicked

        width: label.implicitWidth + 24 * look.k
        height: parent.height

        Txt {
            id: label

            anchors.centerIn: parent
            text: tabKey.text
            textFormat: Text.PlainText
            font.family: tabKey.glyph ? Theme.iconFamily : Theme.fontFamily
            font.pixelSize: look.px(15)
            font.weight: tabKey.glyph ? Font.Normal : Font.Bold
            color: Theme.onAccent
            opacity: press.containsMouse ? 0.7 : 1
        }

        MouseArea {
            id: press

            anchors.fill: parent
            hoverEnabled: true
            onClicked: tabKey.clicked()
        }
    }

    component Section: Item {
        id: section

        required property var modelData
        property var view
        readonly property var group: view.groups.find(g => g.key === modelData.key) ?? modelData
        readonly property var place: view.layout.places[modelData.key] ?? null
        readonly property var matching: group.entries.filter(e => view.host.entries.some(h => h.key === e.key))
        readonly property bool gone: group.entries.every(e => view.board.leaving[e.key])
        property real intro: 0

        x: place?.x ?? 0
        y: place?.y ?? 0
        width: view.colW
        height: implicitHeight
        implicitHeight: stack.implicitHeight
        z: matching.some(e => e.key === view.host.currentEntry?.key) ? 1 : 0
        opacity: intro
        scale: 0.94 + 0.06 * intro
        visible: place !== null

        onImplicitHeightChanged: Qt.callLater(view.relayout)
        onPlaceChanged: {
            if (!place || intro > 0 || ripple.running) return;
            if (!view.laid) wait.duration = Math.abs(place.x + view.colW / 2 - view.cols * (view.colW + view.gap) / 2) / view.colW * 40;
            ripple.start();
        }
        Component.onCompleted: Qt.callLater(view.relayout)

        // outward from the screen's centre column
        SequentialAnimation {
            id: ripple

            PauseAnimation {
                id: wait

                duration: 0
            }

            NumberAnimation {
                target: section
                property: "intro"
                to: 1
                duration: 240
                easing.type: Easing.OutCubic
            }

            ScriptAction { script: section.view.laid = true }
        }

        Behavior on x {
            enabled: section.view.laid
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            enabled: section.view.laid
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        Column {
            id: stack

            width: parent.width
            spacing: 14 * section.view.k

            Tag {
                look: section.view.look
                scrolls: true
                blurred: opacity > 0.5
                icon: section.group.quiet ? "" : section.view.look.iconOf(section.group.entries[0].newest)
                title: section.group.quiet ? "Low priority" : section.group.entries[0].name
                note: section.matching.reduce((n, e) => n + e.items.length, 0)
                // only what is found: the faded ones are not up for dismissal
                actionGlyph: section.matching.length > 0 ? "\u{F0156}" : ""
                opacity: section.gone ? 0 : section.matching.length === 0 ? 0.22 : 1
                onActed: section.view.board.dismiss(section.matching)

                Behavior on opacity {
                    NumberAnimation { duration: 160 }
                }
            }

            Column {
                id: loud

                width: parent.width
                visible: !section.group.quiet
                spacing: 18 * section.view.k

                Repeater {
                    model: KeyedModel {
                        items: section.group.quiet ? [] : section.group.entries
                    }

                    delegate: Slot {
                        id: slot

                        view: section.view
                        holder: section
                        width: section.width
                        implicitHeight: card.implicitHeight
                        radius: card.radius

                        NoteCard {
                            id: card

                            anchors.fill: parent
                            entry: slot.entry
                            look: section.view.look
                            selected: slot.selected
                            numbered: slot.selected && section.view.host.query === ""
                            sunk: !slot.matched
                            leaving: slot.leaving
                            onHovered: (event, area) => section.view.board.point(slot.entry, event, area)
                            onRun: action => section.view.host.run(slot.entry, action)
                            onDismiss: section.view.board.dismiss([slot.entry])
                        }
                    }
                }
            }

            Glass {
                look: section.view.look
                scrolls: true
                visible: section.group.quiet
                blurred: opacity > 0.5
                width: parent.width
                height: lines.implicitHeight + 14 * section.view.k
                opacity: section.gone ? 0 : section.matching.length === 0 ? 0.5 : 1

                Behavior on opacity {
                    NumberAnimation { duration: 160 }
                }

                Column {
                    id: lines

                    x: 7 * section.view.k
                    y: 7 * section.view.k
                    width: parent.width - 2 * x

                    Repeater {
                        model: KeyedModel {
                            items: section.group.quiet ? section.group.entries : []
                        }

                        delegate: Slot {
                            id: line

                            view: section.view
                            holder: section
                            quiet: true
                            width: lines.width
                            implicitHeight: row.implicitHeight
                            radius: row.radius

                            QuietRow {
                                id: row

                                anchors.fill: parent
                                entry: line.entry
                                look: section.view.look
                                selected: line.selected
                                sunk: !line.matched
                                leaving: line.leaving
                                onHovered: (event, area) => section.view.board.point(line.entry, event, area)
                                onRun: action => section.view.host.run(line.entry, action)
                            }
                        }
                    }
                }
            }
        }
    }

    // an entry's place in its section, and where the view finds it
    component Slot: Item {
        id: place

        required property var modelData
        property var view
        property Item holder
        property bool quiet: false
        property real radius: 0
        readonly property string home: holder?.modelData.key ?? ""
        readonly property string key: modelData.key
        readonly property var entry: Notifs.entries.find(e => e.key === key) ?? modelData
        readonly property bool matched: view.host.entries.some(e => e.key === key)
        readonly property bool selected: view.active && view.host.currentEntry?.key === key
        readonly property bool leaving: !!view.board.leaving[key]

        height: implicitHeight
        onHeightChanged: Qt.callLater(view.relayout)

        Component.onCompleted: view.cards[key] = place
        Component.onDestruction: if (view?.cards[key] === place) delete view.cards[key]
    }
}
