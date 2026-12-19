import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme
import qs.launcher
import "../Match.js" as Match
import "sidecar/crop.js" as Crop

// The Chamfer bar's clock drops a copy of itself: the trapezoid falls below the bar and widens into the search,
// mode keys and the shelf step into it from the sides as the music and the bell do on the bar, and a bus wire runs
// down from its foot with every result tapped onto it. The selection lights the bus down to its row.
Item {
    id: root

    required property var host
    readonly property var screen: host.screen
    readonly property int closeDuration: 300
    readonly property Region blurRegion: null

    // the bar's measures, so the copy starts exactly on top of the clock
    readonly property bool compact: (screen?.width ?? 1920) - 2 * Theme.railMarginSide < 3000
    readonly property real k: compact ? 0.9 : 1
    readonly property real tall: 46
    readonly property real cut: 13
    readonly property real nick: 4
    readonly property real stepAt: 10
    readonly property real stepRun: 26
    readonly property real seam: 8
    readonly property real clockWidth: 252
    readonly property real clockTop: Theme.railMarginTop / k

    readonly property real railY: clockTop + tall + 26
    readonly property real railHeight: 52
    readonly property real queryWidth: compact ? 640 : 820
    readonly property real flankWidth: compact ? 550 : 620
    readonly property real rowHeight: 46
    readonly property real rowGap: 10
    readonly property real tap: 30
    readonly property int maxRows: compact ? 8 : 9

    readonly property color strong: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Base16.subtext0
    readonly property color dim: Theme.fgDim
    readonly property color line: Theme.light ? Base16.overlay0 : Base16.base04
    readonly property color hairline: Qt.alpha(line, Theme.light ? 1 : 0.8)
    readonly property color accent: Theme.accClock
    readonly property color plateFill: Qt.alpha(Base16.base01, 0.96)
    readonly property color clockFill: Qt.alpha(Base16.base02, 0.97)
    readonly property color seatFill: Theme.light ? Base16.base00 : Qt.alpha(Base16.base00, 0.7)
    // the rows sit raised on the back plate, a step lighter than it
    readonly property color slotFill: Theme.light ? Qt.alpha(Base16.base00, 0.92) : Qt.alpha(Base16.base00, 0.85)
    readonly property color slotStroke: Qt.alpha(line, Theme.light ? 0.55 : 0.4)
    // the rows end this far inside the back plate's right edge
    readonly property real rowInset: 22
    readonly property color shade: Theme.light ? Qt.alpha(Base16.base05, 0.42) : Qt.alpha(Theme.crust, 0.6)

    readonly property string mode: host.tabMode
    readonly property var items: host.sources.items
    readonly property var modeTint: ({
        apps: Theme.accPower,
        windows: Theme.accWindow,
        clipboard: Theme.accVolume,
        emoji: Theme.accTemp,
        calc: Theme.accCpu
    })

    readonly property var cur: host.currentItem
    readonly property string curType: typeOf(cur)
    readonly property string clipText: cur?.kind === "clip" ? host.sources.clipTexts[cur.key] ?? cur.title : ""
    // apps get their plate once the selection has rested; after that it follows the selection until the query changes
    property bool appRest: false
    // what the detail plate shows; empty keeps the launcher compact
    readonly property string plateKind: {
        if (!cur) return "";
        switch (cur.kind) {
        case "app": return appRest ? "app" : "";
        case "window": return "window";
        case "emoji": return "emoji";
        case "clip":
            if (curType === "image") return "image";
            return clipText.includes("\n") || clipText.length > 90 ? "text" : "";
        }
        return "";
    }
    // no plate until the first key, so the launcher opens compact
    property bool acted: false
    // the selected row can be wheeled out of the list, and the plate's wire would then point past it
    readonly property bool curInView: {
        const item = results.currentItem;
        return !!item && item.y >= results.contentY - 1 && item.y + rowHeight <= results.contentY + results.height + 1;
    }
    readonly property bool plateShown: acted && plateKind !== "" && bus >= 1 && curInView && !host.closing

    // 0 is the clock on the bar, 1 the open launcher; the parts follow in turn
    property real unfold: 0
    // a new mode drops its rows down the bus again
    property real rerun: 1
    readonly property real drop: ease(span(0, 0.4))
    readonly property real flanks: ease(span(0.3, 0.65))
    readonly property real bus: Math.min(span(0.45, 1), rerun)

    function span(from, to) {
        return Math.max(0, Math.min(1, (unfold - from) / (to - from)));
    }

    function ease(t) {
        return 1 - Math.pow(1 - t, 3);
    }

    function lerp(a, b, t) {
        return a + (b - a) * t;
    }

    function setQuery(text) {
        search.text = text;
        search.forceActiveFocus();
    }

    function typeOf(item) {
        if (!item) return "";
        if (item.kind !== "clip") return item.kind;
        const kind = Match.clipKind(item);
        if (kind === "images") return "image";
        if (kind === "links") return "link";
        if (/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(item.title.trim())) return "color";
        return /[{}();=|$<>\\#]|\s--?\w/.test(item.title) ? "code" : "text";
    }

    function clipGlyph(type) {
        return { image: "\u{F02E9}", link: "\u{F0339}", code: "\u{F0169}", text: "\u{F09A8}" }[type] ?? "\u{F0147}";
    }

    function windowOf(item) {
        if (item.kind !== "app") return null;
        return ToplevelManager.toplevels.values.find(t => t.appId === item.entry.id || DesktopEntries.heuristicLookup(t.appId)?.id === item.entry.id) ?? null;
    }

    Component.onCompleted: {
        search.forceActiveFocus();
        unfold = 1;
    }

    Connections {
        target: root.host

        // opening again while closing keeps the window, so the parts unfold back
        function onClosingChanged() {
            unfoldAnim.duration = root.host.closing ? root.closeDuration : 900;
            unfoldAnim.easing.type = root.host.closing ? Easing.InQuad : Easing.Linear;
            root.unfold = root.host.closing ? 0 : 1;
        }
    }

    onModeChanged: {
        appRest = false;
        rerun = 0;
        rerunAnim.restart();
    }

    Connections {
        target: root.host

        function onCurrentChanged() {
            if (!root.appRest) rest.restart();
        }

        function onQueryChanged() {
            root.appRest = false;
            rest.restart();
        }
    }

    // an animation rather than a Timer, so it runs on the frame clock like everything else
    SequentialAnimation {
        id: rest

        PauseAnimation { duration: 400 }
        ScriptAction { script: root.appRest = true }
    }

    NumberAnimation {
        id: rerunAnim

        target: root
        property: "rerun"
        to: 1
        duration: 520
    }

    Behavior on unfold {
        NumberAnimation {
            id: unfoldAnim

            duration: 900
        }
    }

    // the bar's plate outline: cut corners, or a step where it meets a neighbour
    component Outline: Shape {
        id: outline

        property string leftEnd: "cut"
        property string rightEnd: "cut"
        property bool mirrored: false
        property real deep: root.cut
        property real light: root.nick
        property color fill: root.plateFill
        property color stroke: root.hairline
        property real strokeWidth: 1
        property bool dashed: false
        readonly property real tl: mirrored ? deep : light
        readonly property real tr: mirrored ? light : deep
        readonly property real br: mirrored ? deep : light
        readonly property real bl: mirrored ? light : deep
        readonly property string path: {
            const w = width, h = height, e = strokeWidth / 2, a = root.stepAt, s = root.stepRun;
            let p = leftEnd === "over" ? `M${e - a} ${e}` : leftEnd === "under" ? `M${s + a} ${e}` : `M${tl} ${e}`;
            p += rightEnd === "over" ? ` H${w - e + a} L${w - s} ${a + s} V${h - e}`
                : rightEnd === "under" ? ` H${w - s - a} L${w - e} ${a + s} V${h - e}`
                : ` H${w - tr} L${w - e} ${tr} V${h - br} L${w - br} ${h - e}`;
            p += leftEnd === "over" ? ` H${s} V${a + s} Z`
                : leftEnd === "under" ? ` H${e} V${a + s} Z`
                : ` H${bl} L${e} ${h - bl} V${tl} Z`;
            return p;
        }

        function slope(right) {
            const w = width, h = height, a = root.stepAt, s = root.stepRun;
            const kind = right ? rightEnd : leftEnd;
            if (right)
                return kind === "over" ? [w + a, 0, w - s, a + s] : kind === "under" ? [w - s - a, 0, w, a + s] : mirrored ? [w, h - br, w - br, h] : [w - tr, 0, w, tr];
            return kind === "over" ? [-a, 0, s, a + s] : kind === "under" ? [s + a, 0, 0, a + s] : mirrored ? [tl, 0, 0, tl] : [0, h - bl, bl, h];
        }

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: outline.fill
            strokeColor: outline.stroke
            strokeWidth: outline.strokeWidth
            strokeStyle: outline.dashed ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [2.5, 2]
            joinStyle: ShapePath.MiterJoin

            PathSvg { path: outline.path }
        }
    }

    // the slanted ends of an outline, lit a little way in
    component Edges: Shape {
        id: edges

        required property Item shape
        property bool lit: false

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.alpha(root.accent, edges.lit ? 1 : 0.75)
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap

            PathSvg {
                path: {
                    const o = 3.5, t = 2;
                    let p = "";
                    for (const right of [false, true]) {
                        const [x1, y1, x2, y2] = edges.shape.slope(right);
                        const dx = Math.sign(x2 - x1), nx = right ? -1 : 1, ny = -nx * dx;
                        p += `M${x1 + o * nx + t * dx} ${y1 + o * ny + t} L${x2 + o * nx - t * dx} ${y2 + o * ny - t} `;
                    }
                    return p;
                }
            }
        }
    }

    component Shadow: Outline {
        fill: root.shade
        stroke: "transparent"
        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 12
            blur: 0.8
        }
    }

    // corner brackets bent round the deep cuts, top right and bottom left
    component Brackets: Shape {
        id: brackets

        property real deep: 9
        property real arm: 8
        property color color: root.accent
        property bool shown: false

        opacity: shown ? 1 : 0
        scale: shown ? 1 : 1.12
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        ShapePath {
            strokeColor: brackets.color
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin

            PathSvg {
                path: {
                    const w = brackets.width, h = brackets.height, d = brackets.deep, a = brackets.arm;
                    return `M${w - d - a} 1 H${w - d} L${w - 1} ${d} V${d + a} M${d + a} ${h - 1} H${d} L1 ${h - d} V${h - d - a}`;
                }
            }
        }
    }

    // a small cut-corner label
    component Tag: Item {
        id: tag

        property alias text: label.text
        property color ink: root.soft
        property color fill: root.seatFill
        property alias font: label.font

        implicitWidth: label.implicitWidth + 18
        implicitHeight: 24

        Outline {
            anchors.fill: parent
            deep: 6
            light: 2
            fill: tag.fill
            stroke: root.hairline
        }

        Text {
            id: label

            anchors.centerIn: parent
            color: tag.ink
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: 560
        }
    }

    // a fact as label and value, for the window plate
    component Fact: Row {
        property string label: ""
        property string value: ""

        spacing: 12
        visible: value !== ""

        Text {
            width: 96
            text: parent.label.toUpperCase()
            color: root.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: 600
            font.letterSpacing: 1.5
        }

        Text {
            text: parent.value
            color: root.strong
            font.family: Theme.fontFamily
            font.pixelSize: 14
        }
    }

    component Word: Text {
        color: root.strong
        font.family: "Archivo"
        font.pixelSize: 18
        font.weight: 600
        font.variableAxes: ({ wdth: 108 })
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    // a seat on a flank: a glyph or an icon, filled when on, bracketed on hover
    component Key: Item {
        id: key

        property bool on: false
        property real size: 38
        readonly property bool hovered: mouse.containsMouse

        signal clicked

        implicitWidth: size
        implicitHeight: size

        Outline {
            anchors.fill: parent
            deep: 8
            light: 3
            fill: key.on ? root.accent : "transparent"
            stroke: key.on ? root.accent : "transparent"
        }

        Brackets {
            anchors.fill: parent
            deep: 8
            arm: 6
            shown: key.hovered && !key.on
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            onClicked: key.clicked()
        }
    }

    Item {
        id: stage

        readonly property real mid: Math.round(width / 2)
        readonly property real queryX: mid - root.queryWidth / 2
        readonly property real busX: queryX + 44
        readonly property real listY: root.railY + root.railHeight + 18
        readonly property real listHeight: root.maxRows * (root.rowHeight + root.rowGap) - root.rowGap

        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

        // the two wires the search hangs from, stretching as it falls
        Shape {
            id: hangers

            readonly property real from: root.clockTop + root.tall
            readonly property real to: query.y + 1
            readonly property real reach: root.clockWidth / 2 - 30

            visible: to - from > 6
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.line
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg {
                    path: [-1, 1].map(s => `M${stage.mid + s * hangers.reach} ${hangers.from} V${hangers.to}`).join(" ")
                }
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: root.line

                PathSvg {
                    path: [-1, 1].map(s => `M${stage.mid + s * hangers.reach - 4} ${hangers.from} h8 v5 h-8 Z M${stage.mid + s * hangers.reach - 4} ${hangers.to - 5} h8 v5 h-8 Z`).join(" ")
                }
            }
        }

        // the back plate the bus and the rows hang on, so nothing behind the launcher reads between them
        Item {
            id: backPlate

            readonly property int rows: Math.max(1, Math.min(results.count, root.maxRows))
            readonly property real full: stage.listY - y + rows * (root.rowHeight + root.rowGap) - root.rowGap + 14
            property real target: full

            Behavior on target {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            x: stage.queryX + 6
            // tucked under the search, so no seam shows between them
            y: root.railY + root.railHeight - 1
            width: root.queryWidth - 12
            height: target * root.ease(root.span(0.4, 0.8))
            visible: height > 2 * root.cut + 2

            Shadow {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: -4
            }

            Outline {
                id: backShape

                anchors.fill: parent
            }

            Edges {
                anchors.fill: parent
                shape: backShape
            }

            MouseArea {
                anchors.fill: parent
            }
        }

        // the bus: the whole run in the wire colour, lit from the top down to the selected row
        Shape {
            id: busWire

            readonly property real from: root.railY + root.railHeight
            // the tap of the last row that is whole on screen
            readonly property real end: {
                const bottom = results.contentY + results.height;
                let index = results.indexAt(20, Math.min(bottom, results.contentHeight) - 1);
                let item = results.itemAtIndex(index);
                if (item && item.y + item.height - root.rowGap > bottom + 1) item = results.itemAtIndex(index - 1);
                return stage.listY + (item ? item.y - results.contentY + root.rowHeight / 2 : 0);
            }
            readonly property real full: results.count > 0 ? end - from : 0
            readonly property real reach: full * root.bus
            readonly property real litTo: {
                const item = results.currentItem;
                if (!item) return 0;
                return Math.max(0, Math.min(reach, stage.listY + item.y - results.contentY + root.rowHeight / 2 - from));
            }
            readonly property bool more: results.contentHeight - results.contentY > results.height + 1

            visible: reach > 0
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.line
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg { path: `M${stage.busX} ${busWire.from} V${busWire.from + busWire.reach}` }
            }

            ShapePath {
                strokeColor: root.line
                strokeWidth: 2
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2, 2]
                capStyle: ShapePath.FlatCap

                PathSvg { path: busWire.more && root.bus >= 1 ? `M${stage.busX} ${busWire.end} V${stage.listY + results.height + 14}` : "M0 0" }
            }

            ShapePath {
                strokeColor: root.accent
                strokeWidth: 2.5
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap

                PathSvg { path: `M${stage.busX} ${busWire.from} V${busWire.from + busWire.lit}` }
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: root.line

                PathSvg { path: `M${stage.busX - 4} ${busWire.from} h8 v5 h-8 Z` }
            }

            property real lit: litTo

            Behavior on lit {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
        }

        ListView {
            id: results

            // the rows' reveal, in the list's own coordinates
            readonly property real reach: busWire.reach - (stage.listY - busWire.from)

            x: stage.busX - 6
            y: stage.listY
            width: stage.queryX + root.queryWidth - x
            height: stage.listHeight
            spacing: 0
            currentIndex: root.host.current
            boundsBehavior: Flickable.StopAtBounds
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 0
            // each row carries its gap below it, which may hang past the list's bottom
            preferredHighlightEnd: height + root.rowGap
            highlightMoveDuration: Theme.animFast
            model: ScriptModel {
                values: root.items
                objectProp: "key"
            }

            onCurrentItemChanged: if (root.host.currentItem?.kind === "clip") root.host.sources.decode(root.host.currentItem)

            delegate: Item {
                id: row

                required property var modelData
                required property int index
                readonly property bool sel: ListView.isCurrentItem
                readonly property string type: root.typeOf(modelData)
                readonly property string image: type === "image" ? (root.host.sources.clipImages[modelData.key] ?? "") : ""
                // whole once the bus has reached its tap
                readonly property real reveal: Math.max(0, Math.min(1, (results.reach - (y - results.contentY) - root.rowHeight / 2) / 30 + 1))
                readonly property string typed: modelData.fields ? root.host.sources.query : ""

                width: ListView.view.width
                height: root.rowHeight + root.rowGap
                // only whole rows show, so none is cut flat across its cuts
                readonly property bool whole: y >= results.contentY - 1 && y + height - root.rowGap <= results.contentY + results.height + 1
                opacity: whole ? reveal : 0

                Component.onCompleted: if (type === "image") root.host.sources.decode(modelData)

                Item {
                    anchors.fill: parent
                    transform: Translate { x: (1 - row.reveal) * -28 }

                    Shape {
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: row.sel ? root.accent : root.line
                            strokeWidth: row.sel ? 2.5 : 2
                            fillColor: "transparent"
                            capStyle: ShapePath.FlatCap

                            PathSvg { path: `M6 ${root.rowHeight / 2} H${root.tap}` }
                        }

                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: row.sel ? root.accent : root.line

                            PathSvg { path: `M2 ${root.rowHeight / 2 - 4} h8 v8 h-8 Z M${root.tap - 5} ${root.rowHeight / 2 - 4} h5 v8 h-5 Z` }
                        }
                    }

                    Outline {
                        id: plate

                        x: root.tap
                        width: parent.width - root.tap - root.rowInset
                        height: root.rowHeight
                        deep: 11
                        light: 3
                        fill: row.sel ? Qt.tint(root.slotFill, Qt.alpha(root.accent, Theme.light ? 0.16 : 0.14)) : root.slotFill
                        stroke: row.sel ? root.accent : root.slotStroke
                    }

                    Edges {
                        anchors.fill: plate
                        shape: plate
                        visible: row.sel
                        lit: true
                    }

                    // hugging the cuts, so the bottom arm stays clear of the tap's pin
                    Brackets {
                        x: plate.x - 3
                        y: -3
                        width: plate.width + 6
                        height: plate.height + 6
                        deep: 11
                        arm: 5
                        shown: row.sel
                    }

                    Item {
                        id: seat

                        x: plate.x + 14
                        y: (root.rowHeight - 30) / 2
                        width: 30
                        height: 30

                        Outline {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            visible: row.type === "color"
                            deep: 6
                            light: 2
                            fill: visible ? row.modelData.title.trim() : "transparent"
                            stroke: root.hairline
                        }

                        IconImage {
                            anchors.fill: parent
                            visible: !row.modelData.glyph
                            source: visible && row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !!row.modelData.glyph && row.type !== "color"
                            text: row.modelData.kind === "clip" ? root.clipGlyph(row.type) : row.modelData.glyph ?? ""
                            font.family: row.modelData.kind === "emoji" ? "Noto Color Emoji" : Theme.iconFamily
                            font.pixelSize: row.modelData.kind === "emoji" ? 24 : 20
                            color: row.modelData.kind === "clip" ? root.modeTint.clipboard : row.modelData.kind === "calc" ? root.modeTint.calc : root.soft
                        }
                    }

                    Word {
                        id: title

                        anchors.left: seat.right
                        anchors.leftMargin: 14
                        y: 0
                        height: root.rowHeight
                        width: Math.min(implicitWidth, plate.width - 80 - (detail.text ? Math.min(detail.implicitWidth, plate.width * 0.32) + 24 : 0) - (thumb.visible ? thumb.width + 16 : 0))
                        text: row.type === "image" ? "Image" : Match.highlight(row.modelData.title, row.typed, Theme.matchOnDark)
                        textFormat: Text.StyledText
                        readonly property bool mono: (row.modelData.kind === "clip" && row.type !== "image") || row.modelData.kind === "calc"
                        font.family: mono ? Theme.fontFamily : "Archivo"
                        font.pixelSize: row.modelData.kind === "calc" ? 22 : mono ? 15 : 18
                        font.weight: row.modelData.kind === "calc" ? 700 : row.sel ? 640 : 540
                        color: row.sel ? root.strong : Theme.fg
                    }

                    Word {
                        id: detail

                        readonly property var info: row.type === "image" ? row.modelData.title.match(/binary data (\S+ \S+) (\w+) (\d+)x(\d+)/) : null

                        anchors.right: plate.right
                        anchors.rightMargin: 22
                        y: 0
                        height: root.rowHeight
                        width: Math.min(implicitWidth, plate.width * 0.32)
                        horizontalAlignment: Text.AlignRight
                        text: info ? `${info[2].toUpperCase()}  ${info[3]} × ${info[4]}  ${info[1]}` : Match.highlight(row.modelData.detail ?? "", row.typed, Theme.matchOnDark)
                        textFormat: Text.StyledText
                        font.pixelSize: 14
                        font.weight: 450
                        color: root.soft
                    }

                    Image {
                        id: thumb

                        anchors.right: detail.left
                        anchors.rightMargin: 16
                        y: 7
                        width: 56
                        height: root.rowHeight - 14
                        visible: row.type === "image" && status === Image.Ready
                        source: row.image
                        sourceSize.height: 64
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    MouseArea {
                        x: plate.x
                        width: plate.width
                        height: plate.height
                        hoverEnabled: true
                        onPositionChanged: root.host.select(row.index)
                        onClicked: root.host.run(row.modelData)
                    }
                }
            }
        }

        // nothing to tap in: an unlit, dashed row hangs off the bus
        Item {
            x: stage.busX - 6
            y: stage.listY
            width: results.width
            height: root.rowHeight
            visible: results.count === 0 && root.bus > 0.4
            opacity: Math.min(1, (root.bus - 0.4) / 0.3)

            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: root.line
                    strokeWidth: 2
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap

                    PathSvg { path: `M6 -18 V${root.rowHeight / 2} H${root.tap}` }
                }
            }

            Outline {
                id: empty

                x: root.tap
                width: Math.min(parent.width - root.tap - root.rowInset, 420)
                height: root.rowHeight
                deep: 11
                light: 3
                fill: "transparent"
                dashed: true
            }

            Word {
                x: empty.x + 22
                height: root.rowHeight
                text: root.host.sources.emptyText
                color: root.dim
                font.weight: 450
            }
        }

        // the detail plate: hangs off the selected row on a short wire and slides along with the selection
        Item {
            id: detailPlate

            readonly property real rowsRight: stage.queryX + root.queryWidth - root.rowInset
            readonly property real wireTo: rowsRight + 44
            readonly property real target: {
                const item = results.currentItem;
                return item ? stage.listY + item.y - results.contentY + root.rowHeight / 2 : stage.listY + root.rowHeight / 2;
            }
            property real pin: target
            // the plate keeps its last content while it fades out
            property string kind: ""
            property var entry: null

            readonly property real pad: 22

            Behavior on pin {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            Binding {
                when: root.plateShown
                detailPlate.kind: root.plateKind
                detailPlate.entry: root.cur
                restoreMode: Binding.RestoreNone
            }

            x: wireTo
            y: Math.max(stage.listY, Math.min(pin - 34, stage.listY + stage.listHeight - height))
            width: root.compact ? 420 : 540
            height: Math.min(stage.listHeight, body.implicitHeight + 2 * pad + 44)
            opacity: root.plateShown ? 1 : 0
            visible: opacity > 0
            transform: Translate {
                x: root.plateShown ? 0 : -24

                Behavior on x {
                    NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }

            Behavior on height {
                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
            }

            // the wire from the selected row's right end, square pins at both ends
            Shape {
                x: detailPlate.rowsRight - detailPlate.x
                y: detailPlate.pin - detailPlate.y
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: root.accent
                    strokeWidth: 2.5
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap

                    PathSvg { path: `M0 0 H${detailPlate.wireTo - detailPlate.rowsRight}` }
                }

                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.accent

                    PathSvg { path: `M0 -4 h5 v8 h-5 Z M${detailPlate.wireTo - detailPlate.rowsRight - 5} -4 h5 v8 h-5 Z` }
                }
            }

            Shadow {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: -4
            }

            Outline {
                id: detailShape

                anchors.fill: parent
                fill: root.plateFill
                stroke: root.hairline
            }

            Edges {
                anchors.fill: parent
                shape: detailShape
            }

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: body

                readonly property var e: detailPlate.entry
                readonly property string k: detailPlate.kind
                readonly property var win: k === "window" && e ? (Crop.niriWindow(e.toplevel, Niri.windows) ?? null) : null
                readonly property var space: win ? Niri.workspaces.find(w => w.id === win.workspace_id) ?? null : null

                x: detailPlate.pad
                y: detailPlate.pad
                width: detailPlate.width - 2 * detailPlate.pad
                spacing: 12
                clip: true

                Text {
                    text: ({ app: "APPLICATION", window: "WINDOW", image: "IMAGE", text: "TEXT", emoji: "EMOJI" })[body.k] ?? ""
                    color: root.modeTint[root.mode] ?? root.soft
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: 700
                    font.letterSpacing: 2
                }

                // app and window: icon, name and what it is
                Row {
                    visible: body.k === "app" || body.k === "window"
                    width: parent.width
                    spacing: 16

                    IconImage {
                        width: body.k === "app" ? 64 : 52
                        height: width
                        source: parent.visible && body.e?.icon ? Quickshell.iconPath(body.e.icon, true) : ""
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 80
                        spacing: 2

                        Word {
                            width: parent.width
                            text: body.k === "window" ? (DesktopEntries.heuristicLookup(body.e?.detail ?? "")?.name ?? body.e?.detail ?? "") : body.e?.title ?? ""
                            font.pixelSize: 24
                            font.weight: 650
                        }

                        Word {
                            width: parent.width
                            text: body.k === "window" ? body.e?.detail ?? "" : body.e?.entry?.genericName ?? ""
                            visible: text !== ""
                            font.family: body.k === "window" ? Theme.fontFamily : "Archivo"
                            font.pixelSize: 15
                            font.weight: 450
                            color: root.soft
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: body.k === "app" ? body.e?.entry?.comment ?? "" : body.k === "window" ? body.e?.title ?? "" : ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: body.k === "window" ? root.strong : Theme.fg
                    font.family: "Archivo"
                    font.pixelSize: body.k === "window" ? 18 : 16
                    font.weight: body.k === "window" ? 560 : 450
                }

                Text {
                    width: parent.width
                    visible: body.k === "app"
                    text: body.k === "app" ? body.e?.entry?.execString ?? "" : ""
                    elide: Text.ElideMiddle
                    color: root.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                Flow {
                    width: parent.width
                    visible: body.k === "app" && children.length > 1
                    spacing: 6

                    Repeater {
                        model: body.k === "app" ? (body.e?.entry?.categories ?? []).filter(c => !/^(GTK|Qt|KDE|GNOME|X-)/.test(c)).slice(0, 6) : []

                        delegate: Tag {
                            required property string modelData

                            text: modelData
                        }
                    }
                }

                Column {
                    visible: body.k === "window"
                    spacing: 6

                    Fact {
                        label: "Workspace"
                        value: body.space ? `${body.space.name ?? body.space.idx}` : ""
                    }

                    Fact {
                        label: "Output"
                        value: body.space?.output ?? (body.k === "window" ? (body.e?.toplevel?.screens ?? []).map(s => s.name).join(", ") : "")
                    }

                    Fact {
                        label: "Column"
                        value: body.win?.layout?.pos_in_scrolling_layout ? `${body.win.layout.pos_in_scrolling_layout[0]}` : body.win?.is_floating ? "floating" : ""
                    }

                    Fact {
                        label: "State"
                        value: body.k === "window" && body.e?.toplevel ? [body.e.toplevel.activated ? "focused" : "", body.e.toplevel.fullscreen ? "fullscreen" : "", body.e.toplevel.maximized ? "maximized" : "", body.e.toplevel.minimized ? "minimized" : ""].filter(Boolean).join(", ") : ""
                    }
                }

                Image {
                    id: preview

                    // the entry's title carries the size, so the box is there before the decode finishes
                    readonly property var size: (body.e?.title ?? "").match(/binary data \S+ \S+ \w+ (\d+)x(\d+)/)

                    visible: body.k === "image"
                    width: parent.width
                    height: !visible ? 0 : size ? Math.min(320, width * size[2] / Math.max(1, size[1])) : status === Image.Ready ? Math.min(320, width * implicitHeight / Math.max(1, implicitWidth)) : 0
                    source: visible ? root.host.sources.clipImages[body.e?.key] ?? "" : ""
                    sourceSize.width: 1024
                    fillMode: Image.PreserveAspectFit
                    horizontalAlignment: Image.AlignLeft
                    asynchronous: true
                }

                Text {
                    width: parent.width
                    visible: body.k === "text"
                    text: body.k === "text" ? root.host.sources.clipTexts[body.e?.key] ?? body.e?.title ?? "" : ""
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 14
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    lineHeight: 1.25
                }

                Text {
                    visible: body.k === "emoji"
                    text: body.e?.glyph ?? ""
                    font.family: "Noto Color Emoji"
                    font.pixelSize: 84
                }

                Word {
                    width: parent.width
                    visible: body.k === "emoji"
                    text: body.e?.title ?? ""
                    font.pixelSize: 24
                    font.weight: 650
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: {
                        const e = body.e;
                        if (body.k === "emoji") return [...(e?.glyph ?? "")].map(c => "U+" + c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")).join(" ");
                        if (body.k === "image") {
                            const m = (e?.title ?? "").match(/binary data (\S+ \S+) (\w+) (\d+)x(\d+)/);
                            return m ? `${m[2].toUpperCase()}  ${m[3]} × ${m[4]}  ${m[1]}` : "";
                        }
                        if (body.k === "text") {
                            const t = root.host.sources.clipTexts[e?.key] ?? e?.title ?? "";
                            const lines = t.split("\n").length;
                            return `${t.length} characters${lines > 1 ? `, ${lines} lines` : ""}`;
                        }
                        return "";
                    }
                    color: root.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                Word {
                    width: parent.width
                    visible: body.k === "emoji" && text !== ""
                    text: body.e?.detail ?? ""
                    wrapMode: Text.Wrap
                    font.pixelSize: 15
                    font.weight: 450
                    color: root.soft
                }
            }

            // the action, as a key in the plate's corner
            Key {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 14
                size: 32
                implicitWidth: action.implicitWidth + 24
                onClicked: root.host.run(detailPlate.entry)

                Outline {
                    anchors.fill: parent
                    z: -1
                    deep: 8
                    light: 3
                    fill: root.seatFill
                    stroke: root.hairline
                }

                Row {
                    id: action

                    anchors.centerIn: parent
                    spacing: 8

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0311}"
                        size: 15
                        renderType: Text.QtRendering
                        color: root.accent
                    }

                    Word {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ({ app: "Open", window: "Focus", image: "Copy", text: "Copy", emoji: "Copy" })[detailPlate.kind] ?? ""
                        font.pixelSize: 15
                        font.weight: 600
                    }
                }
            }
        }

        // the mode keys, stepping into the search from the left as the music meets the clock
        Item {
            id: modesFlank

            readonly property real home: stage.queryX + root.stepRun - root.seam - width

            x: home + (1 - root.flanks) * width * 0.5
            y: root.railY
            width: root.flankWidth
            height: root.railHeight
            opacity: root.flanks
            visible: opacity > 0

            Shadow {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: -4
                rightEnd: "over"
                mirrored: true
            }

            Outline {
                id: modesPlate

                anchors.fill: parent
                rightEnd: "over"
                mirrored: true
            }

            Edges {
                anchors.fill: parent
                shape: modesPlate
            }

            MouseArea {
                anchors.fill: parent
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: root.stepRun + 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.compact ? 2 : 6

                Repeater {
                    model: root.host.modes

                    delegate: Key {
                        id: modeKey

                        required property var modelData
                        readonly property bool active: root.mode === modelData.id

                        on: active
                        size: 40
                        implicitWidth: modeRow.implicitWidth + (root.compact ? 16 : 22)
                        onClicked: root.host.setMode(modelData.id)

                        Row {
                            id: modeRow

                            anchors.centerIn: parent
                            spacing: root.compact ? 6 : 8

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeKey.modelData.glyph
                                size: 19
                                renderType: Text.QtRendering
                                color: modeKey.active ? Theme.onAccent : root.modeTint[modeKey.modelData.id]
                            }

                            Word {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeKey.modelData.label
                                font.pixelSize: root.compact ? 15 : 16
                                font.weight: modeKey.active ? 640 : 500
                                color: modeKey.active ? Theme.onAccent : modeKey.hovered ? root.strong : root.soft
                            }
                        }
                    }
                }
            }
        }

        // the shelf, stepping in from the right as the bell does
        Item {
            id: shelfFlank

            readonly property real home: stage.queryX + root.queryWidth - root.stepRun + root.seam
            readonly property var entries: root.host.sources.shelfItems
            readonly property bool chips: entries.length > 0 && (entries[0].kind === "filter" || entries[0].kind === "calc")
            readonly property bool filtering: entries.some(item => item.active)
            x: home - (1 - root.flanks) * width * 0.5
            y: root.railY
            width: root.flankWidth
            height: root.railHeight
            opacity: root.flanks
            visible: opacity > 0

            Shadow {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: -4
                leftEnd: "over"
            }

            Outline {
                id: shelfPlate

                anchors.fill: parent
                leftEnd: "over"
            }

            Edges {
                anchors.fill: parent
                shape: shelfPlate
            }

            MouseArea {
                anchors.fill: parent
            }

            Row {
                id: shelfRow

                x: root.stepRun + 14
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 24
                spacing: shelfFlank.chips ? 6 : 2

                Repeater {
                    model: shelfFlank.entries

                    delegate: Key {
                        id: slot

                        required property var modelData
                        readonly property var window: root.windowOf(modelData)
                        readonly property bool chip: shelfFlank.chips

                        on: modelData.active ?? false
                        size: 40
                        implicitWidth: chip ? Math.min(180, chipLabel.implicitWidth + 24) : 40
                        // a key that would be cut at the flank's end stays out
                        opacity: x + width > shelfRow.width ? 0 : shelfFlank.filtering && !on && !chip ? 0.45 : 1
                        onClicked: root.host.pick(modelData, window)

                        // its name on a tag hanging under the flank
                        Tag {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.bottom
                            anchors.topMargin: 12
                            z: 2
                            visible: slot.hovered && !slot.chip && slot.opacity > 0
                            text: slot.modelData.kind === "appfilter" ? `${slot.modelData.title} · ${slot.modelData.count}` : slot.modelData.title
                            ink: root.strong
                            fill: Base16.base02
                            font.family: "Archivo"
                            font.pixelSize: 14
                        }

                        IconImage {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            visible: slot.modelData.kind === "app" || slot.modelData.kind === "appfilter"
                            source: visible ? Quickshell.iconPath(slot.modelData.icon, true) : ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: slot.modelData.kind === "emoji"
                            text: slot.modelData.glyph ?? ""
                            font.family: "Noto Color Emoji"
                            font.pixelSize: 22
                        }

                        Word {
                            id: chipLabel

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 156)
                            visible: slot.chip
                            text: slot.modelData.title
                            font.family: slot.modelData.kind === "calc" ? Theme.fontFamily : "Archivo"
                            font.pixelSize: 15
                            font.weight: slot.on ? 640 : 500
                            color: slot.on ? Theme.onAccent : slot.hovered ? root.strong : root.soft
                        }

                        // running, or windows to filter by
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: -1
                            visible: !slot.chip && slot.window !== null && !slot.on
                            width: 6
                            height: 3
                            color: root.soft
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: -1
                            visible: (slot.modelData.count ?? 0) > 1
                            text: slot.modelData.count ?? ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: 700
                            color: slot.on ? Theme.onAccent : root.strong
                        }
                    }
                }
            }

            Word {
                anchors.right: parent.right
                anchors.rightMargin: 28
                height: parent.height
                visible: shelfFlank.entries.length === 0
                text: "nothing pinned"
                font.pixelSize: 15
                font.weight: 450
                color: root.dim
            }
        }

        // the search: the clock's plate, fallen and widened
        Item {
            id: query

            x: stage.mid - width / 2
            y: root.lerp(root.clockTop, root.railY, root.drop)
            width: root.lerp(root.clockWidth, root.queryWidth, root.drop)
            height: root.lerp(root.tall, root.railHeight, root.drop)
            // over another bar there is no clock to copy, so it fades in as it falls
            opacity: BarStyle.file === "Chamfer" ? Math.min(1, root.unfold * 8) : root.drop

            Shadow {
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: -4
                leftEnd: "under"
                rightEnd: "under"
                opacity: root.drop
            }

            Outline {
                id: queryPlate

                anchors.fill: parent
                leftEnd: "under"
                rightEnd: "under"
                fill: root.clockFill
            }

            Edges {
                anchors.fill: parent
                shape: queryPlate
            }

            Rectangle {
                x: root.stepRun + root.stepAt + 6
                width: parent.width - 2 * x
                height: 2.5
                color: root.accent
            }

            MouseArea {
                anchors.fill: parent
                onClicked: search.forceActiveFocus()
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: root.stepRun + root.stepAt + 8
                anchors.rightMargin: root.stepRun + root.stepAt + 8
                opacity: Math.max(0, (root.drop - 0.6) / 0.4)

                Glyph {
                    id: magnifier

                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 2
                    text: root.mode === "calc" ? "\u{F00EC}" : "\u{F0349}"
                    size: 20
                    renderType: Text.QtRendering
                    color: root.modeTint[root.mode] ?? root.soft
                }

                TextInput {
                    id: search

                    anchors {
                        left: magnifier.right
                        right: count.left
                        leftMargin: 14
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                        verticalCenterOffset: 2
                    }
                    color: root.strong
                    selectionColor: root.accent
                    selectedTextColor: Theme.onAccent
                    font.family: root.mode === "calc" ? Theme.fontFamily : "Archivo"
                    font.pixelSize: 22
                    font.weight: 620
                    font.variableAxes: ({ wdth: 108 })
                    cursorDelegate: Rectangle {
                        width: 2.5
                        color: root.accent
                    }
                    clip: true

                    onTextChanged: root.host.query = text
                    Keys.onPressed: event => {
                        if (!root.acted) {
                            root.acted = true;
                            root.appRest = false;
                            rest.restart();
                        }
                        root.host.handleKey(event, root.maxRows);
                    }

                    Word {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: root.host.modes.find(m => m.id === root.mode)?.hint ?? ""
                        font.pixelSize: 22
                        font.weight: 450
                        color: root.dim
                    }
                }

                Row {
                    id: count

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 2
                    spacing: 5
                    visible: root.mode !== "calc" && results.count > 0

                    Text {
                        anchors.baseline: total.baseline
                        text: results.count > root.maxRows ? `${root.host.current + 1} /` : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.weight: 560
                        color: root.accent
                    }

                    Text {
                        id: total

                        text: results.count
                        font.family: Theme.fontFamily
                        font.pixelSize: 19
                        font.weight: 640
                        color: root.strong
                    }

                    Text {
                        anchors.baseline: total.baseline
                        text: root.mode === "clipboard" ? (results.count === 1 ? "entry" : "entries") : results.count === 1 ? "hit" : "hits"
                        font.family: "Archivo"
                        font.pixelSize: 15
                        font.weight: 500
                        color: root.soft
                    }
                }
            }
        }
    }
}
