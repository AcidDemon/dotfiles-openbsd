import QtQuick
import QtQuick.Effects
import Quickshell
import qs.bar
import qs.notifications
import qs.theme
import "bento"
import "../Notify.js" as Notify

// Loose compartments under the bell, three modules wide, in the panel's order: critical on top,
// and a sender's messages share one tile.
Item {
    id: root

    required property var host
    readonly property var entries: Notify.entriesOf(Notifs.popups)
    readonly property int shownTiles: 5
    readonly property int hiddenCount: entries.slice(shownTiles).reduce((sum, entry) => sum + entry.items.length, 0)
    // room for the shadow on the left
    readonly property real windowWidth: stack.width + 30 + 18
    readonly property Item maskItem: stack
    property var blurs: []
    readonly property Region blurRegion: Region {
        regions: root.blurs
    }

    // Every tile gets its own y, so one can move while another still grows or leaves.
    function place() {
        let y = 0;
        const blurred = [];
        for (let i = 0; i < tiles.count; i++) {
            const tile = tiles.itemAt(i);
            if (!tile) continue;
            tile.restY = y;
            if (tile.solid) blurred.push(tile.blur);
            if (tile.visible && !tile.leaving) y += tile.height + 10;
        }
        blurs = blurred;
        stack.height = Math.max(0, y - 10) + (hiddenCount > 0 ? 10 + more.height : 0);
    }

    onEntriesChanged: Qt.callLater(place)

    Item {
        id: stack

        x: 30
        // the window starts at the bar's lower edge
        y: 14
        width: 3 * Kit.moduleOf(root.host.screen) + 2 * Kit.gap

        // one timer running out would move the others away under the pointer, so it stops them all
        HoverHandler {
            id: hover
        }

        Repeater {
            id: tiles

            model: KeyedModel {
                items: root.entries
            }

            delegate: Item {
                id: tile

                required property var modelData
                required property int index
                // what was shown when the exit began; its messages go together
                property var frozen: null
                readonly property var entry: frozen ?? modelData
                readonly property var newest: entry.newest
                readonly property bool quiet: entry.level === "low"
                readonly property bool critical: entry.level === "critical"
                readonly property bool leaving: life.leaving
                readonly property bool solid: visible && opacity > 0.5
                readonly property Region blur: Region {
                    item: tile
                    radius: 16
                }
                property real restY: 0
                property real arrived: 0
                property real gone: leaving ? 1 : 0
                property bool refill: false

                // the tile is dealt with as a whole, so its older messages stop popping up too
                function activate(action) {
                    const older = entry.items.slice(1);
                    Notifs.activate(newest, action);
                    for (const n of older) Notifs.popupExpired(n);
                }

                // the sender wrote again while the tile was leaving
                function finishExit() {
                    if (!frozen || modelData.items.some(n => frozen.items.includes(n))) return;
                    frozen = null;
                    life.leaving = false;
                    arrive.restart();
                }

                x: 40 * gone
                y: restY - 40 * (1 - arrived)
                width: stack.width
                height: quiet ? 44 : note.height + (critical ? 28 : 32)
                visible: index < root.shownTiles
                enabled: !leaving
                opacity: arrived * (1 - gone)

                onModelDataChanged: Qt.callLater(finishExit)
                onNewestChanged: {
                    // a new message in the same tile gets the full time again
                    refill = true;
                    refill = false;
                }
                onHeightChanged: Qt.callLater(root.place)
                onSolidChanged: Qt.callLater(root.place)
                onLeavingChanged: {
                    if (leaving) frozen = modelData;
                    Qt.callLater(root.place);
                }

                NumberAnimation on arrived {
                    id: arrive

                    from: 0
                    to: 1
                    duration: 240
                    easing.type: Easing.OutQuint
                }

                Behavior on restY {
                    // the first place is taken, not moved to
                    enabled: tile.arrived > 0
                    NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
                }

                Behavior on gone {
                    NumberAnimation { duration: life.leaveMs; easing.type: Easing.InQuad }
                }

                ToastLife {
                    id: life

                    notification: tile.newest
                    items: tile.entry.items
                    hovered: hover.hovered || tile.refill
                    leaveMs: 180
                }

                RectangularShadow {
                    anchors.fill: parent
                    radius: 16
                    offset.y: 8
                    blur: 24
                    color: Kit.shadow
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: tile.critical ? Qt.alpha(Kit.mix(Theme.stCritical, 0.22, Base16.base00), 0.9) : Kit.tray
                    border.width: 1
                    border.color: tile.critical ? Theme.stCritical : Kit.rim
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: tile.activate(null)
                }

                Note {
                    id: note

                    x: 16
                    y: 14
                    width: parent.width - 30
                    height: implicitHeight
                    visible: !tile.quiet
                    toast: true
                    entry: tile.entry
                    onClosed: life.leave(true)
                    onRan: action => tile.activate(action)
                }

                Quiet {
                    y: 8
                    width: parent.width
                    visible: tile.quiet
                    toast: true
                    entry: tile.entry
                    onOpened: tile.activate(null)
                    onClosed: life.leave(true)
                    onRan: action => tile.activate(action)
                }

                // the time left; critical has none
                Rectangle {
                    x: 16
                    y: parent.height - 9
                    visible: life.timeoutMs > 0
                    width: parent.width - 32
                    height: 3
                    radius: 1.5
                    color: Qt.alpha(Kit.text3, 0.28)

                    Rectangle {
                        width: parent.width * life.remaining
                        height: 3
                        radius: 1.5
                        color: tile.quiet ? Kit.text3 : Kit.accent
                    }
                }
            }
        }

        Key {
            id: more

            anchors {
                right: parent.right
                bottom: parent.bottom
            }
            visible: root.hiddenCount > 0
            radius: 10
            label: `${root.hiddenCount} more`
            onClicked: Notifs.panelOpen = true
        }
    }
}
