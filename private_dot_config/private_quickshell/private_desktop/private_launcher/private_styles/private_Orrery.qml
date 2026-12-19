import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.theme
import "../Match.js" as Match

// A dial centred on the screen: the query sits in the hub, the modes form a C of segments around it,
// results ride the right half of an orbit and turn under a fixed reticle, the shelf rides the left half.
Item {
    id: root

    required property var host
    readonly property int closeDuration: 170

    readonly property real sw: host.screen?.width ?? width
    readonly property real sh: host.screen?.height ?? height
    readonly property bool compact: sw < 3000
    readonly property real k: compact ? 0.88 : 1
    readonly property real orbitR: compact ? 440 : 500
    readonly property real hubR: compact ? 118 : 132
    readonly property real ring1: compact ? 136 : 152
    readonly property real ring2: compact ? 176 : 196
    readonly property real cardW: compact ? 600 : 640
    readonly property real cy: 52 + (sh - 52) / 2
    // off centre when the readout right of the reticle would not fit
    readonly property real cx: Math.min(sw / 2, sw - orbitR - 74 - cardW - 24)
    readonly property var modeAngles: [228, 204, 180, 156, 132]
    readonly property var bezel: Array.from({ length: 47 }, (_, i) => -92 + 4 * i).filter(a => a !== 0)

    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color dim: Theme.fgDim
    readonly property color faint: Base16.overlay0
    readonly property color line: Theme.light ? Base16.overlay0 : Base16.base04
    readonly property color accent: Theme.accClock
    readonly property var fades: Theme.light ? [1, 0.97, 0.92, 0.84, 0.74] : [1, 0.97, 0.9, 0.8, 0.68]

    readonly property string mode: host.tabMode
    readonly property int modeIndex: host.modes.findIndex(m => m.id === mode)
    readonly property bool listMode: mode === "apps" || mode === "windows" || mode === "clipboard"
    readonly property var items: host.sources.items
    readonly property int count: items.length
    readonly property var cur: host.currentItem
    readonly property int lo: Math.max(0, host.current - 10)
    readonly property int emojiLo: Math.max(0, (Math.floor(host.current / 3) - 8) * 3)
    // an inner-ring emoji is selected: the reticle steps back so its accent ring is the only marker
    readonly property bool innerSel: mode === "emoji" && host.current % 3 > 0

    // calc: the result in other bases, Up/Down picks which one Enter copies
    readonly property string calcValue: mode === "calc" ? (items[0]?.title ?? "") : ""
    readonly property var calcRows: {
        const value = calcValue.trim();
        if (!value) return [];
        const n = Number(value);
        const sci = () => ({ kind: "base", key: "sci", tag: "sci", name: "scientific", title: n.toExponential().replace("e+", "e") });
        const dec = { kind: "base", key: "dec", tag: "=", name: Number.isInteger(n) ? "integer" : "result", title: value };
        if (/^-?\d+$/.test(value) && Math.abs(n) <= Number.MAX_SAFE_INTEGER) {
            const sign = n < 0 ? "-" : "";
            const a = Math.abs(n);
            return [
                { kind: "base", key: "oct", tag: "oct", name: "octal", title: `${sign}0o${a.toString(8)}` },
                { kind: "base", key: "hex", tag: "hex", name: "hexadecimal", title: `${sign}0x${a.toString(16)}` },
                dec,
                { kind: "base", key: "bin", tag: "bin", name: "binary", title: `${sign}0b${a.toString(2).replace(/\B(?=(\d{4})+$)/g, "_")}` },
                sci()
            ];
        }
        return /^-?\d*\.?\d+(e[-+]?\d+)?$/i.test(value) ? [dec, sci()] : [dec];
    }
    property int calcSel: 0

    // motion: t opens, closeT folds, rise brings a new mode's results up from below, ghostT turns the old ones out
    property real t: 0
    property real closeT: 0
    property real rise: 0
    readonly property real riseFade: 1 - rise / 2.2
    readonly property real sweep: ease(clamp01(t / 0.6))
    readonly property real fanT: clamp01((t - 0.2) / 0.8)
    readonly property real shelfT: clamp01((t - 0.25) / 0.75)
    property real pos: host.current
    property real spokePos: Math.floor(host.current / 3)
    property real calcPos: calcSel
    property real headA: modeAngles[Math.max(0, modeIndex)]
    property real tailA: modeAngles[Math.max(0, modeIndex)]
    property real foc: mode === "calc" ? 84 : typeOf(cur) === "image" ? 104 : cur?.kind === "clip" ? 60 : 52
    readonly property real bandH: 2 * foc + 12
    readonly property real bandX: cx + orbitR - bandH / 2
    readonly property real bandW: Math.min(sw - bandX, mode === "clipboard" ? 980 : mode === "emoji" ? 720 : 820)
    property var ghostItems: []
    property int ghostLo: 0
    property real ghostPos: 0
    property real ghostT: 0

    function setQuery(text) {
        search.text = text;
        search.forceActiveFocus();
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    function ease(v) {
        return 1 - Math.pow(1 - v, 3);
    }

    // a value from a per-slot table, interpolated between slots
    function tab(table, at) {
        const a = Math.min(at, table.length - 1);
        const i = Math.floor(a);
        return table[i] + (table[Math.min(i + 1, table.length - 1)] - table[i]) * (a - i);
    }

    // rows are dealt out from the reticle while the launcher opens
    function dealT(at) {
        return fanT >= 1 ? 1 : ease(clamp01(fanT * 1.6 - at * 0.18));
    }

    // vertical offset of slot d from the focus line: the focus row is taller, outer pitches shrink
    function yOf(d) {
        const a = Math.abs(d);
        const head = foc + 30;
        if (a <= 1) return d * head;
        let y = head;
        let n = 1;
        while (n + 1 <= a) {
            y += Math.max(50, 66 - 4 * n);
            n++;
        }
        return Math.sign(d) * (y + (a - n) * Math.max(50, 66 - 4 * n));
    }

    function typeOf(item) {
        if (!item) return "";
        if (item.kind !== "clip") return item.kind;
        const kind = Match.clipKind(item);
        if (kind === "images") return "image";
        if (kind === "links") return "link";
        const text = item.title.trim();
        // a guess that only picks the glyph and the font; Sources filters by text, images and links
        if (/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(text)) return "color";
        if (/[{}();=|$<>\\#]|\s--?\w/.test(text)) return "code";
        return "text";
    }

    function imageInfo(item) {
        const m = item.title.match(/binary data (\S+ \S+) (\w+) (\d+)x(\d+)/);
        return m ? { size: m[1], format: m[2].toUpperCase(), dims: `${m[3]} × ${m[4]}` } : { size: "", format: "", dims: "" };
    }

    // typed letters in the match colour and underlined, so they still read in the muted themes
    function hl(text, item) {
        const typed = item?.fields ? host.sources.query : "";
        return Match.highlight(text ?? "", typed, Theme.matchOnDark).replace(/<font /g, "<u><font ").replace(/<\/font>/g, "</font></u>");
    }

    function esc(text) {
        return Match.highlight(text ?? "", "", "");
    }

    function linkText(item) {
        const m = item.title.trim().match(/^(https?:\/\/)?([^\/\s]+)(.*)$/);
        if (!m || host.sources.query) return hl(item.title, item);
        return `<font color="${faint}">${esc(m[1])}</font><font color="${Base16.base05}">${esc(m[2])}</font>${esc(m[3])}`;
    }

    function windowsOf(entry) {
        return ToplevelManager.toplevels.values.filter(t => t.appId === entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === entry.id);
    }

    function glyphOf(type) {
        return { image: "\u{F02E9}", link: "\u{F0339}", code: "\u{F0169}", text: "\u{F09A8}" }[type] ?? "\u{F0147}";
    }

    function codepoints(text) {
        const points = [];
        for (let i = 0; i < text.length; i++) {
            const code = text.codePointAt(i);
            if (code > 0xffff) i++;
            if (code !== 0xfe0f) points.push(`U+${code.toString(16).toUpperCase()}`);
        }
        return points.join(" ");
    }

    function step(delta) {
        if (mode === "calc") {
            calcSel = Math.max(0, Math.min(calcRows.length - 1, calcSel + delta));
        } else if (mode === "emoji") {
            const at = host.current;
            if (delta < 0 && at >= 3) host.select(at - 3);
            else if (delta > 0 && Math.floor(at / 3) < Math.floor((count - 1) / 3)) host.select(Math.min(count - 1, at + 3));
        } else {
            host.move(delta);
        }
    }

    function activate(item) {
        if (item.kind === "base") host.run({ kind: "calc", key: "result", title: item.title });
        else host.run(item);
    }

    // the outgoing results keep turning up and out while the new mode's rise in
    function snapshot() {
        if (!listMode || count === 0) return;
        ghostItems = items.slice(lo, host.current + 11);
        ghostLo = lo;
        ghostPos = pos;
        ghostAnim.restart();
    }

    function keyPressed(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const up = event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K);
        const down = event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J);
        if (up || down) {
            step(down ? 1 : -1);
            event.accepted = true;
            return;
        }
        if (mode === "calc" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            if (calcRows.length > 0) activate(calcRows[calcSel]);
            event.accepted = true;
            return;
        }
        if (mode === "emoji" && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
            const at = host.current;
            if (event.key === Qt.Key_Left && at % 3 < 2 && at + 1 < count) host.select(at + 1);
            if (event.key === Qt.Key_Right && at % 3 > 0) host.select(at - 1);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) snapshot();
        host.handleKey(event, mode === "emoji" ? 12 : 8);
    }

    Component.onCompleted: {
        search.forceActiveFocus();
        if (cur?.kind === "clip") host.sources.decode(cur);
    }
    onCurChanged: if (cur?.kind === "clip") host.sources.decode(cur)
    onCalcRowsChanged: calcSel = Math.max(0, calcRows.findIndex(row => row.key === "dec"))
    onModeChanged: riseAnim.restart()

    NumberAnimation on t {
        from: 0
        to: 1
        duration: 260
    }

    NumberAnimation on closeT {
        running: root.host.closing
        to: 1
        duration: root.closeDuration - 10
        easing.type: Easing.InCubic
    }

    NumberAnimation {
        id: riseAnim

        target: root
        property: "rise"
        from: 2.2
        to: 0
        duration: 260
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: ghostAnim

        target: root
        property: "ghostT"
        from: 0
        to: 1
        duration: 240
        easing.type: Easing.InCubic
        onFinished: root.ghostItems = []
    }

    // a mode switch snaps the ring to the new first row, or the rising rows would sweep down through the old ones
    Behavior on pos {
        enabled: !riseAnim.running
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Behavior on spokePos {
        enabled: !riseAnim.running
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Behavior on calcPos {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Behavior on foc {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    // the head of the accent fill leads, the tail catches up
    Behavior on headA {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Behavior on tailA {
        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
    }

    component Mono: Text {
        color: root.dim
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
    }

    component Name: Text {
        color: Base16.base05
        font.family: "Archivo"
        font.pixelSize: 21
        font.weight: 580
        textFormat: Text.PlainText
    }

    component Hint: Row {
        id: hint

        property string key
        property string label

        spacing: 7

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: keyText.implicitWidth + 14
            implicitHeight: 22
            radius: 6
            color: Base16.base02
            border.color: root.line

            Mono {
                id: keyText

                anchors.centerIn: parent
                text: hint.key
                color: Base16.base05
                font.pixelSize: 13
            }
        }

        Mono {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
        }
    }

    // one result on the orbit: a socket disc with the row to its right; near the reticle it becomes the focus card
    component Orbiter: Item {
        id: orb

        required property var modelData
        property real d: 0
        property bool ghost: false
        readonly property var entry: modelData
        readonly property string type: root.typeOf(entry)
        readonly property real ad: Math.abs(d)
        readonly property real deal: ghost ? 1 : root.dealT(ad)
        readonly property real oy: root.yOf(d) * deal
        // the row hands over to the focus card near the reticle, one after the other so the two never overlap
        readonly property real near: ghost ? 0 : root.clamp01((0.35 - ad) / 0.15)
        readonly property real fade: root.tab(root.fades, ad) * root.clamp01(4.6 - ad) * deal * deal
            * (ghost ? 0.55 * (1 - root.ghostT) * root.clamp01(-d - 0.4) : root.riseFade)
        readonly property real disc: root.tab([92, 54, 46, 42, 40], ad)
        readonly property bool mono: type === "link" || type === "code" || type === "color" || type === "base"
        readonly property bool wantsImage: type === "image" && visible

        x: root.cx + Math.sqrt(Math.max(0, root.orbitR * root.orbitR - oy * oy))
        y: root.cy + oy
        visible: fade > 0.01
        opacity: area.containsMouse ? 1 : fade

        onWantsImageChanged: if (wantsImage) root.host.sources.decode(entry)
        Component.onCompleted: if (wantsImage) root.host.sources.decode(entry)

        Rectangle {
            x: -width / 2
            y: -height / 2
            width: orb.disc
            height: width
            radius: width / 2
            color: orb.near > 0.5 ? Base16.base00 : area.containsMouse ? Qt.tint(Base16.base02, Qt.alpha(root.accent, 0.25)) : Base16.base02
            border.width: orb.near > 0.5 ? 0 : area.containsMouse ? 2 : 1
            border.color: area.containsMouse ? root.accent : root.line

            Image {
                anchors.centerIn: parent
                visible: orb.type === "app" || orb.type === "window"
                width: orb.disc * 0.64
                height: width
                source: visible && orb.entry.icon ? Quickshell.iconPath(orb.entry.icon, true) : ""
                sourceSize: Qt.size(128, 128)
                mipmap: true
            }

            Text {
                anchors.centerIn: parent
                visible: orb.type === "image" || orb.type === "link" || orb.type === "code" || orb.type === "text"
                text: root.glyphOf(orb.type)
                color: Base16.base05
                font.family: Theme.iconFamily
                font.pixelSize: Math.round(orb.disc * 0.37)
            }

            Rectangle {
                anchors.centerIn: parent
                visible: orb.type === "color"
                width: Math.round(orb.disc * 0.47)
                height: width
                radius: width / 2
                color: visible ? orb.entry.title.trim() : "transparent"
                border.color: root.line
            }

            Text {
                anchors.centerIn: parent
                visible: orb.type === "base"
                text: orb.entry.tag ?? ""
                color: orb.near > 0.5 ? root.accent : root.dim
                font.family: orb.near > 0.5 ? "Archivo" : Theme.fontFamily
                font.pixelSize: orb.near > 0.5 ? (text === "=" ? 40 : 26) : 12
                font.weight: orb.near > 0.5 ? 300 : 400
            }
        }

        Item {
            id: rowBox

            x: orb.disc / 2 + 16
            width: primary.x + primary.width + (secondary.text ? 14 + secondary.width : 0)
            opacity: orb.ghost ? 1 : root.clamp01((orb.ad - 0.35) / 0.15)
            visible: opacity > 0

            ClippingRectangle {
                id: thumb

                visible: orb.type === "image"
                y: -18
                width: visible ? 64 : 0
                height: 36
                radius: 6
                color: Base16.base02
                border.color: root.line
                border.width: 1

                Image {
                    anchors.fill: parent
                    source: thumb.visible ? (root.host.sources.clipImages[orb.entry.key] ?? "") : ""
                    sourceSize.width: 128
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            Name {
                id: primary

                x: thumb.visible ? 78 : 0
                y: -height / 2
                width: Math.min(implicitWidth, 600 - x)
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: orb.type === "image" ? "Image" : orb.type === "link" ? root.linkText(orb.entry) : root.hl(orb.entry.title, orb.entry)
                color: orb.type === "link" ? root.dim : Base16.base05
                font.family: orb.mono ? Theme.fontFamily : "Archivo"
                font.weight: orb.mono ? 400 : orb.type === "text" ? 450 : 580
                font.pixelSize: Math.round(orb.type === "base" ? 22 : orb.mono ? root.tab([20, 18, 17, 16, 15], orb.ad)
                    : root.tab([38, 23, 20, 18, 17], orb.ad) - (orb.type === "text" ? 1 : 0))
            }

            Mono {
                id: secondary

                anchors {
                    left: primary.right
                    leftMargin: 14
                    baseline: primary.baseline
                }
                width: Math.max(0, Math.min(implicitWidth, 600 - primary.x - primary.width - 14))
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: orb.type === "app" || orb.type === "window" ? root.hl(orb.entry.detail, orb.entry)
                    : orb.type === "image" ? root.esc(`${root.imageInfo(orb.entry).dims}  ${root.imageInfo(orb.entry).format}`) : ""
                font.pixelSize: Math.round(root.tab([17, 15, 15, 14, 14], orb.ad))
            }
        }

        Loader {
            id: card

            x: 74
            y: -height / 2
            active: orb.near > 0
            opacity: orb.near
            sourceComponent: orb.type === "image" ? imageCard : orb.type === "base" ? calcCard : orb.entry.kind === "clip" ? textCard : nameCard
        }

        MouseArea {
            id: area

            x: -orb.disc / 2
            y: -height / 2
            width: orb.disc / 2 + (orb.near > 0.5 ? 74 + card.width : rowBox.x + rowBox.width)
            height: orb.near > 0.5 ? Math.max(92, card.height) : Math.max(orb.disc, 34)
            enabled: !orb.ghost
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activate(orb.entry)
        }

        Component {
            id: nameCard

            Column {
                Name {
                    width: Math.min(implicitWidth, root.cardW)
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    text: root.hl(orb.entry.title, orb.entry)
                    color: root.strong
                    font.pixelSize: 38
                    font.weight: 620
                }

                Mono {
                    topPadding: 6
                    width: Math.min(implicitWidth, root.cardW)
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    text: root.hl(orb.entry.detail, orb.entry)
                    font.pixelSize: 17
                }

                Row {
                    id: keys

                    readonly property int running: orb.type === "app" ? root.windowsOf(orb.entry.entry).length : 0

                    topPadding: 14
                    spacing: 18

                    Hint {
                        key: "↵"
                        label: orb.type === "window" ? "focus" : "launch"
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: keys.running > 0
                        spacing: 7

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            radius: 4
                            color: root.accent
                        }

                        Mono {
                            text: `${keys.running} ${keys.running === 1 ? "window" : "windows"} open`
                        }
                    }
                }
            }
        }

        Component {
            id: textCard

            Column {
                readonly property string full: root.host.sources.clipTexts[orb.entry.key] ?? orb.entry.title
                readonly property int lines: full.split("\n").length

                Mono {
                    width: Math.min(implicitWidth, root.cardW)
                    text: parent.full
                    color: root.strong
                    font.pixelSize: 19
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                Mono {
                    topPadding: 6
                    text: `${{ link: "Link", color: "Colour", code: "Code", text: "Text" }[orb.type]} · ${parent.lines > 1 ? `${parent.lines} lines` : `${parent.full.length} chars`}`
                    font.pixelSize: 15
                }

                Hint {
                    topPadding: 12
                    key: "↵"
                    label: "copy"
                }
            }
        }

        Component {
            id: imageCard

            Row {
                spacing: 26

                ClippingRectangle {
                    width: 320
                    height: 180
                    radius: 12
                    color: Base16.base02
                    border.color: root.line
                    border.width: 1

                    Image {
                        anchors.fill: parent
                        source: root.host.sources.clipImages[orb.entry.key] ?? ""
                        sourceSize.width: 640
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter

                    Name {
                        text: "Image"
                        color: root.strong
                        font.pixelSize: 36
                        font.weight: 620
                    }

                    Mono {
                        topPadding: 6
                        text: root.imageInfo(orb.entry).dims
                        color: Base16.base05
                        font.pixelSize: 17
                    }

                    Mono {
                        topPadding: 4
                        text: `${root.imageInfo(orb.entry).format}, ${root.imageInfo(orb.entry).size}`
                        font.pixelSize: 17
                    }

                    Hint {
                        topPadding: 14
                        key: "↵"
                        label: "copy"
                    }
                }
            }
        }

        Component {
            id: calcCard

            Row {
                spacing: 30

                Name {
                    anchors.verticalCenter: parent.verticalCenter
                    text: orb.entry.title
                    color: root.strong
                    font.pixelSize: Math.round(Math.min(150, (root.cardW - 230) / (orb.entry.title.length * 0.56)))
                    font.weight: 250
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter

                    Mono {
                        width: Math.min(implicitWidth, 260)
                        elide: Text.ElideRight
                        text: root.host.sources.query.trim()
                        color: Base16.base05
                        font.pixelSize: 18
                    }

                    Mono {
                        topPadding: 4
                        text: orb.entry.name
                        font.pixelSize: 16
                    }

                    Row {
                        topPadding: 12
                        spacing: 16

                        Hint {
                            key: "↵"
                            label: "copy"
                        }

                        Hint {
                            visible: root.calcRows.length > 1
                            key: "↑↓"
                            label: "bases"
                        }
                    }
                }
            }
        }
    }

    // an emoji bead on a spoke: Up/Down turn the spokes, Left/Right step between the rings
    component Bead: Item {
        id: bead

        required property var modelData
        required property int index
        readonly property int at: root.emojiLo + index
        readonly property int ring: at % 3
        readonly property real ds: Math.floor(at / 3) - root.spokePos + root.rise
        readonly property real ad: Math.abs(ds)
        readonly property real deal: root.dealT(ad)
        readonly property real angle: ds * 11 * deal
        readonly property real radius: root.orbitR - ring * 88 * root.k
        readonly property bool selected: at === root.host.current
        readonly property bool underReticle: root.innerSel && ring === 0 && Math.floor(at / 3) === Math.floor(root.host.current / 3)
        readonly property real fade: root.tab([1, 0.95, 0.85, 0.72, 0.58, 0.44, 0.32], ad) * root.clamp01(6.6 - ad) * deal * root.riseFade
            * (underReticle ? 0.35 : 1)

        x: root.cx + radius * Math.cos(angle * Math.PI / 180)
        y: root.cy + radius * Math.sin(angle * Math.PI / 180)
        visible: fade > 0.01
        opacity: selected || beadMouse.containsMouse ? Math.max(fade, 0.9) : fade

        Rectangle {
            readonly property real inner: 176 * root.k + 26

            z: -1
            visible: bead.ring === 0 && bead.ad > 0.5
            x: -inner
            y: -0.5
            width: inner + 22
            height: 1
            color: root.line
            opacity: 0.8
            transform: Rotation {
                origin.x: 176 * root.k + 26
                origin.y: 0.5
                angle: bead.angle
            }
        }

        Rectangle {
            visible: bead.selected
            x: -width / 2
            y: -height / 2
            width: bead.ring === 0 ? 92 : 66
            height: width
            radius: width / 2
            color: Base16.base00
            border.width: bead.ring === 0 ? 0 : 2.5
            border.color: root.accent
        }

        Text {
            anchors.centerIn: parent
            text: bead.modelData.glyph
            font.family: "Noto Color Emoji"
            font.pixelSize: bead.selected ? (bead.ring === 0 ? 50 : 40) : 40 - 4 * bead.ring
        }

        MouseArea {
            id: beadMouse

            x: -30
            y: -30
            width: 60
            height: 60
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.host.run(bead.modelData)
        }
    }

    // a shelf entry in a socket on the left half of the orbit
    component Socket: Item {
        id: sock

        required property var modelData
        required property int index
        readonly property var entry: modelData
        readonly property int n: root.host.sources.shelfItems.length
        readonly property real basePitch: ({ app: 12.6, appfilter: 13, emoji: 14 })[entry.kind] ?? 15
        readonly property real pitch: Math.min(basePitch, 150 / Math.max(1, n - 1))
        readonly property real target: 180 + ((n - 1) / 2 - index) * pitch
        readonly property real e: root.shelfT >= 1 ? 1 : root.ease(root.clamp01((root.shelfT - index * 0.05) / 0.6))
        readonly property real rad: (180 + (target - 180) * e) * Math.PI / 180
        readonly property bool active: entry.kind === "filter" ? root.host.sources.clipFilter === entry.key
            : entry.kind === "appfilter" ? root.host.sources.windowFilter === entry.key : false
        readonly property var windows: entry.kind === "app" ? root.windowsOf(entry.entry) : []
        readonly property int badge: entry.kind === "app" ? windows.length : entry.count ?? 0
        readonly property real size: entry.kind === "filter" ? 56 : entry.kind === "emoji" ? 58 : 60
        // the icon texture is decoded at the zoomed size, so growing never upscales pixels
        readonly property real zoomMax: 1.5
        property real zoom: sockMouse.containsMouse && entry.kind !== "filter" && entry.kind !== "calc" ? zoomMax : 1

        Behavior on zoom {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        x: root.cx + root.orbitR * Math.cos(rad)
        y: root.cy + root.orbitR * Math.sin(rad)
        z: zoom > 1 ? 1 : 0
        opacity: e

        Rectangle {
            visible: sock.entry.kind !== "calc"
            x: -width / 2
            y: -height / 2
            width: sock.size * sock.zoom
            height: width
            radius: width / 2
            color: sock.active ? root.accent : sockMouse.containsMouse ? Qt.tint(Base16.base00, Qt.alpha(root.accent, 0.2)) : Base16.base00
            border.color: sock.active || sockMouse.containsMouse ? root.accent : root.line

            Image {
                anchors.centerIn: parent
                visible: sock.entry.kind === "app" || sock.entry.kind === "appfilter"
                width: 38 * sock.zoom
                height: width
                source: visible && sock.entry.icon ? Quickshell.iconPath(sock.entry.icon, true) : ""
                // twice the zoomed size covers the laptop's 1.25 scale with room to spare
                sourceSize: Qt.size(2 * 38 * sock.zoomMax, 2 * 38 * sock.zoomMax)
                mipmap: true
            }

            Text {
                anchors.centerIn: parent
                visible: sock.entry.kind === "emoji"
                text: sock.entry.glyph ?? ""
                font.family: "Noto Color Emoji"
                font.pixelSize: Math.round(30 * sock.zoom)
            }

            Text {
                anchors.centerIn: parent
                visible: sock.entry.kind === "filter"
                text: ({ all: "\u{F0147}", text: "\u{F09A8}", images: "\u{F02E9}", links: "\u{F0339}" })[sock.entry.key] ?? "\u{F0147}"
                color: sock.active ? Theme.onAccent : Base16.base05
                font.family: Theme.iconFamily
                font.pixelSize: 24
            }
        }

        // running dot toward the hub, window count outside
        Rectangle {
            visible: sock.entry.kind === "app" && sock.windows.length > 0
            x: -(42 + 30 * (sock.zoom - 1)) * Math.cos(sock.rad) - 3.5
            y: -(42 + 30 * (sock.zoom - 1)) * Math.sin(sock.rad) - 3.5
            width: 7
            height: 7
            radius: 3.5
            color: root.accent
        }

        Rectangle {
            id: badge

            visible: sock.badge > 1
            x: 38 * sock.zoom * Math.cos(sock.rad) - width / 2
            y: 38 * sock.zoom * Math.sin(sock.rad) - height / 2
            width: Math.max(18, badgeText.implicitWidth + 10)
            height: 18
            radius: 9
            color: Base16.base02
            border.color: root.line

            Mono {
                id: badgeText

                anchors.centerIn: parent
                text: sock.badge
                color: Base16.base05
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        Row {
            id: label

            visible: sock.entry.kind === "filter"
            x: 38 * Math.cos(sock.rad) - width
            y: 38 * Math.sin(sock.rad) - height / 2
            spacing: 10

            Text {
                id: filterName

                text: sock.entry.title.replace(/ \d+$/, "")
                color: sock.active ? root.strong : root.dim
                font.family: "Archivo"
                font.pixelSize: 16
                font.weight: sock.active ? 680 : 480
                font.variableAxes: ({ wdth: 112 })
            }

            Mono {
                anchors.baseline: filterName.baseline
                text: (sock.entry.title.match(/(\d+)$/) ?? ["", ""])[1]
                color: root.faint
                font.pixelSize: 13
            }
        }

        Rectangle {
            visible: sock.entry.kind === "calc"
            x: -6
            y: -6
            width: 12
            height: 12
            radius: 6
            color: Base16.base00
            border.color: Base16.base05
            border.width: 1.5
        }

        Rectangle {
            id: pill

            visible: sock.entry.kind === "calc"
            x: -16 - width
            y: -height / 2
            width: pillText.implicitWidth + 32
            height: 38
            radius: 19
            color: sockMouse.containsMouse ? Qt.tint(Base16.base00, Qt.alpha(root.accent, 0.2)) : Base16.base00
            border.color: sockMouse.containsMouse ? root.accent : root.line

            Mono {
                id: pillText

                readonly property int split: sock.entry.title.lastIndexOf(" = ")

                anchors.centerIn: parent
                textFormat: Text.StyledText
                text: `${root.esc(sock.entry.title.slice(0, split))} = <font color="${Base16.base05}"><b>${root.esc(sock.entry.title.slice(split + 3))}</b></font>`
                font.pixelSize: 15
            }
        }

        MouseArea {
            id: sockMouse

            // the socket, grown to take in its pill, filter label or count badge
            readonly property Item extra: sock.entry.kind === "calc" ? pill : label.visible ? label : badge.visible ? badge : null
            readonly property real half: sock.entry.kind === "calc" ? 0 : sock.size / 2

            x: extra ? Math.min(-half, extra.x) : -half
            y: extra ? Math.min(-half, extra.y) : -half
            width: (extra ? Math.max(half, extra.x + extra.width) : half) - x
            height: (extra ? Math.max(half, extra.y + extra.height) : half) - y
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.host.pick(sock.entry, sock.windows[0] ?? null)
        }
    }

    // a halo behind the instrument only, fading to nothing, so the desktop around it stays as it is
    Shape {
        id: scrim

        readonly property real rx: 1.6 * root.orbitR + 520
        readonly property real s: (1.1 * root.orbitR + 200) / rx

        width: root.sw
        height: root.sh / s
        opacity: root.clamp01(root.t / 0.47) * (1 - root.closeT)
        transform: Scale {
            yScale: scrim.s
        }

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx + 0.42 * root.orbitR
                centerY: root.cy / scrim.s
                centerRadius: scrim.rx
                focalX: centerX
                focalY: centerY

                GradientStop { position: 0; color: Qt.alpha(Base16.base01, 0.92) }
                GradientStop { position: 0.55; color: Qt.alpha(Base16.base01, 0.8) }
                GradientStop { position: 1; color: Qt.alpha(Base16.base01, 0) }
            }

            PathPolyline {
                path: [Qt.point(0, 0), Qt.point(scrim.width, 0), Qt.point(scrim.width, scrim.height), Qt.point(0, scrim.height), Qt.point(0, 0)]
            }
        }
    }

    // the focus line runs on as a ticked horizon to both screen edges
    Item {
        id: horizon

        readonly property real rightFrom: root.bandX + root.bandW + 40
        readonly property real leftTo: root.cx - root.orbitR - 110 - (root.mode === "calc" ? 280 : root.mode === "clipboard" ? 150 : 0)

        anchors.fill: parent
        opacity: root.sweep * (1 - root.closeT)

        Rectangle {
            x: horizon.rightFrom
            y: root.cy
            width: Math.max(0, root.sw - 20 - x)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: root.line }
                GradientStop { position: 1; color: Qt.alpha(root.line, 0) }
            }
        }

        Rectangle {
            x: 20
            y: root.cy
            width: Math.max(0, horizon.leftTo - 20)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(root.line, 0) }
                GradientStop { position: 1; color: root.line }
            }
        }

        Repeater {
            model: Math.max(0, Math.floor((root.sw - 20 - horizon.rightFrom) / 40))

            delegate: Rectangle {
                required property int index

                x: horizon.rightFrom + index * 40
                y: root.cy - height / 2
                width: 1
                height: index % 5 === 0 ? 18 : 8
                color: root.line
                opacity: 0.25 + 0.6 * (1 - index * 40 / (root.sw - 20 - horizon.rightFrom))
            }
        }

        Repeater {
            model: Math.max(0, Math.floor((horizon.leftTo - 20) / 40))

            delegate: Rectangle {
                required property int index

                x: horizon.leftTo - index * 40
                y: root.cy - height / 2
                width: 1
                height: index % 5 === 0 ? 18 : 8
                color: root.line
                opacity: 0.25 + 0.6 * (1 - index * 40 / (horizon.leftTo - 20))
            }
        }
    }

    Item {
        id: instrument

        anchors.fill: parent
        opacity: 1 - root.closeT
        transform: Scale {
            origin.x: root.cx
            origin.y: root.cy
            xScale: 1 - 0.1 * root.closeT
            yScale: 1 - 0.1 * root.closeT
        }

        // clicks inside the orbit stay, the wheel turns the dial anywhere over the instrument
        MouseArea {
            x: root.cx - root.orbitR - 40
            y: root.cy - root.orbitR - 40
            width: 2 * (root.orbitR + 40)
            height: width
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const r = root.orbitR + 40;
                    return Math.hypot(point.x - r, point.y - r) <= r;
                }
            }
        }

        MouseArea {
            property real acc: 0

            x: root.cx - root.orbitR - 300
            y: root.cy - root.orbitR - 40
            width: root.bandX + root.bandW - x
            height: 2 * (root.orbitR + 40)
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                acc += wheel.angleDelta.y;
                while (Math.abs(acc) >= 120) {
                    root.step(acc > 0 ? -1 : 1);
                    acc -= Math.sign(acc) * 120;
                }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.sweep

            ShapePath {
                fillColor: Qt.alpha(Base16.crust, Theme.light ? 0.45 : 0.6)
                strokeColor: Qt.alpha(root.line, 0.5)
                strokeWidth: 1

                PathAngleArc {
                    centerX: root.cx
                    centerY: root.cy
                    radiusX: root.ring2 + 34
                    radiusY: root.ring2 + 34
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.line
                strokeWidth: 1.5

                PathAngleArc {
                    centerX: root.cx
                    centerY: root.cy
                    radiusX: root.orbitR
                    radiusY: root.orbitR
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        Repeater {
            model: root.bezel

            delegate: Rectangle {
                required property var modelData
                readonly property bool major: modelData % 12 === 0
                readonly property real r: root.ring2 + 12 + width / 2

                x: root.cx + r * Math.cos(modelData * Math.PI / 180) - width / 2
                y: root.cy + r * Math.sin(modelData * Math.PI / 180) - height / 2
                width: major ? 14 : 7
                height: major ? 1.6 : 1
                rotation: modelData
                color: root.line
                opacity: root.clamp01(root.t / 0.7)
            }
        }

        // the focus slot: the band behind the reticle row never moves, results turn through it
        Rectangle {
            x: root.bandX
            y: root.cy - root.bandH / 2
            width: root.bandW
            height: root.bandH
            topLeftRadius: root.bandH / 2
            bottomLeftRadius: root.bandH / 2
            opacity: root.fanT
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(root.accent, 0.2)), 0.94) }
                GradientStop { position: 0.45; color: Qt.alpha(Qt.tint(Base16.base01, Qt.alpha(root.accent, 0.08)), 0.85) }
                GradientStop { position: 1; color: Qt.alpha(Base16.base01, 0) }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const item = root.mode === "calc" ? root.calcRows[root.calcSel] : root.cur;
                    if (item) root.activate(item);
                }
            }
        }

        // where the visible rows sit in the whole list
        Item {
            id: gauge

            readonly property int total: root.listMode ? root.count : 0
            readonly property int ticks: Math.min(total, 60)
            readonly property real gr: root.orbitR - 68
            readonly property int selTick: Math.floor(root.host.current * ticks / Math.max(1, total))
            readonly property real selAngle: -56 + 112 * (selTick + 0.5) / Math.max(1, ticks)

            anchors.fill: parent
            visible: total > 9
            opacity: root.fanT * root.riseFade

            Repeater {
                model: gauge.visible ? gauge.ticks : 0

                delegate: Rectangle {
                    required property int index
                    readonly property int first: Math.floor(index * gauge.total / gauge.ticks)
                    readonly property int last: Math.floor((index + 1) * gauge.total / gauge.ticks) - 1
                    readonly property bool sel: index === gauge.selTick
                    readonly property bool inView: last >= root.host.current - 4 && first <= root.host.current + 4
                    readonly property real a: -56 + 112 * (index + 0.5) / gauge.ticks

                    x: root.cx + gauge.gr * Math.cos(a * Math.PI / 180) - width / 2
                    y: root.cy + gauge.gr * Math.sin(a * Math.PI / 180) - height / 2
                    width: sel ? 14 : 6
                    height: sel ? 3 : 2
                    radius: height / 2
                    rotation: a
                    color: sel ? root.accent : inView ? Base16.base05 : root.line
                    opacity: inView && !sel ? 0.7 : 1
                }
            }

            Text {
                x: root.cx + (gauge.gr - 34) * Math.cos(gauge.selAngle * Math.PI / 180) - width / 2
                y: root.cy + (gauge.gr - 34) * Math.sin(gauge.selAngle * Math.PI / 180) - height / 2
                textFormat: Text.StyledText
                text: `<font color="${Base16.base05}">${root.host.current + 1}</font>/${gauge.total}`
                color: root.dim
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
            }

            Mono {
                x: root.cx + gauge.gr * Math.cos(-61 * Math.PI / 180) - width / 2
                y: root.cy + gauge.gr * Math.sin(-61 * Math.PI / 180) - height / 2 - 4
                text: "PgUp"
                font.pixelSize: 12
            }

            Mono {
                x: root.cx + gauge.gr * Math.cos(61 * Math.PI / 180) - width / 2
                y: root.cy + gauge.gr * Math.sin(61 * Math.PI / 180) - height / 2 + 4
                text: "PgDn"
                font.pixelSize: 12
            }
        }

        // the C of mode segments left of the hub
        Repeater {
            model: root.host.modes

            delegate: Item {
                id: seg

                required property var modelData
                required property int index
                readonly property real e: root.ease(root.clamp01((root.sweep - Math.abs(index - 2) * 0.12) / 0.64))
                readonly property real mid: 180 + (root.modeAngles[index] - 180) * e
                readonly property real half: 10.5 * e
                readonly property bool on: root.mode === modelData.id
                readonly property real midR: (root.ring1 + root.ring2) / 2

                anchors.fill: parent
                opacity: e

                Shape {
                    id: sector

                    // full size at the origin, so the mask needs no coordinate mapping
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    containsMode: Shape.FillContains

                    ShapePath {
                        fillColor: segMouse.containsMouse && !seg.on ? Qt.tint(Base16.base02, Qt.alpha(root.accent, 0.25)) : Base16.base02
                        strokeColor: root.line
                        strokeWidth: 1
                        startX: root.cx + root.ring2 * Math.cos((seg.mid - seg.half) * Math.PI / 180)
                        startY: root.cy + root.ring2 * Math.sin((seg.mid - seg.half) * Math.PI / 180)

                        PathAngleArc {
                            centerX: root.cx
                            centerY: root.cy
                            radiusX: root.ring2
                            radiusY: root.ring2
                            startAngle: seg.mid - seg.half
                            sweepAngle: 2 * seg.half
                            moveToStart: false
                        }

                        PathAngleArc {
                            centerX: root.cx
                            centerY: root.cy
                            radiusX: root.ring1
                            radiusY: root.ring1
                            startAngle: seg.mid + seg.half
                            sweepAngle: -2 * seg.half
                            moveToStart: false
                        }

                        PathLine {
                            x: root.cx + root.ring2 * Math.cos((seg.mid - seg.half) * Math.PI / 180)
                            y: root.cy + root.ring2 * Math.sin((seg.mid - seg.half) * Math.PI / 180)
                        }
                    }

                    MouseArea {
                        id: segMouse

                        anchors.fill: parent
                        containmentMask: sector
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (seg.on) return;
                            root.snapshot();
                            root.host.setMode(seg.modelData.id);
                        }
                    }
                }

                Text {
                    x: root.cx + (root.ring2 + 22) * Math.cos(seg.mid * Math.PI / 180) - width
                    y: root.cy + (root.ring2 + 22) * Math.sin(seg.mid * Math.PI / 180) - height / 2
                    text: seg.modelData.label
                    color: seg.on ? root.strong : root.dim
                    font.family: "Archivo"
                    font.pixelSize: 16
                    font.weight: seg.on ? 680 : 480
                    font.variableAxes: ({ wdth: 112 })
                }
            }
        }

        // the accent fill slides along the C when the mode changes
        Shape {
            id: fill

            readonly property int at: Math.max(0, root.modeIndex)
            readonly property real e: root.ease(root.clamp01((root.sweep - Math.abs(at - 2) * 0.12) / 0.64))
            readonly property real from: 180 + (Math.min(root.headA, root.tailA) - 180) * e - 10.5 * e
            readonly property real to: 180 + (Math.max(root.headA, root.tailA) - 180) * e + 10.5 * e

            x: root.cx - root.ring2
            y: root.cy - root.ring2
            width: 2 * root.ring2
            height: width
            opacity: e
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.accent
                strokeColor: root.accent
                strokeWidth: 1

                PathAngleArc {
                    centerX: root.ring2
                    centerY: root.ring2
                    radiusX: root.ring2
                    radiusY: root.ring2
                    startAngle: fill.from
                    sweepAngle: fill.to - fill.from
                }

                PathAngleArc {
                    centerX: root.ring2
                    centerY: root.ring2
                    radiusX: root.ring1
                    radiusY: root.ring1
                    startAngle: fill.to
                    sweepAngle: fill.from - fill.to
                    moveToStart: false
                }
            }
        }

        Repeater {
            model: root.host.modes

            delegate: Text {
                required property var modelData
                required property int index
                readonly property real e: root.ease(root.clamp01((root.sweep - Math.abs(index - 2) * 0.12) / 0.64))
                readonly property real mid: (180 + (root.modeAngles[index] - 180) * e) * Math.PI / 180
                readonly property real midR: (root.ring1 + root.ring2) / 2

                x: root.cx + midR * Math.cos(mid) - width / 2
                y: root.cy + midR * Math.sin(mid) - height / 2
                opacity: e
                readonly property real at: root.modeAngles[index]

                text: modelData.glyph
                color: at >= Math.min(root.headA, root.tailA) - 10.5 && at <= Math.max(root.headA, root.tailA) + 10.5 ? Theme.onAccent : Base16.base05
                font.family: Theme.iconFamily
                font.pixelSize: 21
            }
        }

        Repeater {
            model: [{ angle: 251, label: "⇧Tab" }, { angle: 109, label: "Tab" }]

            delegate: Mono {
                required property var modelData

                x: root.cx + (root.ring1 + root.ring2) / 2 * Math.cos(modelData.angle * Math.PI / 180) - width / 2
                y: root.cy + (root.ring1 + root.ring2) / 2 * Math.sin(modelData.angle * Math.PI / 180) - height / 2
                opacity: root.sweep
                text: modelData.label
                color: root.faint
                font.pixelSize: 12
            }
        }

        // the arm from the hub to the reticle, with the query echoed on it
        Rectangle {
            x: root.cx + root.hubR + 3
            y: root.cy - 1.25
            width: root.orbitR - 49 - root.hubR - 3
            height: 2.5
            color: root.accent
            opacity: root.sweep
        }

        Rectangle {
            x: root.cx + root.hubR + 1.5
            y: root.cy - 4.5
            width: 9
            height: 9
            radius: 4.5
            color: root.accent
            opacity: root.sweep
        }

        Rectangle {
            readonly property real from: root.ring2 + 44
            readonly property real to: root.orbitR - 118

            visible: search.text !== "" && root.mode !== "emoji"
            x: root.cx + (from + to) / 2 - width / 2
            y: root.cy - height / 2
            width: Math.min(echo.implicitWidth, to - from - 24) + 24
            height: 28
            radius: 14
            color: Base16.base01
            border.color: root.accent
            opacity: root.sweep

            Mono {
                id: echo

                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.to - parent.from - 24)
                elide: Text.ElideRight
                text: search.text
                color: root.strong
                font.pixelSize: 15
            }
        }

        Item {
            id: hub

            x: root.cx - root.hubR
            y: root.cy - root.hubR
            width: 2 * root.hubR
            height: width
            scale: 0.86 + 0.14 * (1 - Math.pow(1 - root.clamp01(root.t / 0.53), 5))
            opacity: root.clamp01(root.t / 0.53)

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Base16.base00
                border.color: root.line
                gradient: Gradient {
                    GradientStop { position: 0.55; color: Base16.base00 }
                    GradientStop { position: 1; color: Qt.tint(Base16.base00, Qt.alpha(Base16.base01, 0.4)) }
                }
            }

            Rectangle {
                anchors {
                    fill: parent
                    margins: 1
                }
                radius: width / 2
                color: "transparent"
                border.width: 9
                border.color: Qt.alpha(Base16.base01, 0.55)
            }

            Rectangle {
                anchors {
                    fill: parent
                    margins: 10
                }
                radius: width / 2
                color: "transparent"
                border.color: Qt.alpha(root.line, 0.55)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.22
                text: root.mode === "calc" ? "\u{F00EC}" : "\u{F0349}"
                color: root.dim
                font.family: Theme.iconFamily
                font.pixelSize: 22
            }

            Row {
                anchors.centerIn: parent

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: root.host.modes[Math.max(0, root.modeIndex)].hint
                    color: root.faint
                    font.family: Theme.fontFamily
                    font.pixelSize: 19
                }

                TextInput {
                    id: search

                    anchors.verticalCenter: parent.verticalCenter
                    // room for the caret, which the clip would hide on an empty field
                    width: Math.min(implicitWidth + 5, hub.width * 0.8)
                    color: root.strong
                    selectionColor: root.accent
                    selectedTextColor: Theme.onAccent
                    font.family: Theme.fontFamily
                    font.pixelSize: text ? Math.round(Math.max(22, Math.min(50, hub.width * 0.78 / (text.length * 0.6)))) : 19
                    font.weight: Font.Light
                    clip: true
                    cursorDelegate: Rectangle {
                        width: 3
                        height: search.cursorRectangle.height
                        radius: 1.5
                        color: root.accent

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite

                            PauseAnimation { duration: 530 }
                            NumberAnimation { to: 0; duration: 80 }
                            PauseAnimation { duration: 450 }
                            NumberAnimation { to: 1; duration: 80 }
                        }
                    }

                    onTextChanged: root.host.query = text
                    Keys.onPressed: event => root.keyPressed(event)
                }
            }

            Mono {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.77 - height
                text: root.mode === "calc" ? "" : `${root.count} ${root.mode === "clipboard" ? (root.count === 1 ? "entry" : "entries") : (root.count === 1 ? "result" : "results")}`
            }
        }

        Item {
            id: shelf

            anchors.fill: parent
            opacity: root.riseFade

            Repeater {
                model: root.host.sources.shelfItems

                delegate: Socket {}
            }
        }

        Repeater {
            model: root.ghostItems

            delegate: Orbiter {
                required property int index

                ghost: true
                d: root.ghostLo + index - root.ghostPos - 2.5 * root.ghostT
            }
        }

        Repeater {
            model: ScriptModel {
                values: root.listMode ? root.items.slice(root.lo, root.host.current + 11) : []
                objectProp: "key"
            }

            delegate: Orbiter {
                required property int index

                d: root.lo + index - root.pos + root.rise
            }
        }

        Repeater {
            model: root.calcRows

            delegate: Orbiter {
                required property int index

                d: index - root.calcPos + root.rise
            }
        }

        Repeater {
            model: ScriptModel {
                values: root.mode === "emoji" ? root.items.slice(root.emojiLo, root.emojiLo + 51) : []
                objectProp: "key"
            }

            delegate: Bead {}
        }

        // the reticle stays put and pulses once when a result locks in
        Item {
            id: reticle

            x: root.cx + root.orbitR
            y: root.cy
            opacity: root.fanT * (root.innerSel ? 0.35 : 1)

            SequentialAnimation on scale {
                id: pulse

                running: false

                NumberAnimation { to: 1.06; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { to: 1; duration: 90; easing.type: Easing.InQuad }
            }

            Connections {
                target: root.host

                function onCurrentChanged() {
                    pulse.restart();
                }
            }

            Rectangle {
                x: -53.5
                y: -53.5
                visible: !root.innerSel
                width: 107
                height: 107
                radius: width / 2
                color: "transparent"
                border.width: 7
                border.color: Qt.alpha(root.accent, 0.18)
            }

            Rectangle {
                x: -47.75
                y: -47.75
                width: 95.5
                height: 95.5
                radius: width / 2
                color: "transparent"
                border.width: 2.5
                border.color: root.accent
            }

            Repeater {
                model: [-90, 90, 0]

                delegate: Rectangle {
                    required property var modelData

                    x: 56.5 * Math.cos(modelData * Math.PI / 180) - width / 2
                    y: 56.5 * Math.sin(modelData * Math.PI / 180) - height / 2
                    width: modelData === 0 ? 9 : 2
                    height: modelData === 0 ? 2 : 9
                    color: root.accent
                }
            }
        }

        Item {
            id: emojiCard

            readonly property var entry: root.mode === "emoji" ? root.cur : null

            x: root.cx + root.orbitR + 74
            y: root.cy - height / 2
            width: emojiInfo.width
            height: emojiInfo.height
            visible: entry !== null
            opacity: root.fanT * root.riseFade

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (emojiCard.entry) root.host.run(emojiCard.entry)
            }

            Column {
                id: emojiInfo


                Name {
                    width: Math.min(implicitWidth, root.cardW)
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    text: root.hl(emojiCard.entry?.title, emojiCard.entry)
                    color: root.strong
                    font.pixelSize: 36
                    font.weight: 620
                }

                Row {
                    topPadding: 6
                    spacing: 18

                    Mono {
                        width: Math.min(implicitWidth, root.cardW - 220)
                        elide: Text.ElideRight
                        text: emojiCard.entry?.detail ?? ""
                        color: Base16.base05
                        font.pixelSize: 16
                    }

                    Mono {
                        text: root.codepoints(emojiCard.entry?.glyph ?? "")
                        font.pixelSize: 16
                    }
                }

                Row {
                    topPadding: 14
                    spacing: 18

                    Hint {
                        key: "↵"
                        label: "copy"
                    }

                    Hint {
                        key: "← →"
                        label: "inner rings"
                    }
                }
            }
        }

        Mono {
            x: root.cx + root.orbitR + 74
            y: root.cy - height / 2
            visible: root.mode === "calc" ? root.calcRows.length === 0 : root.count === 0
            opacity: root.fanT
            text: root.host.sources.emptyText
            font.pixelSize: 20
        }
    }
}
