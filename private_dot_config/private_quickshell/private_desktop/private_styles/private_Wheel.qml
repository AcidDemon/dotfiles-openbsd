import QtQuick
import "../switcher/Ring.js" as Ring
import "Reels.js" as Reels

// The styles of one part on an invisible ring around its own spot, bent like the switcher's wallpapers.
Item {
    id: root

    required property int part
    required property var host
    // turns round a level axis, so the pictures stand one below the other
    property bool upright: false
    // middle of the front picture and its size on the screen
    property point spot
    property size front
    property real reflect: 0
    property real shown: 1
    property real floorY: 0

    readonly property var list: Reels.ring(part)
    readonly property int count: list.length
    property int slot: 0
    property real pos: 0
    readonly property string style: list[Reels.mod(slot, count)]
    property bool turning: false
    property bool held: false
    property var run: ({ from: 0, start: 0, duration: 1, rise: 0.1 })
    readonly property bool selected: host.selected === part
    // 1 chosen, 0.75 all turn together, 0 another one is chosen
    property real lift: 0.75
    readonly property real calm: Math.min(1, lift / 0.75)
    property real grow: 0.93 + 0.07 * calm + 0.035 * Math.max(0, (lift - 0.75) / 0.25)
    // what is left of a touchpad's scrolling below a full step
    property real rest: 0

    // the same proportions as the switcher: the front picture covers 45 % of a 57° view
    readonly property real along: upright ? front.height : front.width
    readonly property real hfov: 57
    readonly property real back: 0.2
    property real focal: Ring.focal(along / 0.45, hfov)
    property real arc: Ring.frontArc(0.45, hfov, back)
    readonly property real across: arc * (upright ? front.width / front.height : front.height / front.width)
    property real rise: 0
    property var scales: upright ? [1, 0.34, 0.26, 0.22] : [1, 0.56, 0.38, 0.3]
    // how far round the ring a picture is still seen
    property real reach: 1.75
    property real gap: 0.06
    readonly property var thetas: Ring.angles(arc, scales, gap)
    // where on its picture a name stands, and which corner of the name sits there
    property point labelAt: Qt.point(0.5, 0.96)
    property point labelCorner: Qt.point(0.5, 1)
    // where the wallpaper lies behind the picture of a style
    property rect wallpaperArea: Qt.rect(0, 0, front.width, front.height)
    property Item under: host.behind
    // how far the front picture melts into the desktop behind it, which shows the same there
    property real melt: 0

    function at(table, x) {
        x = Math.min(Math.abs(x), table.length - 1);
        const i = Math.floor(x);
        return i + 1 < table.length ? table[i] + (table[i + 1] - table[i]) * (x - i) : table[i];
    }

    function wrap(d) {
        return d - count * Math.round(d / count);
    }

    // how much of a style the desktop in the middle shows; it follows the ring as it turns
    function weight(index) {
        const p = Math.abs(wrap(index - pos));
        return 1 - Math.min(1, Math.max(0, (p - 0.2) / 0.6));
    }

    function reset(name) {
        turning = false;
        slot = Math.max(0, list.indexOf(name));
        pos = slot;
    }

    // dir 0 takes the shorter way
    function turn(to, dir, laps, delay, duration) {
        const j = list.indexOf(to);
        if (j < 0) return;
        if (dir === 0) dir = Reels.direction(list, style, to);
        const steps = Reels.mod((j - Reels.mod(slot, count)) * dir, count) + laps * count;
        if (steps === 0) return;
        run = { from: pos, start: host.now + (turning ? 0 : delay), duration: duration, rise: turning ? 0.02 : laps > 0 ? 0.14 : 0.22 };
        slot += dir * steps;
        turning = true;
    }

    function step(now, ms) {
        const target = selected ? 1 : host.selected < 0 ? 0.75 : 0;
        // lands exactly, so nothing that follows it is worked out again on every frame
        lift = Math.abs(target - lift) < 0.002 ? target : lift + (target - lift) * (1 - Math.exp(-ms / 90));
        if (!turning) return;
        const t = (now - run.start) / run.duration;
        pos = run.from + (slot - run.from) * Reels.travel(t, run.rise);
        if (t < 1) return;
        pos = slot;
        turning = false;
    }

    anchors.fill: parent

    Repeater {
        model: root.list

        delegate: RingCard {
            id: card

            required property string modelData
            required property int index
            readonly property real p: root.wrap(index - root.pos)
            // a card out of sight stands still, so nothing of it is worked out again while the ring turns
            readonly property real q: Math.abs(p) < root.reach ? p : root.reach
            readonly property real size: root.at(root.scales, q) * root.grow
            // gone before it comes round the back
            readonly property real leaving: Math.max(0, Math.min(1, (root.reach - Math.abs(q)) / 0.6)) * root.host.entered * root.shown

            visible: Math.abs(p) < root.reach
            z: 20 - Math.abs(q)
            flatWidth: root.front.width
            flatHeight: root.front.height
            upright: root.upright
            wallpaperArea: root.wallpaperArea
            source: root.host.loaded ? root.host.wallpaper : ""
            theta: -Math.sign(q) * root.at(root.thetas, q) * root.grow
            arc: root.arc * size
            across: root.across * size
            rise: root.rise
            focal: root.focal
            back: root.back
            centreX: root.spot.x
            centreY: root.spot.y
            floorY: root.floorY
            selected: root.selected && Math.abs(q) < 0.5
            colors: root.host.frame
            // further round the ring a picture gets dimmer
            fade: (0.45 + 0.55 * root.calm) * (1 - 0.4 * Math.min(1, Math.abs(q))) * leaving * (1 - root.melt * Math.max(0, 1 - Math.abs(q) / 0.5))
            reachable: fade > 0.3 || root.melt > 0 && Math.abs(q) < 0.5
            labelShown: leaving
            gloss: root.host.gloss
            edge: root.host.edge
            shadow: root.host.shadow
            reflect: root.reflect
            floorOpacity: root.host.floorOpacity
            under: root.under
            textSize: root.host.textSize
            label: (root.held && root.style === modelData ? "\u{F033E}  " : "") + Reels.label(root.part, modelData)
            note: Reels.picture(root.part, modelData) in root.host.pictures ? "" : "being drawn"
            labelAt: root.labelAt
            labelCorner: root.labelCorner
            onClicked: Math.abs(p) < 0.5 ? root.host.pickPart(root.part) : root.host.turnOne(root, Math.round(p))
            onWheel: event => root.rest = root.host.scroll(root.rest, event, dir => root.host.turnOne(root, dir))

            Sketch {
                width: parent.width
                height: parent.height
                host: root.host
                part: root.part
                style: card.modelData
                needed: root.host.reading > 1 || card.visible && (root.host.reading > 0 || Math.abs(card.q) < 0.5)
            }
        }
    }
}
