import QtQuick
import QtQuick.Shapes
import qs.bar
import qs.theme
import "HistoryMath.js" as M

// One History series as a dashboard line over what it is made of: the parts stacked in tones of the accent, the
// line on top, value gridlines labelled on the left, reference marks (average, thresholds) tagged on the right,
// time ticks below. The pointer picks one drawn point; the card's legend reads it, the time shows in a pill.
Item {
    id: chart

    // the family's tones, see Cards
    required property var look
    property var series: null
    property string key: "total"
    property color accent: chart.look.accent
    property real lo: 0
    property real hi: 100
    property var grid: [0, 25, 50, 75, 100]
    // after the top label only
    property string unit: "%"
    property int decimals: 0
    // a window ending at the newest sample...
    property real span: 900000
    // ...or a fixed one, [from, to]
    property real from: NaN
    property real to: NaN
    readonly property bool fixed: !isNaN(from)
    // straight dashed line from the newest point to { t, v }, named "<label> ≈ HH:mm" where it ends
    property var forecast: null
    // [{ value, color, label, inside }]: a dashed line tagged on the right (or inside, under it); the line takes
    // its colour past it unless `ceiling`
    property var marks: []
    // [{ from, to, color }]: shaded value bands
    property var zones: []
    // [{ key, tone, hatch, above }]: stacked under the line, bottom first, the accent at `tone`; `above` parts
    // stack on the line instead
    property var stack: []
    property bool fill: stack.length === 0
    // a second line on its own right-hand axis: { key, max, color, unit }
    property var second: null
    // a second key under the line, upside down from a value axis in the middle, on a scale of its own:
    // { key, max, grid, color }
    property var mirror: null
    // the value axis' labels, instead of the number with `unit` on top
    property var format: null
    // a thin strip under the time axis on the same time scale, 0 to stripMax
    property string stripKey: ""
    property real stripMax: 1
    property string stripLabel: ""
    property string stripText: ""
    property real average: NaN
    // pointer in plot coordinates, -1 when away
    property real scrubX: -1

    readonly property real gutterLeft: 50
    readonly property real gutterRight: 46
    readonly property real plotHeight: 156
    readonly property real plotTop: 9
    readonly property real stripTop: plotTop + plotHeight + 32
    readonly property real stripHeight: 20
    // where lo is drawn
    readonly property real axis: mirror ? plotHeight / 2 : plotHeight

    // the window the line is drawn for glides to a new span
    property real shown: span
    Behavior on shown {
        enabled: !chart.fixed
        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.InOutCubic }
    }

    readonly property real end: {
        History.revision;
        return series ? series.end : 0;
    }
    readonly property real t0: fixed ? from : end - shown
    readonly property real t1: fixed ? to : end
    readonly property real w: Math.max(1, width - gutterLeft - gutterRight)

    function px(t) {
        return (t - t0) / (t1 - t0) * w;
    }

    function py(v) {
        return axis * (1 - (Math.max(lo, Math.min(hi, v)) - lo) / (hi - lo));
    }

    function my(v) {
        return axis + (plotHeight - axis) * Math.max(0, Math.min(1, v / mirror.max));
    }

    function ry(v) {
        return plotHeight * (1 - Math.max(0, Math.min(1, v / second.max)));
    }

    function sy(v) {
        return stripHeight * (1 - Math.max(0, Math.min(1, v / stripMax)));
    }

    function label(v) {
        return Number.isInteger(v) ? String(v) : v.toFixed(1);
    }

    function tone(t) {
        return Qt.alpha(accent, Theme.light ? t * 0.85 : t);
    }

    // what the legend shows for a key: the point the pointer is on, or the newest sample
    function at(k) {
        History.revision;
        if (hit && hit.b >= 0) return points[hit.b].v[k];
        const a = series?.keys[k];
        return a && a.length ? a[a.length - 1] : 0;
    }

    readonly property var names: [key].concat(stack.map(s => s.key), second ? [second.key] : [], mirror ? [mirror.key] : [], stripKey ? [stripKey] : [])

    // time-bucketed means of every drawn key, one bucket off the left edge; i is the raw sample nearest the middle
    readonly property var points: {
        History.revision;
        if (!series) return [];
        const need = fixed ? end - from : Math.max(shown, span);
        const domain = fixed ? to - from : span;
        // at least 3 px a point, so the line reads as a line and not as noise
        const size = Math.max(1, Math.ceil(3 * domain / (series.period * w)));
        const cols = {};
        let shift = 0;
        for (const k of names) {
            const tail = History.tail(series, k, need + series.period * size);
            cols[k] = tail.values;
            shift = series.keys[k].length - tail.values.length;
        }
        return M.buckets(cols, series.end, series.period, end - need, size).map(p => Object.assign(p, { i: p.i + shift }));
    }
    readonly property var xs: points.map(p => px(p.t))
    readonly property var ys: points.map(p => py(p.v[key]))
    readonly property var xy: points.map((p, i) => [xs[i], ys[i]])
    readonly property string line: M.smooth(xy, false)
    readonly property string area: fill ? M.band(xy, xy.map(p => [p[0], axis])) : ""
    // the fill fades from the line's highest point
    readonly property real crest: ys.reduce((a, y) => Math.min(a, y), plotHeight)
    // each part's band and the y of its top
    readonly property var bands: {
        const under = points.map(() => lo);
        const over = points.map(p => p.v[key]);
        return stack.map(s => {
            const sum = s.above ? over : under;
            const lower = points.map((p, i) => [xs[i], py(sum[i])]);
            points.forEach((p, i) => sum[i] += p.v[s.key]);
            const upper = points.map((p, i) => [xs[i], py(sum[i])]);
            return { path: M.band(upper, lower), edge: M.smooth(upper, false), tops: upper.map(q => q[1]) };
        });
    }
    readonly property var rys: second ? points.map(p => ry(p.v[second.key])) : []
    readonly property string rightLine: second ? M.smooth(points.map((p, i) => [xs[i], rys[i]]), false) : ""
    readonly property var mys: mirror ? points.map(p => my(p.v[mirror.key])) : []
    readonly property var mxy: mys.map((y, i) => [xs[i], y])
    readonly property string mirrorLine: M.smooth(mxy, false)
    readonly property string mirrorArea: mxy.length ? M.band(mxy, mxy.map(p => [p[0], axis])) : ""
    readonly property real trough: mys.reduce((a, y) => Math.max(a, y), axis)
    // the mirror's gridlines under the axis
    readonly property var mirrorGrid: mirror ? mirror.grid.filter(v => v > 0) : []
    readonly property var stripPts: stripKey ? points.map((p, i) => [xs[i], sy(p.v[stripKey])]) : []
    readonly property string strip: stripPts.length ? M.band(stripPts, stripPts.map(q => [q[0], stripHeight])) : ""

    readonly property var ticks: {
        const list = [];
        if (fixed) {
            const step = M.clockStep(t1 - t0, w, 74);
            const zone = new Date(t0).getTimezoneOffset() * 60000;
            for (let t = Math.ceil((t0 - zone) / step) * step + zone; t <= t1; t += step) list.push({ t, text: Qt.formatTime(new Date(t), "HH:mm") });
        } else {
            const step = M.rollingStep(span);
            for (let k = 0; k * step <= span; k++) list.push({ t: end - k * step, text: M.relative(-k * step) });
        }
        return list;
    }

    // right-hand tags, nudged apart
    readonly property var tags: {
        const list = marks.filter(m => !m.inside).map(m => ({ y: py(m.value), text: m.label, color: m.color }));
        if (!isNaN(average)) list.push({ y: py(average), text: `⌀ ${average.toFixed(decimals)}`, color: chart.look.soft });
        list.sort((a, b) => a.y - b.y);
        for (let i = 1; i < list.length; i++) list[i].y = Math.max(list[i].y, list[i - 1].y + 17);
        return list;
    }

    readonly property real lastValue: points.length ? points[points.length - 1].v[key] : 0
    // the forecast may run past the right edge; it is drawn to there and named at the edge
    readonly property bool forecastIn: forecast !== null && forecast.t <= t1 + 1000
    readonly property real forecastEnd: forecast ? Math.min(forecast.t, t1) : 0

    function forecastAt(t) {
        return lastValue + (forecast.v - lastValue) * (t - end) / (forecast.t - end);
    }

    // the drawn point under the pointer (b), or a point of the forecast (b = -1)
    readonly property var hit: {
        if (scrubX < 0 || xs.length === 0) return null;
        if (fixed && forecast && scrubX > px(end)) {
            const t = Math.min(forecastEnd, t0 + scrubX / w * (t1 - t0));
            const v = forecastAt(t);
            return { x: px(t), y: py(v), t, v, i: -1, b: -1 };
        }
        let best = 0;
        for (let i = 1; i < xs.length; i++) if (Math.abs(xs[i] - scrubX) < Math.abs(xs[best] - scrubX)) best = i;
        return { x: xs[best], y: M.onCurve(ys, best), t: points[best].t, v: points[best].v[key], i: points[best].i, b: best };
    }

    property real lastEnd: 0

    implicitHeight: (stripKey ? stripTop + stripHeight : plotTop + plotHeight + 30) + 2

    // a new sample: the line was redrawn one step further left, so start it one step right and let it slide
    onEndChanged: {
        const d = end - lastEnd;
        if (!fixed && lastEnd > 0 && d > 0 && d < shown / 4) {
            slide.from = d / (t1 - t0) * w;
            slide.restart();
        }
        lastEnd = end;
    }
    Component.onCompleted: lastEnd = end

    NumberAnimation {
        id: slide

        target: ink
        property: "x"
        to: 0
        duration: 700
        easing.type: Easing.OutCubic
    }

    component Mono: Text {
        color: chart.look.dim
        font.family: chart.look.mono
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Dashed: Shape {
        id: dashed

        property color color: chart.look.soft
        property real length: chart.w

        width: length
        height: 2
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: dashed.color
            strokeWidth: 1.2
            strokeStyle: ShapePath.DashLine
            dashPattern: [3, 3]
            capStyle: ShapePath.FlatCap
            fillColor: "transparent"
            startX: 0
            startY: 1

            PathLine { x: dashed.length; y: 1 }
        }
    }

    component Stroke: ShapePath {
        property alias path: svg.path

        strokeColor: chart.accent
        strokeWidth: 2.2
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathSvg { id: svg }
    }

    component Dot: Rectangle {
        property real cx
        property real cy

        x: cx - width / 2
        y: cy - height / 2
        width: 12
        height: width
        radius: width / 2
        color: chart.accent
        border.width: 2.5
        border.color: chart.look.card
    }

    Item {
        id: plot

        x: chart.gutterLeft
        y: chart.plotTop
        width: chart.w
        height: chart.plotHeight

        // the future, on the battery's chart
        Rectangle {
            visible: chart.fixed && chart.forecast !== null
            x: chart.px(chart.end)
            width: Math.max(0, chart.w - x)
            height: parent.height
            color: Qt.alpha(chart.look.raised, Theme.light ? 0.5 : 0.45)
        }

        Repeater {
            model: chart.zones

            delegate: Rectangle {
                required property var modelData

                y: chart.py(modelData.to)
                width: chart.w
                height: chart.py(modelData.from) - y
                color: modelData.color
            }
        }

        Repeater {
            model: chart.ticks

            delegate: Rectangle {
                required property var modelData

                x: Math.round(chart.px(modelData.t))
                width: 1
                height: chart.plotHeight + 5
                visible: x >= 0 && x <= chart.w
                color: Qt.alpha(chart.look.line, 0.12)
            }
        }

        Repeater {
            model: chart.grid

            delegate: Rectangle {
                required property real modelData

                // a mark on the same value draws its own line
                visible: !chart.marks.some(m => m.value === modelData)
                y: Math.round(chart.py(modelData)) - (modelData === chart.lo ? 1 : 0)
                width: chart.w
                height: 1
                color: Qt.alpha(chart.look.line, modelData === chart.lo ? 0.6 : 0.2)
            }
        }

        Repeater {
            model: chart.mirrorGrid

            delegate: Rectangle {
                required property real modelData

                y: Math.min(chart.plotHeight - 1, Math.round(chart.my(modelData)))
                width: chart.w
                height: 1
                color: Qt.alpha(chart.look.line, 0.2)
            }
        }

        Repeater {
            model: chart.marks

            delegate: Item {
                id: mark

                required property var modelData

                Dashed {
                    y: Math.max(0, chart.py(mark.modelData.value) - 1)
                    color: Qt.alpha(mark.modelData.color, 0.85)
                }

                Mono {
                    // gives way to the crosshair
                    visible: (mark.modelData.inside ?? false) && !(chart.hit && chart.hit.x > x - 10 && chart.hit.x < x + width + 10)
                    x: chart.w - width - 6
                    y: chart.py(mark.modelData.value) + 3
                    text: mark.modelData.label
                    color: mark.modelData.color
                }
            }
        }

        Dashed {
            visible: !isNaN(chart.average)
            y: chart.py(chart.average) - 1
            color: Qt.alpha(chart.look.soft, 0.8)

            Behavior on y {
                NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
            }
        }

        // the line may stroke a little over the top and bottom gridlines, and the dot for now over the end
        Item {
            y: -6
            width: chart.w + 6
            height: chart.plotHeight + 12
            clip: true

            Item {
                id: ink

                y: 6
                width: chart.w
                height: chart.plotHeight

                Repeater {
                    model: chart.stack

                    delegate: Shape {
                        id: layer

                        required property var modelData
                        required property int index
                        readonly property color color: chart.tone(modelData.tone)

                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: layer.modelData.hatch ? "transparent" : layer.color
                            fillGradient: layer.modelData.hatch ? hatch : null

                            PathSvg { path: chart.bands[layer.index]?.path ?? "" }
                        }

                        // a slightly stronger edge, so the parts part where the tones are close (muted themes)
                        Stroke {
                            strokeColor: layer.modelData.hatch ? "transparent" : chart.tone(Math.min(1, layer.modelData.tone + 0.3))
                            strokeWidth: 1
                            path: chart.bands[layer.index]?.edge ?? ""
                        }

                        // diagonal stripes
                        LinearGradient {
                            id: hatch

                            x1: 0
                            y1: 0
                            x2: 4
                            y2: 4
                            spread: ShapeGradient.RepeatSpread
                            GradientStop { position: 0; color: layer.color }
                            GradientStop { position: 0.45; color: layer.color }
                            GradientStop { position: 0.5; color: Qt.alpha(layer.color, 0.1) }
                            GradientStop { position: 0.95; color: Qt.alpha(layer.color, 0.1) }
                            GradientStop { position: 1; color: layer.color }
                        }
                    }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: LinearGradient {
                            y1: chart.crest
                            y2: chart.axis
                            GradientStop { position: 0; color: Qt.alpha(chart.accent, Theme.light ? 0.3 : 0.36) }
                            GradientStop { position: 0.6; color: Qt.alpha(chart.accent, Theme.light ? 0.1 : 0.12) }
                            GradientStop { position: 1; color: Qt.alpha(chart.accent, 0) }
                        }

                        PathSvg { path: chart.area }
                    }

                    ShapePath {
                        id: under

                        readonly property color color: chart.mirror?.color ?? "transparent"

                        strokeColor: "transparent"
                        fillGradient: LinearGradient {
                            y1: chart.trough
                            y2: chart.axis
                            GradientStop { position: 0; color: Qt.alpha(under.color, Theme.light ? 0.3 : 0.36) }
                            GradientStop { position: 0.6; color: Qt.alpha(under.color, Theme.light ? 0.1 : 0.12) }
                            GradientStop { position: 1; color: Qt.alpha(under.color, 0) }
                        }

                        PathSvg { path: chart.mirrorArea }
                    }

                    Stroke {
                        strokeColor: under.color
                        path: chart.mirrorLine
                    }

                    Stroke {
                        strokeColor: chart.second ? chart.second.color : "transparent"
                        strokeWidth: 1.4
                        path: chart.rightLine
                    }

                    Stroke {
                        path: chart.line
                    }

                    ShapePath {
                        strokeColor: chart.forecast ? Qt.alpha(chart.accent, 0.8) : "transparent"
                        strokeWidth: 1.8
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [2.5, 2.5]
                        fillColor: "transparent"
                        startX: chart.px(chart.end)
                        startY: chart.py(chart.lastValue)

                        PathLine {
                            x: chart.forecast ? chart.px(chart.forecastEnd) : 0
                            y: chart.forecast ? chart.py(chart.forecastAt(chart.forecastEnd)) : 0
                        }
                    }
                }

                // the line takes a mark's colour past it
                Repeater {
                    model: chart.marks.filter(m => !m.ceiling)

                    delegate: Item {
                        id: past

                        required property var modelData

                        y: -6
                        width: chart.w + 6
                        height: chart.py(modelData.value) + 6
                        clip: true

                        Shape {
                            y: 6
                            width: chart.w
                            height: chart.plotHeight
                            preferredRendererType: Shape.CurveRenderer

                            Stroke {
                                strokeColor: past.modelData.color
                                path: chart.line
                            }
                        }
                    }
                }

                // now
                Dot {
                    visible: chart.xy.length > 0 && chart.hit === null
                    cx: chart.xs[chart.xs.length - 1] ?? 0
                    cy: chart.ys[chart.ys.length - 1] ?? 0
                    width: 10
                    border.width: 2

                    Behavior on cy {
                        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
                    }
                }

                Dot {
                    visible: chart.mxy.length > 0 && chart.hit === null
                    cx: chart.xs[chart.xs.length - 1] ?? 0
                    cy: chart.mys[chart.mys.length - 1] ?? 0
                    width: 10
                    border.width: 2
                    color: chart.mirror?.color ?? "transparent"

                    Behavior on cy {
                        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    visible: chart.hit !== null
                    x: (chart.hit?.x ?? 0) - 0.5
                    width: 1
                    height: chart.plotHeight
                    color: chart.look.line
                }

                // the crosshair's dots: each part's top, the right-hand line, the line
                Repeater {
                    model: chart.hit && chart.hit.b >= 0 ? chart.bands : []

                    delegate: Dot {
                        required property var modelData

                        visible: Math.abs(modelData.tops[chart.hit.b] - chart.hit.y) > 6
                        cx: chart.hit.x
                        cy: M.onCurve(modelData.tops, chart.hit.b)
                        width: 9
                        border.width: 2
                        border.color: chart.accent
                        color: chart.look.card
                    }
                }

                Dot {
                    visible: chart.hit !== null && chart.second !== null && chart.hit.b >= 0
                    cx: chart.hit?.x ?? 0
                    cy: chart.hit && chart.hit.b >= 0 && chart.second ? M.onCurve(chart.rys, chart.hit.b) : 0
                    width: 9
                    border.width: 2
                    color: chart.second?.color ?? "transparent"
                }

                Dot {
                    visible: chart.hit !== null && chart.mirror !== null && chart.hit.b >= 0
                    cx: chart.hit?.x ?? 0
                    cy: chart.hit && chart.hit.b >= 0 && chart.mirror ? M.onCurve(chart.mys, chart.hit.b) : 0
                    width: 9
                    border.width: 2
                    color: chart.mirror?.color ?? "transparent"
                }

                Dot {
                    visible: chart.hit !== null
                    cx: chart.hit?.x ?? 0
                    cy: chart.hit?.y ?? 0
                }
            }
        }

        // "now" on the battery's chart, where the line becomes a forecast
        Mono {
            visible: chart.fixed && chart.forecast !== null
            x: chart.px(chart.end) + 6
            y: 4
            text: "now"
            color: chart.look.soft
        }

        // when it runs out: a line down from the top, named beside it like "now"
        Rectangle {
            visible: chart.fixed && chart.forecastIn
            x: Math.round(chart.px(chart.forecast?.t ?? 0))
            width: 1
            height: chart.plotHeight
            color: Qt.alpha(chart.accent, 0.55)
        }

        Mono {
            visible: chart.fixed && chart.forecast !== null
            x: chart.px(chart.forecastEnd) - width - 6
            // out of the way of a line that rises to full
            y: (chart.forecast?.v ?? 0) > chart.lastValue ? chart.plotHeight - height - 4 : 4
            text: chart.forecast ? `${chart.forecast.label} ≈ ${Qt.formatTime(new Date(chart.forecast.t), "HH:mm")}${chart.forecastIn ? "" : " →"}` : ""
            color: chart.accent
        }
    }

    // value axis, left; the right-hand line's on the same gridlines
    Repeater {
        model: chart.grid

        delegate: Item {
            required property real modelData
            required property int index
            readonly property real at: chart.plotTop + chart.py(modelData)

            Mono {
                x: chart.gutterLeft - 9 - width
                y: parent.at - height / 2
                text: chart.format ? chart.format(modelData) : chart.label(modelData) + (index === chart.grid.length - 1 ? chart.unit : "")
                color: chart.look.dim
            }

            Mono {
                visible: chart.second !== null
                x: chart.gutterLeft + chart.w + 8
                y: parent.at - height / 2
                text: chart.second ? Math.round(chart.second.max * (modelData - chart.lo) / (chart.hi - chart.lo)) + (index === chart.grid.length - 1 ? chart.second.unit : "") : ""
                color: chart.second?.color ?? "transparent"
            }
        }
    }

    Repeater {
        model: chart.mirrorGrid

        delegate: Mono {
            required property real modelData

            x: chart.gutterLeft - 9 - width
            y: chart.plotTop + chart.my(modelData) - height / 2
            text: chart.format ? chart.format(modelData) : chart.label(modelData)
        }
    }

    Repeater {
        model: chart.tags

        delegate: Mono {
            required property var modelData

            x: chart.gutterLeft + chart.w + 8
            y: chart.plotTop + modelData.y - height / 2
            text: modelData.text
            color: modelData.color
        }
    }

    // time axis; labels give way to the pointer's time
    Item {
        x: chart.gutterLeft
        y: chart.plotTop + chart.plotHeight + 7
        width: chart.w
        opacity: chart.fixed ? 1 : 1 - Math.abs(chart.shown - chart.span) / Math.max(chart.shown, chart.span)

        Repeater {
            model: chart.ticks

            delegate: Mono {
                required property var modelData
                readonly property real at: chart.px(modelData.t)

                visible: at >= -1 && at <= chart.w + 1 && !(chart.hit && Math.abs(x + width / 2 - pill.mid) < (width + pill.width) / 2 + 6)
                x: Math.max(0, Math.min(chart.w - width, at - width / 2))
                text: modelData.text
                color: chart.look.dim
            }
        }
    }

    Rectangle {
        id: pill

        // in time-axis coordinates
        readonly property real mid: x - chart.gutterLeft + width / 2

        visible: chart.hit !== null
        x: Math.max(chart.gutterLeft - 12, Math.min(chart.gutterLeft + chart.w + 12 - width, chart.gutterLeft + ink.x + (chart.hit?.x ?? 0) - width / 2))
        y: chart.plotTop + chart.plotHeight + 3
        width: when.implicitWidth + 16
        height: 24
        radius: Math.min(height / 2, chart.look.radius)
        color: Qt.tint(chart.look.card, Qt.alpha(chart.look.accent, 0.22))
        border.color: chart.look.accent

        Mono {
            id: when

            anchors.centerIn: parent
            text: chart.hit ? Qt.formatTime(new Date(chart.hit.t), chart.fixed ? "HH:mm" : "HH:mm:ss") : ""
            color: chart.look.strong
        }
    }

    // a thin strip on the same time scale, e.g. swap under RAM
    Item {
        visible: chart.stripKey !== ""
        y: chart.stripTop
        width: chart.width
        height: chart.stripHeight

        Mono {
            x: chart.gutterLeft - 9 - width
            anchors.verticalCenter: parent.verticalCenter
            text: chart.stripLabel
            color: chart.look.dim
        }

        Rectangle {
            x: chart.gutterLeft
            width: chart.w
            height: parent.height
            radius: 4
            color: Qt.alpha(chart.look.raised, 0.7)
            clip: true

            Shape {
                x: ink.x
                width: chart.w
                height: parent.height
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "transparent"
                    fillColor: chart.tone(0.5)

                    PathSvg { path: chart.strip }
                }
            }

            Rectangle {
                visible: chart.hit !== null
                x: ink.x + (chart.hit?.x ?? 0) - 0.5
                width: 1
                height: parent.height
                color: chart.look.line
            }

            // keeps to the half the crosshair is not in
            Mono {
                x: chart.hit && chart.hit.x > chart.w / 2 ? 8 : parent.width - width - 8
                anchors.verticalCenter: parent.verticalCenter
                text: chart.stripText
                color: chart.look.soft
            }
        }
    }

    Item {
        x: chart.gutterLeft
        width: chart.w
        height: chart.height

        HoverHandler {
            cursorShape: Qt.CrossCursor
            onPointChanged: chart.scrubX = hovered ? Math.max(0, Math.min(chart.w, point.position.x)) : -1
            onHoveredChanged: if (!hovered) chart.scrubX = -1
        }
    }
}
