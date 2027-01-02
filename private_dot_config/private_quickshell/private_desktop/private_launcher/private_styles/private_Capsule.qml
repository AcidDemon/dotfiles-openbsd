import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../Match.js" as Match

// a frosted capsule at 37 % height, the results on a sheet dropped below it;
// a sigil typed first (@ @@ # : =) switches the mode and moves into the lens
Item {
    id: root

    required property var host
    readonly property string mode: host.launcher.mode
    readonly property string tab: host.tabMode
    readonly property var items: host.sources.items
    readonly property bool listMode: tab === "apps" || tab === "windows" || tab === "clipboard"
    readonly property bool compact: width < 3000
    readonly property var m: compact
        ? { capW: 900, capH: 86, inset: 20, gap: 12, row: 56, icon: 36, query: 42, name: 20, detail: 16, mono: 13, chip: 50, chips: 6, radius: 30 }
        : { capW: 1200, capH: 112, inset: 24, gap: 14, row: 66, icon: 42, query: 60, name: 23, detail: 17, mono: 14, chip: 56, chips: 8, radius: 34 }
    readonly property real k: m.row / 66
    readonly property string sans: "NotoSans Nerd Font"
    readonly property color accent: Theme.accClock
    readonly property color glass: Qt.alpha(Base16.base00, Theme.light ? 0.68 : 0.72)
    readonly property color shadow: Theme.light ? Qt.alpha(Base16.base05, 0.4) : Qt.alpha(Theme.crust, 0.85)
    readonly property var sigils: ({ apps: "\u{F0349}", windows: "@", "windows-here": "@@", clipboard: "#", emoji: ":", calc: "=" })
    readonly property var nouns: ({ apps: ["app", "apps"], windows: ["window", "windows"], clipboard: ["entry", "entries"], emoji: ["emoji", "emoji"], calc: ["result", "results"] })
    readonly property var clipGlyphs: ({ text: "\u{F09A8}", links: "\u{F0337}", code: "\u{F0169}", term: "\u{F018D}", color: "\u{F03D8}", images: "\u{F02E9}", all: "\u{F0328}" })
    readonly property var actions: ({ app: "Open", window: "Focus", clip: "Copy" })
    // Sources has no forget() yet; Del and its hint turn on once it does
    readonly property bool canForget: typeof host.sources.forget === "function"

    readonly property real capY: Math.round(height * 0.37 - m.capH / 2)
    readonly property real sheetTop: capY + m.capH + m.gap
    readonly property real sheetWidth: m.capW - 2 * m.inset
    readonly property real footerFull: 100
    // right after a mode switch Sources can still hold the previous mode's shelf for one binding pass
    readonly property var shelf: {
        const kinds = { apps: "app", windows: "appfilter", clipboard: "filter", emoji: "emoji", calc: "calc" };
        return host.sources.shelfItems.filter(item => item.kind === kinds[tab]);
    }
    readonly property bool footerShown: tab === "calc" ? shelf.length > 0
        : items.length > 0 || ((tab === "windows" || tab === "clipboard") && shelf.length > 0)
    // room down to 6 % above the bottom edge for the rows, under the footer
    readonly property real maxBody: height * 0.94 - sheetTop - 20 - footerFull
    readonly property int columns: 10
    readonly property real cellWidth: (sheetWidth - 28) / columns
    readonly property real cellHeight: Math.round(Math.min(102, cellWidth))
    readonly property real discSize: Math.min(88, cellHeight - 8)
    readonly property int emojiRows: Math.max(1, Math.min(Math.ceil(items.length / columns), 5, Math.floor((maxBody - 10) / cellHeight)))
    readonly property real emptyHeight: m.row + 18
    readonly property real heroSize: Math.round(m.query * 2.27)
    // the calc result starts where the query does
    readonly property real heroX: 12 + (m.capH - 24) + 24 - m.inset - 10
    readonly property real bodyTarget: {
        if (tab === "calc") return host.sources.calcResult ? 22 + heroSize + 18 + 36 + 18 : emptyHeight;
        if (items.length === 0) return emptyHeight;
        if (tab === "emoji") return emojiRows * cellHeight + 10;
        if (tab === "clipboard") {
            let sum = 0;
            for (let i = 0; i < items.length; i++) {
                const next = itemHeight(items[i], i === host.current);
                if (i > 0 && sum + next > maxBody) break;
                sum += next;
            }
            return sum;
        }
        return Math.min(items.length, 8, Math.max(1, Math.floor(maxBody / m.row))) * m.row;
    }
    property real bodyHeight: bodyTarget
    readonly property int pageSize: tab === "emoji" ? columns * emojiRows : Math.max(1, Math.floor(bodyTarget / m.row))
    readonly property string emptyLine: tab === "calc" ? "Type an expression"
        : host.query.trim() ? `No ${nouns[tab][1]} match`
        : ({ windows: "No open windows", clipboard: "Clipboard is empty" })[tab] ?? host.sources.emptyText

    // open: scrim and capsule, the sheet unrolls 60 ms later;
    // close: the sheet rolls up into the capsule, then capsule and scrim fade
    property bool opened: false
    property bool unrolled: false
    property bool fading: false
    readonly property bool shown: opened && !fading
    readonly property int closeDuration: 280
    property real reveal: unrolled && !host.closing ? 1 : 0
    // niri's blur cannot fade or scale, so it comes once the capsule has its size and goes halfway through its fade
    property Region blurRegion: capsule.opacity > 0.5 && capsule.scale > 0.998 ? glassRegion : null
    // rows cascade in after opening and after the results change, not when scrolling creates them
    property bool staggering: true

    function setQuery(text) {
        search.text = text;
        search.forceActiveFocus();
    }

    function isImage(item) {
        return item.kind === "clip" && Match.clipKind(item) === "images";
    }

    function itemHeight(item, selected) {
        return isImage(item) ? Math.round((selected ? 212 : 84) * k) : m.row;
    }

    function clipType(item) {
        const kind = Match.clipKind(item);
        if (kind !== "text" && kind !== "code") return kind;
        const text = item.title.trim();
        if (/^#[0-9a-f]{3,8}$/i.test(text)) return "color";
        if (/^(\$ |sudo |nix |git |just |cd |ls |cat |ssh |systemctl |cargo |npm )/.test(text)) return "term";
        if (kind === "code" || /[{};]|=>/.test(text)) return "code";
        return "text";
    }

    // "[[ binary data 1.4 MiB png 1600x450 ]]" → "1600 × 450 PNG, 1.4 MiB"
    function imageMeta(item) {
        const match = item.title.match(/binary data (.+?) (\w+) (\d+)x(\d+)/);
        return match ? `${match[3]} × ${match[4]} ${match[2].toUpperCase()}, ${match[1]}` : "";
    }

    // matched letters bold and underlined, so they read in the muted themes too
    function marked(text, color) {
        return Match.highlight(text, host.sources.query, color)
            .replace(/<font color="([^"]*)">/g, '<font color="$1"><b><u>')
            .replace(/<\/font>/g, "</u></b></font>");
    }

    // only from Apps, so other modes can search for these characters; @ in Windows narrows to this workspace
    function sigilTarget(text) {
        if (mode === "windows") return text.startsWith("@") ? "windows-here" : "";
        if (mode !== "apps") return "";
        if (text.startsWith("@")) return text.startsWith("@@") ? "windows-here" : "windows";
        return ({ "#": "clipboard", ":": "emoji", "=": "calc" })[text[0]] ?? "";
    }

    function alternatives(result) {
        if (!/^-?\d+(\.\d+)?$/.test(result)) return [];
        const n = Number(result);
        const out = [];
        if (Number.isInteger(n) && Math.abs(n) < 2 ** 53) out.push(`${n < 0 ? "-" : ""}0x${Math.abs(n).toString(16)}`);
        if (n !== 0 && (Math.abs(n) >= 1000 || Math.abs(n) < 0.01)) out.push(n.toExponential().replace("e+", "e"));
        return out;
    }

    function windowsOf(item) {
        if (item.kind !== "app") return [];
        return ToplevelManager.toplevels.values.filter(t => t.appId === item.entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === item.entry.id);
    }

    Component.onCompleted: {
        search.forceActiveFocus();
        opened = true;
    }
    onItemsChanged: {
        staggering = true;
        staggerWindow.restart();
    }
    onTabChanged: footerFade.restart()

    Behavior on bodyHeight {
        NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
    }

    // durations follow the direction, set before the animation starts
    Behavior on reveal {
        id: unroll

        NumberAnimation {
            duration: unroll.targetValue === 0 ? 140 : 260
            easing.type: unroll.targetValue === 0 ? Easing.InCubic : Easing.OutQuint
        }
    }

    Timer {
        interval: 60
        running: root.opened
        onTriggered: root.unrolled = true
    }

    Timer {
        id: staggerWindow

        interval: 400
        running: true
        onTriggered: root.staggering = false
    }

    // a pixel inside the glass: blur ends in whole pixels, and those steps would show around the smooth corners
    Region {
        id: glassRegion

        x: capsule.x + 1
        y: capsule.y + 1
        width: capsule.width - 2
        height: capsule.height - 2
        radius: height / 2

        Region {
            x: sheet.x + 1
            y: sheet.y + 1
            width: sheet.width - 2
            height: Math.max(0, sheet.height - 2)
            // less than the inset asks for, or dark steps show inside the thin rim
            radius: sheet.radius - 3
        }
    }

    Timer {
        interval: 140
        running: root.host.closing
        onTriggered: root.fading = true
    }

    // an edge with the glass painted under it, which a Rectangle leaves out under its own border
    component Rim: Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
    }

    component Label: Text {
        color: Theme.fg
        textFormat: Text.PlainText
        font.family: "NotoSans Nerd Font"
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        verticalAlignment: Text.AlignVCenter
    }

    component Mono: Label {
        font.family: Theme.fontFamily
    }

    component Sym: Label {
        font.family: Theme.iconFamily
    }

    // what Enter does; inverted on the accent pill so it stands out there
    component ActionChip: Rectangle {
        id: chip

        property string label
        property bool onPill: true
        property real textSize: 14
        readonly property color ink: onPill ? Theme.accClock : Theme.onAccent

        signal clicked

        implicitWidth: chipRow.implicitWidth + 26
        implicitHeight: 36
        radius: 18
        color: onPill ? Theme.onAccent : Theme.accClock

        Row {
            id: chipRow

            anchors.centerIn: parent
            spacing: 8

            Sym {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0311}"
                font.pixelSize: 18
                color: chip.ink
            }

            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                font.pixelSize: chip.textSize
                font.weight: Font.DemiBold
                color: chip.ink
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // a round shelf chip: app icon or emoji, running dot, count badge
    component Disc: Item {
        id: disc

        property real size: 56
        property string icon: ""
        property string emoji: ""
        property int count: 0
        property bool running: false
        property bool active: false
        property bool dimmed: false

        signal clicked

        width: size
        height: size + 12
        opacity: dimmed ? 0.4 : 1

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Rectangle {
            id: face

            width: disc.size
            height: disc.size
            radius: disc.size / 2
            color: Qt.alpha(Base16.base02, 0.7)
            border.width: disc.active ? 2 : 1
            border.color: disc.active ? Theme.accClock : Qt.alpha(Base16.base05, discMouse.containsMouse ? 0.35 : 0.08)
            scale: discMouse.containsMouse ? 1.08 : 1

            Behavior on scale {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack }
            }

            IconImage {
                anchors.centerIn: parent
                visible: disc.icon !== ""
                implicitSize: Math.round(disc.size * 0.58)
                source: disc.icon ? Quickshell.iconPath(disc.icon, true) : ""
            }

            Text {
                anchors.centerIn: parent
                visible: disc.emoji !== ""
                text: disc.emoji
                font.family: "Noto Color Emoji"
                font.pixelSize: Math.round(disc.size * 0.5)
            }
        }

        Rectangle {
            anchors.horizontalCenter: face.horizontalCenter
            y: disc.size + 6
            visible: disc.running || disc.active
            width: disc.active ? 16 : 6
            height: 6
            radius: 3
            color: Theme.accClock

            Behavior on width {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }

        Rectangle {
            x: disc.size - width + 6
            y: -4
            visible: disc.count > 0
            width: Math.max(22, badge.implicitWidth + 12)
            height: 22
            radius: 11
            color: Base16.base05
            border.width: 2
            border.color: Qt.alpha(Base16.base00, 0.8)

            Mono {
                id: badge

                anchors.centerIn: parent
                text: disc.count
                font.pixelSize: 12
                font.weight: Font.Bold
                color: Base16.base00
            }
        }

        MouseArea {
            id: discMouse

            anchors.fill: face
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: disc.clicked()
        }
    }

    // a rounded hit area, so clicks in a shape's transparent corners still reach the host and close
    component RoundMask: QtObject {
        required property Rectangle shape

        function contains(point: point): bool {
            const r = shape.radius;
            const dx = Math.max(r - point.x, point.x - shape.width + r, 0);
            const dy = Math.max(r - point.y, point.y - shape.height + r, 0);
            return point.x >= 0 && point.y >= 0 && point.x < shape.width && point.y < shape.height && dx * dx + dy * dy <= r * r;
        }
    }

    component LensSigil: Text {
        property real base: 60
        readonly property bool glyph: text === "\u{F0349}"

        anchors.centerIn: parent
        color: Theme.accClock
        font.family: glyph ? Theme.iconFamily : Theme.fontFamily
        font.pixelSize: Math.round(base * (glyph ? 0.7 : text.length > 1 ? 0.56 : 0.8))
        font.weight: Font.Bold
    }

    // a spotlight: light where the capsule floats, dim at the edges; an ellipse is a circle scaled in y
    Shape {
        id: scrim

        readonly property real rx: root.m.capW * 1.35
        readonly property real ry: root.height * 0.62
        readonly property color tone: Theme.light ? Base16.mantle : Theme.crust

        width: root.width
        height: root.height * rx / ry
        visible: root.host.dimmed
        opacity: root.shown ? 1 : 0
        transform: Scale {
            yScale: scrim.ry / scrim.rx
        }

        Behavior on opacity {
            id: scrimFade

            NumberAnimation { duration: scrimFade.targetValue === 0 ? 120 : 180; easing.type: Easing.OutCubic }
        }

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: scrim.width / 2
                centerY: (root.capY + root.m.capH / 2) * scrim.rx / scrim.ry
                centerRadius: scrim.rx
                focalX: centerX
                focalY: centerY

                // stronger on the laptop, where the bright wallpaper fought the capsule
                GradientStop { position: 0; color: Qt.alpha(scrim.tone, Theme.light ? 0 : root.compact ? 0.36 : 0.22) }
                GradientStop { position: 1; color: Qt.alpha(scrim.tone, Theme.light ? 0.5 : root.compact ? 0.78 : 0.74) }
            }

            PathRectangle {
                width: scrim.width
                height: scrim.height
            }
        }
    }

    Item {
        id: capsule

        x: Math.round((root.width - root.m.capW) / 2)
        y: root.capY
        width: root.m.capW
        height: root.m.capH
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.95
        transform: Translate {
            y: root.shown ? 0 : 14

            Behavior on y {
                NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
            }
        }

        Behavior on opacity {
            id: capsuleFade

            NumberAnimation { duration: capsuleFade.targetValue === 0 ? 120 : 200; easing.type: Easing.OutCubic }
        }

        // floating free of every edge, so the scale may spring a little
        Behavior on scale {
            id: capsuleScale

            NumberAnimation {
                duration: capsuleScale.targetValue < 1 ? 120 : 320
                easing.type: capsuleScale.targetValue < 1 ? Easing.InCubic : Easing.OutBack
                easing.overshoot: 1.1
            }
        }

        RectangularShadow {
            anchors.fill: parent
            radius: height / 2
            offset.y: 40
            blur: 90
            spread: -30
            color: root.shadow
        }

        // the focus halo around the rim
        Rectangle {
            anchors {
                fill: parent
                margins: -7
            }
            radius: height / 2
            color: "transparent"
            border.width: 7
            border.color: Qt.alpha(root.accent, 0.08)
        }

        Rectangle {
            id: capsuleBody

            anchors.fill: parent
            radius: height / 2
            color: root.glass

            Rim {
                border.width: 1.5
                border.color: Qt.alpha(root.accent, 0.45)
            }
        }

        MouseArea {
            anchors.fill: parent
            containmentMask: RoundMask { shape: capsuleBody }
            onClicked: search.forceActiveFocus()
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 12
                rightMargin: 12
            }
            spacing: 0

            Item {
                id: lens

                readonly property string sigil: root.sigils[root.mode] ?? ""
                property string shownSigil: ""

                Layout.preferredWidth: root.m.capH - 24
                Layout.preferredHeight: root.m.capH - 24
                Component.onCompleted: shownSigil = sigil
                onSigilChanged: {
                    outgoing.text = shownSigil;
                    shownSigil = sigil;
                    swap.restart();
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.alpha(root.accent, 0.16)
                }

                LensSigil {
                    id: outgoing

                    base: root.m.query
                    opacity: 0
                }

                LensSigil {
                    id: incoming

                    base: root.m.query
                    text: lens.sigil
                }

                // the old sigil turns out, the new one turns in
                ParallelAnimation {
                    id: swap

                    NumberAnimation { target: outgoing; property: "rotation"; from: 0; to: -90; duration: 220; easing.type: Easing.InCubic }
                    NumberAnimation { target: outgoing; property: "opacity"; from: 1; to: 0; duration: 180 }
                    NumberAnimation { target: incoming; property: "rotation"; from: 90; to: 0; duration: 320; easing.type: Easing.OutBack }
                    NumberAnimation { target: incoming; property: "opacity"; from: 0; to: 1; duration: 220 }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 24

                TextInput {
                    id: search

                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    color: Theme.fg
                    selectionColor: root.accent
                    selectedTextColor: Theme.onAccent
                    font.family: root.tab === "calc" ? Theme.fontFamily : root.sans
                    font.pixelSize: root.tab === "calc" ? Math.round(root.m.query * 0.82) : root.m.query
                    font.weight: Font.Light
                    font.letterSpacing: root.tab === "calc" ? 0 : -root.m.query * 0.01
                    clip: true
                    cursorDelegate: Item {
                        width: 3

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: Math.round(root.m.query * 1.05)
                            radius: 1.5
                            color: root.accent
                        }
                    }

                    onTextChanged: {
                        const target = root.sigilTarget(text);
                        if (target) {
                            const rest = text.slice(text.startsWith("@@") ? 2 : 1);
                            root.host.setMode(target);
                            text = rest;
                            return;
                        }
                        root.host.query = text;
                    }
                    Keys.onPressed: event => {
                        const grid = root.tab === "emoji";
                        const alt = event.modifiers & Qt.AltModifier;
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        const filters = root.host.sources.clipFilters;
                        if (event.key === Qt.Key_Backspace && text === "" && root.mode !== "apps" && !event.isAutoRepeat) root.host.setMode("apps");
                        else if (grid && event.key === Qt.Key_Left) root.host.move(-1);
                        else if (grid && event.key === Qt.Key_Right) root.host.move(1);
                        else if (grid && (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K))) root.host.move(-root.columns);
                        else if (grid && (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J))) root.host.move(root.columns);
                        else if (alt && root.tab === "clipboard" && event.key >= Qt.Key_1 && event.key < Qt.Key_1 + filters.length)
                            root.host.sources.clipFilter = filters[event.key - Qt.Key_1].key;
                        else if (root.canForget && event.key === Qt.Key_Delete && root.host.currentItem?.kind === "clip")
                            root.host.sources.forget(root.host.currentItem);
                        else {
                            root.host.handleKey(event, root.pageSize);
                            return;
                        }
                        event.accepted = true;
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 6
                        visible: search.text === ""
                        text: root.host.modes.find(m => m.id === root.tab)?.hint ?? ""
                        color: Base16.overlay0
                        font: search.font
                    }
                }
            }

            Mono {
                Layout.leftMargin: 12
                Layout.rightMargin: 18
                visible: root.items.length > 0 || root.host.query !== ""
                text: {
                    const n = root.items.length;
                    const shown = n >= root.host.sources.limit ? `${n}+` : n;
                    return `<b><font color="${Theme.fg}">${shown}</font></b>&nbsp;${root.nouns[root.tab][n === 1 ? 0 : 1]}`;
                }
                textFormat: Text.StyledText
                font.pixelSize: root.m.mono
                font.weight: Font.Medium
                color: Theme.fgDim
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 44
                Layout.rightMargin: 16
                color: Qt.alpha(Base16.base05, 0.14)
            }

            // the active mode stretches into an accent pill with its label
            Item {
                id: modes

                readonly property int index: root.host.modes.findIndex(m => m.id === root.tab)
                readonly property real activeWidth: 14 + 22 + 8 + Math.ceil(activeLabel.advanceWidth) + 18

                Layout.preferredWidth: modeRow.implicitWidth
                Layout.preferredHeight: 44

                TextMetrics {
                    id: activeLabel

                    font.family: root.sans
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    text: root.host.modes[modes.index]?.label ?? ""
                }

                Rectangle {
                    x: modes.index * 48
                    width: modes.activeWidth
                    height: 44
                    radius: 22
                    color: root.accent

                    Behavior on x {
                        SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.25 }
                    }

                    Behavior on width {
                        SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.25 }
                    }
                }

                Row {
                    id: modeRow

                    spacing: 4

                    Repeater {
                        model: root.host.modes

                        delegate: Item {
                            id: segment

                            required property var modelData
                            readonly property bool active: root.tab === modelData.id
                            readonly property color ink: active ? Theme.onAccent : segMouse.containsMouse ? Theme.fg : Theme.fgDim

                            width: active ? modes.activeWidth : 44
                            height: 44

                            Behavior on width {
                                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutQuint }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 8

                                Sym {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: segment.modelData.glyph
                                    font.pixelSize: 22
                                    color: segment.ink
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: segment.active
                                    text: segment.modelData.label
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                    color: segment.ink
                                }
                            }

                            MouseArea {
                                id: segMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.host.setMode(segment.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // cast by the sheet's bottom only, so it spills below the glass instead of darkening it
    RectangularShadow {
        x: sheet.x
        y: sheet.y + Math.max(0, sheet.height - 2 * root.m.radius)
        width: sheet.width
        height: Math.min(sheet.height, 2 * root.m.radius)
        visible: sheet.visible
        radius: root.m.radius
        offset.y: 40
        blur: 90
        spread: -30
        color: root.shadow
    }

    Rectangle {
        id: sheet

        x: capsule.x + root.m.inset
        y: root.sheetTop
        width: root.sheetWidth
        // unrolls downward from under the capsule
        height: Math.round((20 + root.bodyHeight + footer.height) * root.reveal)
        visible: height > 0
        radius: root.m.radius
        color: root.glass
        clip: true

        Rim {
            border.color: Qt.alpha(Base16.base05, 0.3)
        }

        // swallows clicks on the sheet, so only the space around it closes
        MouseArea {
            anchors.fill: parent
            containmentMask: RoundMask { shape: sheet }
        }

        Item {
            id: body

            x: 10
            y: 10
            width: parent.width - 20
            height: root.bodyHeight

            ListView {
                id: list

                anchors.fill: parent
                visible: root.listMode
                currentIndex: root.listMode ? root.host.current : -1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 140
                highlightMoveVelocity: -1
                highlightResizeDuration: 140
                highlightResizeVelocity: -1
                model: ScriptModel {
                    values: root.listMode ? root.items : []
                    objectProp: "key"
                }

                highlight: Rectangle {
                    color: root.accent
                    radius: Math.min(height / 2, root.m.radius)
                }

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool selected: ListView.isCurrentItem
                    readonly property bool image: root.isImage(modelData)
                    readonly property bool isClip: modelData.kind === "clip"
                    readonly property string type: isClip ? root.clipType(modelData) : ""
                    readonly property bool mono: type === "term" || type === "code" || type === "color"
                    readonly property color ink: selected ? Theme.onAccent : Theme.fg
                    readonly property string matchColor: selected ? Theme.onAccent : Theme.matchOnDark

                    width: ListView.view.width
                    height: root.itemHeight(modelData, selected)
                    Component.onCompleted: {
                        if (image) root.host.sources.decode(modelData);
                        if (root.staggering) cascade.start();
                    }

                    Behavior on height {
                        NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
                    }

                    SequentialAnimation on opacity {
                        id: cascade

                        running: false

                        NumberAnimation { from: 0; to: 0; duration: Math.max(0, Math.min(row.index, 10)) * 15 }
                        NumberAnimation { from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: row.image && row.selected ? 16 : 14
                            rightMargin: row.image && row.selected ? 22 : 12
                        }
                        spacing: row.image && row.selected ? 26 : 18

                        IconImage {
                            visible: !row.isClip
                            Layout.preferredWidth: root.m.icon
                            Layout.preferredHeight: root.m.icon
                            implicitSize: root.m.icon
                            source: row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                        }

                        Rectangle {
                            visible: row.isClip && !row.image
                            Layout.preferredWidth: root.m.icon
                            Layout.preferredHeight: root.m.icon
                            radius: width / 2
                            color: row.selected ? Qt.alpha(Theme.onAccent, 0.14) : Qt.alpha(Base16.base05, 0.08)

                            Sym {
                                anchors.centerIn: parent
                                text: root.clipGlyphs[row.type] ?? ""
                                font.pixelSize: Math.round(19 * root.k)
                                color: row.selected ? Theme.onAccent : Base16.subtext0
                            }
                        }

                        Rectangle {
                            visible: row.type === "color"
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            radius: 11
                            color: row.type === "color" ? row.modelData.title.trim() : "transparent"
                            border.width: 2
                            border.color: Qt.alpha(row.selected ? Theme.onAccent : Base16.base05, 0.25)
                        }

                        ClippingRectangle {
                            property real w: Math.round((row.selected ? 320 : 112) * root.k)
                            property real h: Math.round((row.selected ? 180 : 63) * root.k)

                            visible: row.image
                            Layout.preferredWidth: w
                            Layout.preferredHeight: h
                            Layout.leftMargin: -2
                            radius: row.selected ? 22 : 12
                            color: Qt.alpha(Base16.base05, 0.08)

                            Behavior on w {
                                NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
                            }

                            Behavior on h {
                                NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
                            }

                            Image {
                                anchors.fill: parent
                                source: row.image ? root.host.sources.clipImages[row.modelData.key] ?? "" : ""
                                sourceSize.width: 640
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        Label {
                            visible: !row.image
                            Layout.fillWidth: row.isClip
                            Layout.maximumWidth: row.isClip ? Infinity : row.width * 0.55
                            text: root.marked(row.modelData.title, row.matchColor)
                            textFormat: Text.StyledText
                            elide: Text.ElideRight
                            font.family: row.mono ? Theme.fontFamily : root.sans
                            font.pixelSize: row.mono ? Math.round(root.m.name * 0.86) : root.m.name
                            font.weight: row.selected && !row.isClip ? Font.DemiBold : Font.Normal
                            color: row.ink
                        }

                        ColumnLayout {
                            visible: row.image
                            Layout.fillWidth: true
                            spacing: row.selected ? 10 : 6

                            Label {
                                Layout.fillWidth: true
                                text: "Image"
                                font.pixelSize: row.selected ? Math.round(root.m.name * 1.15) : root.m.name
                                font.weight: row.selected ? Font.DemiBold : Font.Normal
                                color: row.ink
                            }

                            Label {
                                Layout.fillWidth: true
                                text: root.imageMeta(row.modelData)
                                font.pixelSize: root.m.detail
                                color: row.selected ? Qt.alpha(Theme.onAccent, 0.75) : Theme.fgDim
                            }
                        }

                        Label {
                            visible: !row.isClip
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: root.marked(row.modelData.detail ?? "", row.matchColor)
                            textFormat: Text.StyledText
                            elide: Text.ElideRight
                            font.pixelSize: root.m.detail
                            color: row.selected ? Qt.alpha(Theme.onAccent, 0.72) : Theme.fgDim
                        }

                        ActionChip {
                            visible: row.selected
                            label: root.actions[row.modelData.kind] ?? "Open"
                            textSize: root.m.mono
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: root.host.select(row.index)
                        onClicked: root.host.run(row.modelData)
                    }
                }
            }

            GridView {
                id: grid

                anchors {
                    fill: parent
                    topMargin: 8
                    bottomMargin: 2
                    leftMargin: 4
                    rightMargin: 4
                }
                visible: root.tab === "emoji"
                cellWidth: root.cellWidth
                cellHeight: root.cellHeight
                currentIndex: root.tab === "emoji" ? root.host.current : -1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 140
                model: ScriptModel {
                    values: root.tab === "emoji" ? root.items : []
                    objectProp: "key"
                }

                highlight: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: root.discSize + 10
                        height: width
                        radius: width / 2
                        color: Qt.alpha(root.accent, 0.25)
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: root.discSize
                        height: width
                        radius: width / 2
                        color: root.accent
                    }
                }

                delegate: Item {
                    id: tile

                    required property var modelData
                    required property int index

                    width: grid.cellWidth
                    height: grid.cellHeight
                    Component.onCompleted: if (root.staggering) cascade.start()

                    SequentialAnimation on opacity {
                        id: cascade

                        running: false

                        NumberAnimation { from: 0; to: 0; duration: Math.max(0, Math.min(tile.index, 30)) * 6 }
                        NumberAnimation { from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: tile.modelData.glyph
                        font.family: "Noto Color Emoji"
                        font.pixelSize: Math.round(root.discSize * 0.52)
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: root.host.select(tile.index)
                        onClicked: root.host.run(tile.modelData)
                    }
                }
            }

            Item {
                anchors.fill: parent
                visible: root.tab === "calc" && root.host.sources.calcResult !== ""

                Column {
                    x: root.heroX
                    y: 22
                    width: parent.width - root.heroX - 30
                    spacing: 18

                    Text {
                        width: parent.width
                        height: root.heroSize
                        text: root.host.sources.calcResult
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: root.sans
                        font.pixelSize: root.heroSize
                        font.weight: Font.ExtraLight
                        font.letterSpacing: -root.heroSize * 0.03
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 28
                        verticalAlignment: Text.AlignVCenter
                    }

                    Row {
                        spacing: 14

                        ActionChip {
                            anchors.verticalCenter: parent.verticalCenter
                            onPill: false
                            label: "Copy"
                            textSize: root.m.mono
                            onClicked: root.host.run(root.host.currentItem)
                        }

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "to the clipboard"
                            font.pixelSize: root.m.detail
                            color: Theme.fgDim
                        }

                        Repeater {
                            model: root.alternatives(root.host.sources.calcResult)

                            delegate: Rectangle {
                                id: alt

                                required property string modelData

                                anchors.verticalCenter: parent.verticalCenter
                                width: altText.implicitWidth + 28
                                height: 36
                                radius: 16
                                color: Qt.alpha(Base16.base05, altMouse.containsMouse ? 0.14 : 0.07)

                                Mono {
                                    id: altText

                                    anchors.centerIn: parent
                                    text: alt.modelData
                                    font.pixelSize: root.m.mono
                                    color: Theme.fgDim
                                }

                                MouseArea {
                                    id: altMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Quickshell.execDetached([Tools.copy, alt.modelData]);
                                        root.host.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: root.tab === "calc" ? root.host.sources.calcResult === "" : root.items.length === 0
                text: root.emptyLine
                font.pixelSize: root.m.detail + 2
                color: Theme.fgDim
            }
        }

        // the shelf: a footer that moves with the sheet's bottom
        Item {
            id: footer

            y: 10 + root.bodyHeight
            width: parent.width
            height: root.footerShown ? root.footerFull : 0
            visible: height > 0

            Behavior on height {
                NumberAnimation { duration: 180; easing.type: Easing.OutQuint }
            }

            Rectangle {
                x: 10
                y: 8
                width: parent.width - 20
                height: 1
                color: Qt.alpha(Base16.base05, 0.1)
            }

            Item {
                id: shelf

                x: 20
                y: 23
                width: parent.width - 40
                height: root.footerFull - 29

                // the footer's contents cross-fade per mode
                NumberAnimation on opacity {
                    id: footerFade

                    running: false
                    from: 0
                    to: 1
                    duration: 160
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.tab === "apps" || root.tab === "windows"
                    spacing: 12

                    Repeater {
                        model: root.tab === "apps" || root.tab === "windows" ? root.shelf.slice(0, root.m.chips) : []

                        delegate: Disc {
                            required property var modelData
                            readonly property var windows: root.windowsOf(modelData)
                            readonly property bool filtering: root.host.sources.windowFilter !== ""

                            size: root.m.chip
                            icon: modelData.icon ?? ""
                            count: modelData.kind === "appfilter" ? (modelData.count > 1 ? modelData.count : 0) : (windows.length > 1 ? windows.length : 0)
                            running: windows.length > 0
                            active: modelData.active === true
                            dimmed: filtering && !active
                            onClicked: root.host.pick(modelData, windows[0] ?? null)
                        }
                    }
                }

                // teaches the sigils
                Row {
                    anchors {
                        right: parent.right
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.tab === "apps"
                    spacing: 22

                    Repeater {
                        model: [["@", "windows"], ["#", "clipboard"], [":", "emoji"], ["=", "calc"]]

                        delegate: Row {
                            required property var modelData

                            spacing: 7

                            Mono {
                                anchors.baseline: word.baseline
                                text: parent.modelData[0]
                                font.pixelSize: 17
                                font.weight: Font.Bold
                                color: root.accent
                            }

                            Label {
                                id: word

                                text: parent.modelData[1]
                                font.pixelSize: 15
                                color: Theme.fgDim
                            }
                        }
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.tab === "clipboard"
                    spacing: 8

                    Repeater {
                        model: root.tab === "clipboard" ? root.shelf : []

                        delegate: Rectangle {
                            id: filter

                            required property var modelData
                            required property int index
                            readonly property int split: modelData.title.lastIndexOf(" ")
                            readonly property color ink: modelData.active ? Base16.base00 : Theme.fg

                            width: filterRow.implicitWidth + 32
                            height: 44
                            radius: 22
                            color: modelData.active ? Base16.base05 : Qt.alpha(Base16.base02, filterMouse.containsMouse ? 1 : 0.7)
                            border.width: modelData.active ? 0 : 1
                            border.color: Qt.alpha(Base16.base05, 0.08)

                            Row {
                                id: filterRow

                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 9

                                Sym {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.clipGlyphs[filter.modelData.key] ?? ""
                                    font.pixelSize: 18
                                    color: filter.modelData.active ? Qt.alpha(Base16.base00, 0.75) : Base16.subtext0
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: filter.modelData.title.slice(0, filter.split)
                                    font.pixelSize: 16
                                    font.weight: Font.Medium
                                    color: filter.ink
                                }

                                Mono {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: filter.modelData.title.slice(filter.split + 1)
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: filter.modelData.active ? Qt.alpha(Base16.base00, 0.75) : Theme.fgDim
                                }
                            }

                            MouseArea {
                                id: filterMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.host.pick(filter.modelData, null)
                            }
                        }
                    }
                }

                Mono {
                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.tab === "clipboard" || root.tab === "windows"
                    text: root.tab === "windows" ? `<b><font color="${Theme.fg}">Click</font></b>&nbsp;an app to filter`
                        : `<b><font color="${Theme.fg}">Alt 1–${root.host.sources.clipFilters.length}</font></b>&nbsp;filter`
                            + (root.canForget ? `&nbsp;&nbsp;&nbsp;<b><font color="${Theme.fg}">Del</font></b>&nbsp;forget` : "")
                    textFormat: Text.StyledText
                    font.pixelSize: root.m.mono
                    color: Theme.fgDim
                }

                Row {
                    readonly property var item: root.host.currentItem?.kind === "emoji" ? root.host.currentItem : null

                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.tab === "emoji" && item !== null
                    spacing: 16

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.item?.glyph ?? ""
                        font.family: "Noto Color Emoji"
                        font.pixelSize: 44
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Label {
                            width: Math.min(implicitWidth, root.sheetWidth * 0.3)
                            text: parent.parent.item?.title ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: root.m.name
                            font.weight: Font.Medium
                        }

                        Mono {
                            width: Math.min(implicitWidth, root.sheetWidth * 0.3)
                            visible: text !== ""
                            text: parent.parent.item?.detail ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: root.m.mono
                            color: Theme.fgDim
                        }
                    }

                    ActionChip {
                        anchors.verticalCenter: parent.verticalCenter
                        onPill: false
                        label: "Copy"
                        textSize: root.m.mono
                        onClicked: root.host.run(root.host.currentItem)
                    }
                }

                Row {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.tab === "emoji"
                    spacing: 12

                    Repeater {
                        model: root.tab === "emoji" ? root.shelf.slice(0, 6) : []

                        delegate: Disc {
                            required property var modelData

                            size: root.m.chip
                            emoji: modelData.glyph
                            count: modelData.usage
                            onClicked: root.host.pick(modelData, null)
                        }
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.tab === "calc"
                    spacing: 10

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignHCenter
                        text: "\u{F02DA}"
                        font.pixelSize: 22
                        color: Theme.fgDim
                    }

                    Repeater {
                        model: root.tab === "calc" ? root.shelf : []

                        delegate: Rectangle {
                            id: pill

                            required property var modelData
                            readonly property int split: modelData.title.lastIndexOf(" = ")

                            anchors.verticalCenter: parent.verticalCenter
                            width: pillRow.implicitWidth + 36
                            height: 52
                            radius: 26
                            color: Qt.alpha(Base16.base02, pillMouse.containsMouse ? 1 : 0.7)
                            border.width: 1
                            border.color: Qt.alpha(Base16.base05, 0.08)

                            Row {
                                id: pillRow

                                anchors.centerIn: parent
                                spacing: 12

                                Mono {
                                    anchors.baseline: result.baseline
                                    text: pill.modelData.expression.length > 18 ? `${pill.modelData.expression.slice(0, 17)}…` : pill.modelData.expression
                                    font.pixelSize: root.m.mono
                                    color: Theme.fgDim
                                }

                                Mono {
                                    id: result

                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pill.modelData.title.slice(pill.split + 3)
                                    font.pixelSize: root.m.mono + 2
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                id: pillMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.host.pick(pill.modelData, null)
                            }
                        }
                    }
                }
            }
        }
    }
}
