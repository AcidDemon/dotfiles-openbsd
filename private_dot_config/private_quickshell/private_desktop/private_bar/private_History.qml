pragma Singleton

import QtQuick
import Quickshell

// What Sys read, kept in memory: a restart starts empty.
// Every series: { period (ms), end (ms of the newest sample), keys: { name: [values, oldest first] } }.
//   cpu      3 s, 1 h   total, user, system, iowait (percent), cores (percent per core, per sample)
//   mem      5 s, 1 h   used (apps), arc, cache, swap (GiB); memTotal, swapTotal
//   temp     5 s, 1 h   value (°C); warn, crit
//   battery 30 s, 12 h  capacity (%), watts; since (the last plug or unplug this shell saw, 0 before one), full (Wh),
//                       status
//   net      3 s, 1 h   down, up (B/s of the uplink with the default route, Net.uplink)
//   tunnels  3 s, 5 min  { WireGuard link: series of down, up (B/s) }, from its first sample on
// Arrays change in place: bind to `revision` so a chart redraws when a sample arrives.
// tail(series, key, spanMs) gives { values, start, end, period, min, max, avg } for one key.
Singleton {
    id: root

    readonly property var spans: [{ label: "5m", ms: 300000 }, { label: "15m", ms: 900000 }, { label: "1h", ms: 3600000 }]
    readonly property var cpu: ({ period: 3000, end: 0, keys: { total: [], user: [], system: [], iowait: [], cores: [] } })
    readonly property var mem: ({ period: 5000, end: 0, keys: { used: [], arc: [], cache: [], swap: [] } })
    readonly property var temp: ({ period: 5000, end: 0, keys: { value: [] } })
    readonly property var battery: ({ period: 30000, end: 0, since: 0, full: 0, status: "", keys: { capacity: [], watts: [] } })
    readonly property var net: ({ period: 3000, end: 0, keys: { down: [], up: [] } })
    readonly property var tunnels: ({})
    readonly property real memTotal: Sys.mem.totalG
    readonly property real swapTotal: Sys.mem.swapTotalG
    // the temperature script's thresholds
    readonly property real warn: 88
    readonly property real crit: 97
    property int revision: 0

    function tail(series, key, span) {
        revision;
        const values = series.keys[key];
        const n = Math.min(values.length, Math.max(0, Math.floor(span / series.period) + 1));
        const out = values.slice(values.length - n);
        const plain = key === "cores" ? [] : out;
        return {
            values: out,
            start: series.end - (n - 1) * series.period,
            end: series.end,
            period: series.period,
            min: plain.length ? Math.min(...plain) : 0,
            max: plain.length ? Math.max(...plain) : 0,
            avg: plain.length ? plain.reduce((a, b) => a + b, 0) / plain.length : 0
        };
    }

    function add(series, values, kept) {
        const now = Date.now();
        // ponytail: samples carry no times of their own, so after a gap (a suspend) the old ones would sit at the
        // wrong times; the series starts over as after a restart. Keep times per sample to draw across the gap.
        const gap = series.end > 0 && now - series.end > 10 * series.period;
        series.end = now;
        for (const key in series.keys) {
            if (gap) series.keys[key].length = 0;
            series.keys[key].push(values[key]);
            if (series.keys[key].length > kept) series.keys[key].shift();
        }
        revision++;
    }

    Connections {
        target: Sys

        function onCpuUsageChanged() {
            const all = Sys.cpuUsage[0];
            if (all) root.add(root.cpu, { total: all.percent, user: all.user, system: all.system, iowait: all.iowait, cores: Sys.cpuUsage.slice(1).map(c => c.percent) }, 1201);
        }

        function onMemChanged() {
            if (Sys.mem.totalG > 0) root.add(root.mem, { used: Sys.mem.usedG, arc: Sys.mem.arcG, cache: Sys.mem.cacheG, swap: Sys.mem.swapUsedG }, 721);
        }

        function onTempChanged() {
            if (Sys.temp) root.add(root.temp, { value: Sys.temp.value }, 721);
        }

        // udev events refresh Sys too: they may move `since`, but samples only come from the timer
        function onBatteryChanged() {
            const b = Sys.battery;
            if (!b) return;
            const series = root.battery;
            if (series.status !== "" && (b.status === "Discharging") !== (series.status === "Discharging")) series.since = Date.now();
            series.status = b.status;
            series.full = b.energyFull;
            root.revision++;
        }
    }

    Connections {
        target: Net

        // ponytail: a new default route carries on in the same series, start it over there if the mix misleads
        function onSampled() {
            const rate = Net.rates[Net.uplink] ?? { down: 0, up: 0 };
            root.add(root.net, rate, 1201);
            for (const link of Vpn.wireguard) {
                if (!root.tunnels[link.dev]) root.tunnels[link.dev] = { period: 3000, end: 0, keys: { down: [], up: [] } };
                root.add(root.tunnels[link.dev], Net.rates[link.dev] ?? { down: 0, up: 0 }, 101);
            }
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: Sys.battery !== null
        triggeredOnStart: true
        onTriggered: root.add(root.battery, { capacity: Sys.battery.capacity, watts: Sys.battery.watts }, 1441)
    }
}
