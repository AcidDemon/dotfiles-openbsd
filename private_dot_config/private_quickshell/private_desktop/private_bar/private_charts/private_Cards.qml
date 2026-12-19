import QtQuick
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../Parse.js" as Parse
import "HistoryMath.js" as M

// The cards for a style's cells: `panel: cards.cpu` (ram, temp, battery, net, vpn, levels, media) with
// `holdsCard: true`. A style sets `host: root.host.card` and in `look` what its family does differently from the
// defaults in `tones`.
QtObject {
    id: cards

    // the bar's hover card: a span picked on one card holds for the others until it closes
    required property var host
    property var look: ({})
    // display and mono are font families, stretch the display's width axis and weight that of the big numbers;
    // radius rounds the switch and the time pill
    readonly property var tones: Object.assign({
        accent: Theme.accClock,
        card: Base16.base01,
        dim: Theme.fgDim,
        display: Theme.fontFamily,
        line: Theme.light ? Base16.overlay0 : Base16.base04,
        mono: Theme.fontFamily,
        radius: 16,
        raised: Base16.base02,
        seat: Base16.base00,
        soft: Base16.subtext0,
        stretch: 100,
        strong: Theme.light ? Base16.base05 : Base16.base06,
        weight: 640
    }, look)
    property real span: 900000
    // a singleton starts on first use: History samples from when the bar is up, not from the first card
    readonly property var history: History

    component Mono: Text {
        color: cards.tones.dim
        font.family: cards.tones.mono
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
    }

    // the large numbers of a table, like the stats under a chart
    component Figure: Text {
        color: cards.tones.strong
        font.family: cards.tones.display
        font.variableAxes: ({ wdth: cards.tones.stretch })
        font.pixelSize: 18
        font.weight: 620
        font.features: ({ tnum: 1 })
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 13
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Rule: Rectangle {
        height: 1
        color: Qt.alpha(cards.tones.line, 0.55)
    }

    function clock(t) {
        return Qt.formatTime(new Date(t), "HH:mm");
    }

    // the range a rolling card shows, or from when on it has samples after a restart
    function range(tail) {
        if (tail.values.length === 0) return "no data yet";
        return tail.end - tail.start < cards.span - tail.period ? `no data before ${clock(tail.start)}` : `${clock(tail.start)} – ${clock(tail.end)}`;
    }

    readonly property Connections reset: Connections {
        target: cards.host

        function onWantedChanged() {
            if (!cards.host.wanted) cards.span = 900000;
        }
    }

    readonly property Component cpu: Component {
        HistoryCard {
            id: processor

            readonly property var tail: History.tail(History.cpu, "total", cards.span)
            readonly property real now: tail.values[tail.values.length - 1] ?? 0
            readonly property real peakAt: tail.start + tail.values.indexOf(tail.max) * tail.period
            // the cores at the point the pointer reads, or now
            readonly property int at: {
                History.revision;
                return (chart.hit?.i ?? -1) >= 0 ? chart.hit.i : History.cpu.keys.total.length - 1;
            }
            readonly property var cores: {
                History.revision;
                return History.cpu.keys.cores[at] ?? [];
            }

            function pct(v) {
                return v < 9.95 ? `${v.toFixed(1)} %` : `${Math.round(v)} %`;
            }

            look: cards.tones
            glyph: "󰻠"
            label: "CPU"
            family: Theme.accCpu
            ring: now
            value: Math.round(now)
            unit: "%"
            sub: tail.values.length ? `peak ${Math.round(tail.max)} % at ${cards.clock(peakAt)}` : ""
            span: cards.span
            range: cards.range(tail)
            // iowait is time the cores waited for the disk with nothing else to do: idle, so it sits over the line
            legend: [
                { name: "user", value: pct(chart.at("user")), tone: 0.5, kind: "fill" },
                { name: "sys", value: pct(chart.at("system")), tone: 0.26, kind: "fill" },
                { name: "busy", value: pct(chart.at("total")), color: accent, kind: "line" },
                { name: "idle iowait", value: pct(chart.at("iowait")), tone: 0.7, kind: "hatch" }
            ]
            stats: [["min", `${Math.round(tail.min)} %`], ["avg", `${Math.round(tail.avg)} %`], ["max", `${Math.round(tail.max)} %`], ["load", Sys.load.toFixed(2)]]
            chart.series: History.cpu
            chart.key: "total"
            chart.stack: [{ key: "user", tone: 0.5 }, { key: "system", tone: 0.26 }, { key: "iowait", tone: 0.7, hatch: true, above: true }]
            chart.average: tail.avg
            onPick: ms => cards.span = ms

            Item {
                width: processor.inner
                height: 40

                Mono {
                    y: 1
                    text: `${processor.cores.length} cores`
                    color: cards.tones.soft
                }

                Mono {
                    y: 21
                    text: (processor.chart.hit?.i ?? -1) >= 0 ? `at ${Qt.formatTime(new Date(processor.chart.hit.t), "HH:mm:ss")}` : "now"
                    color: processor.chart.hit ? cards.tones.accent : cards.tones.dim
                }

                Row {
                    anchors.right: parent.right
                    spacing: 5

                    Repeater {
                        // by count, so the bars stay put while the pointer moves
                        model: processor.cores.length

                        delegate: ClippingRectangle {
                            required property int index

                            width: 21
                            height: 40
                            radius: 6
                            color: cards.tones.raised
                            border.color: Qt.alpha(cards.tones.line, 0.55)

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: parent.height * Math.min(100, processor.cores[index] ?? 0) / 100
                                color: processor.accent
                            }
                        }
                    }
                }
            }
        }
    }

    readonly property Component ram: Component {
        HistoryCard {
            readonly property var tail: History.tail(History.mem, "used", cards.span)
            readonly property real total: Math.max(1, History.memTotal)
            readonly property real used: tail.values[tail.values.length - 1] ?? 0
            readonly property real swap: chart.at("swap")
            readonly property real swapTotal: Math.max(1, History.swapTotal)

            function g(v) {
                return `${v.toFixed(1)} G`;
            }

            look: cards.tones
            glyph: "󰍛"
            label: "RAM"
            family: Theme.accMemory
            ring: 100 * used / total
            value: used.toFixed(1)
            unit: "GiB"
            sub: `${Math.round(100 * used / total)} % of ${total.toFixed(1)} GiB`
            span: cards.span
            range: cards.range(tail)
            legend: [
                { name: "apps", value: g(chart.at("used")), tone: 0.5, kind: "fill" },
                { name: "cache", value: g(chart.at("cache")), tone: 0.6, kind: "hatch" },
                { name: "free", value: g(Math.max(0, total - chart.at("used") - chart.at("cache"))), color: Qt.alpha(cards.tones.line, 0.12), kind: "zone" }
            ]
            stats: [["min", g(tail.min)], ["avg", g(tail.avg)], ["max", g(tail.max)], ["available", `${Sys.mem.availG.toFixed(1)} of ${total.toFixed(1)} G`]]
            chart.series: History.mem
            chart.key: "used"
            chart.hi: total
            chart.grid: M.steps(total)
            chart.unit: "G"
            chart.decimals: 1
            chart.average: tail.avg
            chart.stack: [{ key: "used", tone: 0.5 }, { key: "cache", tone: 0.6, hatch: true }]
            chart.marks: [{ value: total, color: cards.tones.soft, label: `installed ${total.toFixed(1)} G`, inside: true, ceiling: true }]
            chart.stripKey: History.swapTotal > 0 ? "swap" : ""
            chart.stripMax: swapTotal
            chart.stripLabel: "swap"
            chart.stripText: `${g(swap)} of ${History.swapTotal.toFixed(0)} G · ${Math.round(100 * swap / swapTotal)} %`
            onPick: ms => cards.span = ms
        }
    }

    readonly property Component temp: Component {
        HistoryCard {
            readonly property var tail: History.tail(History.temp, "value", cards.span)
            readonly property real now: tail.values[tail.values.length - 1] ?? 0
            // the script's tip starts with "<sensor>   52°C"
            readonly property string sensor: (Sys.temp?.tip ?? "").split("\n")[0].replace(/\s*-?[\d.]+\s*°.*$/, "") || "sensor"
            // how long and how often it was at warn or more in the span, and when last
            readonly property var hot: M.runs(tail.values, History.warn)
            readonly property var critical: M.runs(tail.values, History.crit)
            readonly property real hotMs: hot.reduce((sum, r) => sum + (r.to - r.from + 1) * tail.period, 0)
            readonly property real criticalMs: critical.reduce((sum, r) => sum + (r.to - r.from + 1) * tail.period, 0)
            readonly property string lastAgo: hot.length ? M.span(tail.end - (tail.start + hot[hot.length - 1].to * tail.period)) : ""

            look: cards.tones
            glyph: Sys.temp?.cls === "critical" ? "󰀦" : Sys.temp?.cls === "warning" ? "󰸁" : "󰔏"
            label: "Temperature"
            family: Theme.accTemp
            ring: now
            value: Math.round(now)
            unit: "°C"
            sub: `${sensor} · warn ${History.warn} · critical ${History.crit} °C`
            span: cards.span
            range: cards.range(tail)
            legend: [
                { name: sensor, value: `${Math.round(chart.at("value"))} °C`, color: accent, kind: "line" },
                { name: "warn", value: `${History.warn}°`, color: Qt.alpha(Theme.stWarning, 0.35), kind: "zone" },
                { name: "critical", value: `${History.crit}°`, color: Qt.alpha(Theme.stCritical, 0.4), kind: "zone" },
                { name: "Tjmax", value: "~105°", kind: "none" }
            ]
            stats: [["min", `${Math.round(tail.min)}°`], ["avg", `${Math.round(tail.avg)}°`], ["max", `${Math.round(tail.max)}°`],
                hot.length === 0 ? [`above ${History.warn}°`, `never in ${M.span(cards.span)}`]
                    : [`above ${History.warn}°${hot.length > 1 ? ` · ${hot.length} times` : ""}${critical.length ? ` · ${M.span(criticalMs)} critical` : ""}`,
                        `${M.span(hotMs)}, ${hot.length > 1 ? "last " : ""}${lastAgo} ago`]]
            chart.series: History.temp
            chart.key: "value"
            chart.lo: 20
            chart.hi: 105
            chart.grid: [20, 40, 60, 80, 100]
            chart.unit: "°"
            chart.average: tail.avg
            chart.zones: [
                { from: History.warn, to: History.crit, color: Qt.alpha(Theme.stWarning, Theme.light ? 0.16 : 0.1) },
                { from: History.crit, to: 105, color: Qt.alpha(Theme.stCritical, Theme.light ? 0.16 : 0.12) }
            ]
            chart.marks: [{ value: History.warn, color: Theme.stWarning, label: `${History.warn}` }, { value: History.crit, color: Theme.stCritical, label: `${History.crit}` }]
            onPick: ms => cards.span = ms
        }
    }

    // Discharging: since the unplug, with the time to empty; charging: since the plug-in, with the time to full;
    // full or held at the charge limit: since the plug-in
    readonly property Component battery: Component {
        HistoryCard {
            readonly property var series: History.battery
            // the series' own fields change in place too
            readonly property real first: {
                History.revision;
                return series.end - (series.keys.capacity.length - 1) * series.period;
            }
            readonly property real full: {
                History.revision;
                return series.full;
            }
            // 0 when this shell saw no plug or unplug yet
            readonly property real since: {
                History.revision;
                return series.since;
            }
            readonly property string status: {
                History.revision;
                return series.status;
            }
            readonly property real from: Math.max(since, first)
            readonly property bool late: since < first
            readonly property var tail: History.tail(series, "capacity", Math.max(0, series.end - from))
            readonly property var watts: History.tail(series, "watts", Math.max(0, series.end - from))
            readonly property real capacity: tail.values[tail.values.length - 1] ?? 0
            readonly property bool charging: status === "Charging"
            readonly property bool discharging: status === "Discharging"
            // one time to empty or full for the header, the forecast and the footer: the energy left (not the
            // displayed capacity, which counts 95 % as full) at the last ten minutes' mean draw
            readonly property real window: Math.min(600000, Math.max(0, tail.end - from))
            readonly property real rate: History.tail(series, "watts", window).avg
            readonly property real energy: Sys.battery?.energyNow ?? capacity / 100 * full
            // ponytail: full is ENERGY_FULL; a charge limit (charge_control_end_threshold) stops sooner, read it if
            // the time to full misleads
            readonly property real remaining: (charging ? Math.max(0, full - energy) : energy) / Math.max(0.5, rate) * 3600000
            readonly property bool forecasts: charging || discharging
            readonly property string ends: charging ? "full" : "empty"
            readonly property bool future: (chart.hit?.i ?? 0) < 0
            readonly property color drawColor: Qt.alpha(cards.tones.strong, Theme.light ? 0.55 : 0.5)
            readonly property string draw: discharging ? "draw" : "power"
            // "1h25", or "now" in the first half minute
            readonly property string ago: M.relative(from - tail.end)

            look: cards.tones
            glyph: charging ? "󰂄" : Readout.batteryIcon
            label: "Battery"
            family: charging ? Theme.stCharging : Theme.accBattery
            ring: capacity
            value: Math.round(capacity)
            unit: "%"
            sub: forecasts ? `${M.duration(remaining)} to ${ends} · ${rate.toFixed(1)} W ${window < series.period ? "now" : `over ${M.span(window)}`}`
                : `${status.toLowerCase()} · plugged in`
            spans: false
            spanName: discharging ? "since unplug" : "since plug-in"
            span: tail.end - from
            range: late ? `no data before ${cards.clock(from)}`
                : `${discharging ? "unplugged" : "plugged in"} ${cards.clock(from)} · ${ago === "now" ? "just now" : `${ago.slice(1)} ago`}`
            legend: [
                { name: future ? "charge, forecast" : "charge", value: `${Math.round(future ? chart.hit.v : chart.at("capacity"))} %`, color: accent, kind: "line" },
                { name: draw, value: future ? "–" : `${chart.at("watts").toFixed(1)} W`, color: drawColor, kind: "line" }
            ]
            stats: [[`min ${draw}`, `${watts.min.toFixed(1)} W`], [`avg ${draw}`, `${watts.avg.toFixed(1)} W`], [`max ${draw}`, `${watts.max.toFixed(1)} W`],
                forecasts ? [`${ends} at`, `≈ ${cards.clock(tail.end + remaining)}`] : ["energy", `${energy.toFixed(1)} of ${full.toFixed(1)} Wh`]]
            chart.series: History.battery
            chart.key: "capacity"
            chart.from: from
            // room for the forecast as long as the history (30 min at least), so the draw stays readable; whole half
            // hours, so the chart does not rescale on every sample
            chart.to: from + Math.max(1, Math.ceil((tail.end + (forecasts ? Math.min(remaining, Math.max(span, 1800000)) : 0) - from) / 1800000)) * 1800000
            chart.forecast: forecasts ? { t: tail.end + remaining, v: charging ? 100 : 0, label: ends } : null
            chart.second: ({ key: "watts", max: 4 * M.niceStep(watts.max / 4), color: drawColor, unit: "W" })
        }
    }

    // the uplink with the default route: its traffic, download over the axis and upload under it, then its
    // addresses and any other uplink in a row
    readonly property Component net: Component {
        HistoryCard {
            id: network

            readonly property string dev: Net.uplink
            readonly property var link: Net.devices[dev] ?? null
            readonly property var air: Net.wifi[dev] ?? null
            readonly property var down: History.tail(History.net, "down", cards.span)
            readonly property var up: History.tail(History.net, "up", cards.span)
            readonly property var now: M.bytes(down.values[down.values.length - 1] ?? 0).split(" ")
            readonly property var downGrid: scale(down.max)
            readonly property var upGrid: scale(up.max)
            readonly property color upColor: Qt.alpha(cards.tones.strong, Theme.light ? 0.55 : 0.5)
            readonly property string pending: Net.asking ? "…" : "–"
            readonly property var addresses: [
                ["local", link?.v4[0] ?? "–", link?.v6[0] ?? "–"],
                ["public", Net.public4 || pending, Net.public6 || pending],
                ["gateway", link?.gateway || "–", link?.gateway6 || "–"],
                ["DNS", (link?.dns ?? []).join(", ") || "–", ""]
            ]

            function rate(v) {
                return `${M.bytes(v)}/s`;
            }

            // gridlines at half and all of the span's peak, so idle chatter under 10 kB/s stays low
            function scale(peak) {
                const step = M.niceStep(Math.max(peak, 10000) / 2);
                return [0, step, 2 * step];
            }

            function speed(mbps) {
                return mbps >= 1000 ? `${+(mbps / 1000).toFixed(2)} Gb/s` : `${mbps} Mb/s`;
            }

            look: cards.tones
            glyph: !link ? "󰤭" : air ? Parse.iconFor(air.signal, ["󰤟", "󰤢", "󰤥", "󰤨"]) : "󰈀"
            label: !link ? "Offline" : air ? air.ssid : "Wired"
            family: Theme.accWifi
            ring: !link ? 0 : air ? air.signal : 100
            value: now[0]
            unit: `${now[1]}/s`
            sub: !link ? "no uplink" : [dev, air ? `${air.signal} %` : "", air?.band ?? "", link.speed ? speed(link.speed) : ""].filter(Boolean).join(" · ")
            span: cards.span
            range: cards.range(down)
            legend: [
                { name: "down", value: rate(chart.at("down")), color: accent, kind: "line" },
                { name: "up", value: rate(chart.at("up")), color: upColor, kind: "line" }
            ]
            chart.series: History.net
            chart.key: "down"
            chart.hi: downGrid[2]
            chart.grid: downGrid
            chart.format: v => M.bytes(v).replace(/\.0 /, " ").replace(/ ?([kMGT]?)B$/, "$1")
            chart.mirror: ({ key: "up", max: upGrid[2], grid: upGrid, color: upColor })
            onPick: ms => cards.span = ms

            // addresses and the Wi-Fi link change rarely: read when the card opens and while it stays
            Timer {
                interval: 10000
                running: true
                repeat: true
                triggeredOnStart: true
                onTriggered: {
                    Net.refresh();
                    Net.askPublic();
                }
            }

            Row {
                Mono {
                    width: 84
                }

                Repeater {
                    model: ["now", "peak", `in ${M.span(cards.span)}`]

                    delegate: Mono {
                        required property string modelData

                        width: 172
                        text: modelData
                    }
                }
            }

            Repeater {
                model: 2

                delegate: Row {
                    id: line

                    required property int index
                    readonly property var tail: index ? network.up : network.down

                    Mono {
                        width: 84
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.index ? "up" : "down"
                        color: line.index ? network.upColor : network.accent
                    }

                    Figure {
                        width: 172
                        text: network.rate(line.tail.values[line.tail.values.length - 1] ?? 0)
                    }

                    Figure {
                        width: 172
                        text: network.rate(line.tail.max)
                    }

                    // B/s over 3 s samples
                    Figure {
                        width: 172
                        text: M.bytes(line.tail.avg * line.tail.values.length * line.tail.period / 1000)
                    }
                }
            }

            Rule {
                width: network.inner
            }

            Repeater {
                model: network.addresses

                delegate: Row {
                    id: address

                    required property var modelData

                    Mono {
                        width: 84
                        text: address.modelData[0]
                    }

                    Mono {
                        width: address.modelData[2] ? 172 : network.inner - 84
                        text: address.modelData[1]
                        color: cards.tones.strong
                        elide: Text.ElideRight
                    }

                    Mono {
                        width: network.inner - 84 - 172
                        text: address.modelData[2]
                        color: cards.tones.strong
                        elide: Text.ElideRight
                    }
                }
            }

            Rule {
                visible: Net.uplinks.length > 1
                width: network.inner
            }

            Repeater {
                model: Net.uplinks.slice(1)

                delegate: Item {
                    id: other

                    required property string modelData
                    readonly property var air: Net.wifi[modelData] ?? null
                    readonly property var rate: Net.rates[modelData] ?? { down: 0, up: 0 }

                    width: network.inner
                    height: 20

                    Mono {
                        width: 84
                        text: other.modelData
                    }

                    Mono {
                        x: 84
                        width: rates.x - x - 12
                        text: `${other.air?.ssid ?? "Wired"} · ${Net.devices[other.modelData]?.v4[0] ?? "no address"}`
                        color: cards.tones.strong
                        elide: Text.ElideRight
                    }

                    Mono {
                        id: rates

                        anchors.right: parent.right
                        text: `↓ ${network.rate(other.rate.down)}   ↑ ${network.rate(other.rate.up)}`
                        color: cards.tones.soft
                    }
                }
            }
        }
    }

    readonly property Component vpn: Component {
        VpnCard {
            look: cards.tones
        }
    }

    // its Mixer button turns it into the mixer, which holds the card until it is closed
    readonly property Component levels: Component {
        Loader {
            sourceComponent: cards.host.held ? cards.mixer : cards.dials
        }
    }

    readonly property Component dials: Component {
        LevelsCard {
            look: cards.tones
            onMixer: cards.host.held = true
        }
    }

    readonly property Component mixer: Component {
        MixerCard {
            look: cards.tones
            onClosed: cards.host.close()
        }
    }

    readonly property Component media: Component {
        PlayerCard {
            look: cards.tones
        }
    }
}
