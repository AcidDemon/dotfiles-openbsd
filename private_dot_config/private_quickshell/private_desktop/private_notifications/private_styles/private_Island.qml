import QtQuick
import QtQuick.Effects
import qs.bar as Bar
import qs.theme
import "island"
import "island/Liquid.js" as Liquid

// The bar's centre pill pours down into a hub: controls, notifications and tools side by side in one
// outline whose lower edge steps with its content. `morph` is the whole animation, both ways.
Item {
    id: root

    required property var host
    readonly property int closeDuration: 300
    readonly property bool shown: ready && !host.closing
    // the first frame has to be out, or the start of the morph is never seen
    property bool ready: false
    property real morph: shown ? 1 : 0
    readonly property real time: morph * 440

    readonly property var pill: Bar.Notifs.islands.find(island => island.screenName === host.screen?.name) ?? null
    readonly property bool fromPill: pill?.shown ?? false
    readonly property real pillTop: Theme.railMarginTop + (Theme.railHeight - Theme.pillHeight) / 2
    readonly property real pillBottom: pillTop + Theme.pillHeight
    readonly property real shoulder: Theme.railMarginTop + Theme.railHeight + 8

    readonly property real screenWidth: host.screen?.width ?? width
    readonly property real screenHeight: host.screen?.height ?? height
    readonly property bool roomy: screenWidth >= 3000
    readonly property var columns: roomy ? [448, 660, 424] : [420, 590, 376]
    readonly property real gutter: roomy ? 46 : 32
    readonly property real pad: roomy ? 34 : 26
    readonly property real center: screenWidth / 2
    readonly property real fullWidth: columns[0] + columns[1] + columns[2] + 2 * (gutter + pad)
    // left end of each column's content
    readonly property var starts: {
        const first = center - fullWidth / 2 + pad;
        return [first, first + columns[0] + gutter, first + columns[0] + columns[1] + 2 * gutter];
    }

    // where the three lobes end once open
    readonly property var lows: {
        const [left, middle, right] = [controls.implicitHeight, notes.implicitHeight, tools.implicitHeight].map(height => shoulder + height + 2 * pad);
        return Liquid.skyline([left, Math.max(middle, Math.min(left, right)), right], 40);
    }
    property real leftLow: lows[0]
    property real middleLow: lows[1]
    property real rightLow: lows[2]

    readonly property real openPill: title.implicitWidth + 28
    readonly property real restPill: fromPill ? pill.width : 60
    // keeps its width until the track has faded out
    readonly property real pillWidth: restPill + (openPill - restPill) * Liquid.ease(time, 90, 360)
    // the middle pours out of the pill, the sides flow out of the middle
    readonly property var edges: {
        const spread = Liquid.ease(time, 0, 360);
        const from = (x, pillSide) => pillSide + (x - pillSide) * spread;
        const left = center - pillWidth / 2, right = center + pillWidth / 2;
        return [from(starts[0] - pad, left), from(starts[1] - gutter / 2, left), from(starts[2] - gutter / 2, right), from(center + fullWidth / 2, right)];
    }
    readonly property var bottoms: {
        const sheet = 70 * Liquid.ease(time, 0, 260);
        const fall = (low, from) => pillBottom + Math.max(sheet, (low - pillBottom) * Liquid.ease(time, from, 440));
        return [fall(leftLow, 80), fall(middleLow, 20), fall(rightLow, 80)];
    }

    // what Tab moves between
    property int area: 0

    function fade(from, to) {
        return Math.max(0, Math.min(1, (time - from) / (to - from)));
    }

    function keyPressed(event) {
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            area = (area + (event.key === Qt.Key_Tab ? 1 : 2)) % 3;
            // digits and Del must not reach a notification from the other areas
            if (area !== 0) host.select(null);
            return true;
        }
        if (area === 0 || event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false;
        return (area === 1 ? controls : tools).handleKey(event);
    }

    Component.onDestruction: if (pill) pill.covered = false

    Behavior on morph {
        id: morphing

        // not by `shown`: its bindings here would only update after the animation has started
        NumberAnimation {
            duration: morphing.targetValue > 0 ? 440 : root.closeDuration
            easing.type: morphing.targetValue > 0 ? Easing.Linear : Easing.OutQuad
        }
    }

    Behavior on leftLow {
        enabled: root.morph === 1
        NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
    }

    Behavior on middleLow {
        enabled: root.morph === 1
        NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
    }

    Behavior on rightLow {
        enabled: root.morph === 1
        NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
    }

    Connections {
        target: root.Window.window
        enabled: !root.ready

        function onFrameSwapped() {
            root.ready = true;
        }
    }

    Connections {
        target: root.host

        // typing is for the notifications, wherever Tab was
        function onQueryChanged() {
            if (root.host.query !== "") root.area = 0;
        }
    }

    // the overlay shows the pill from here on; both draw the same one at either end
    Binding {
        target: root.pill
        property: "covered"
        value: true
        when: root.morph > 0
    }

    // one per lobe: side by side they blur into the shadow of the whole shape
    Repeater {
        model: 3

        delegate: RectangularShadow {
            required property int index

            x: root.edges[index]
            y: root.shoulder
            width: root.edges[index + 1] - x
            height: Math.max(0, root.bottoms[index] - y)
            opacity: root.fade(0, 120)
            radius: 26
            blur: 60
            offset.y: 20
            color: Ink.shadow
        }
    }

    Blob {
        id: blob

        anchors.fill: parent
        opacity: root.fromPill ? 1 : root.fade(0, 16)
        // half a pixel in: the hairline then lies on the pill's own border
        outline: Liquid.hub(root.center, root.pillWidth - 1, root.pillTop + 0.5, root.shoulder + 0.5, root.edges, root.bottoms.map(y => y - 0.5))
    }

    MouseArea {
        anchors.fill: parent
        containmentMask: blob
        onClicked: root.host.focusKeys()
    }

    Loader {
        x: root.center - width / 2
        y: root.pillTop
        opacity: 1 - root.fade(0, 90)
        // gone once faded, its level meter would keep the hub redrawing
        active: root.fromPill && opacity > 0
        sourceComponent: Bar.Island {
            bare: true
            enabled: false
            width: root.pill?.width ?? 0
            maxWidth: root.pill?.maxWidth ?? 600
        }
    }

    PillTitle {
        id: title

        x: root.center - width / 2
        y: root.pillTop
        height: Theme.pillHeight
        opacity: root.fade(230, 340)
    }

    MouseArea {
        x: root.center - width / 2
        y: root.pillTop
        width: root.pillWidth
        height: Theme.pillHeight
        onClicked: root.host.close()
    }

    component Zone: Item {
        id: zone

        required property int column
        property real from: 130
        default property alias content: inner.data

        x: root.starts[column] - root.gutter / 2
        y: root.shoulder
        width: root.columns[column] + root.gutter
        height: Math.max(1, root.bottoms[column] - root.shoulder)
        // what hangs below the edge while it moves
        clip: true
        // never quite nothing: the glyphs and icons are uploaded before the morph starts, not halfway through
        opacity: Math.max(0.002, root.fade(from, from + 130))

        Item {
            id: inner

            x: root.gutter / 2
            y: root.pad + 10 * (1 - zone.opacity)
            width: root.columns[zone.column]
        }
    }

    Zone {
        column: 0
        from: 170

        ControlsZone {
            id: controls

            width: parent.width
            controls: root.host.controls
            active: root.area === 1
        }
    }

    Zone {
        column: 1

        NotesZone {
            id: notes

            width: parent.width
            height: implicitHeight
            host: root.host
            maxHeight: root.screenHeight - root.shoulder - 2 * root.pad - 40
            available: root.lows[1] - root.shoulder - 2 * root.pad
            hints: {
                const move = [["←", "↑", "↓", "→"], "move"];
                const rest = [[["Tab"], "next area"], [["Esc"], root.host.query === "" ? "close" : "clear"]];
                if (root.area === 1) return [move, [["Space"], "switch"]].concat(rest);
                if (root.area === 2) return [[move[0], "day"], [["↵"], "new to-do"], [["Space"], "timer"]].concat(rest);
                if (root.host.entries.length === 0) return [];
                const entry = root.host.currentEntry;
                const enter = root.host.enterAction(entry);
                const run = !entry ? []
                    : !enter ? [[["↵", "Del"], "dismiss"]]
                    : [[["↵"], enter.identifier === "default" ? "open" : enter.text], [["Del"], "dismiss"]];
                return [[["↑", "↓"], "select"]].concat(run, rest);
            }
        }
    }

    Zone {
        column: 2
        from: 190

        ToolsZone {
            id: tools

            width: parent.width
            active: root.area === 2
            onReleaseFocus: root.host.focusKeys()
        }
    }
}
