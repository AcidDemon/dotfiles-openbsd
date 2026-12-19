.pragma library

// Means over buckets fixed in time, so a new sample only changes the newest one and the rest just slide.
// cols: { key: [values oldest first] }, all as long, the newest at `end`; keeps one bucket before `from` so the
// lines run off the left edge. Returns [{ t, i, v: { key: mean } }] with i the raw sample nearest the bucket's middle.
function buckets(cols, end, period, from, size) {
    const names = Object.keys(cols);
    const n = names.length ? cols[names[0]].length : 0;
    const width = period * size;
    const out = [];
    let key = null, first = 0;
    const flush = last => {
        if (key === null) return;
        const count = last - first + 1, v = {};
        for (const k of names) {
            let sum = 0;
            for (let m = first; m <= last; m++) sum += cols[k][m];
            v[k] = sum / count;
        }
        out.push({ t: end - (n - 1 - (first + last) / 2) * period, i: first + Math.floor(count / 2), v });
    };
    for (let i = 0; i < n; i++) {
        const t = end - (n - 1 - i) * period;
        if (t < from - width) continue;
        const k = Math.floor(t / width);
        if (k !== key) {
            flush(i - 1);
            key = k;
            first = i;
        }
    }
    flush(n - 1);
    return out;
}

function f(v) {
    return Math.round(v * 100) / 100;
}

// through the midpoints with the points as control points: no overshoot, and since every point of the curve is
// the same weighted mean of its points, a stack's curves never cross and the total never dips under them
function smooth(pts, reverse) {
    const p = reverse ? pts.slice().reverse() : pts;
    if (p.length === 0) return "";
    let s = `${reverse ? "L" : "M"}${f(p[0][0])} ${f(p[0][1])}`;
    if (p.length === 1) return s;
    if (p.length === 2) return s + ` L${f(p[1][0])} ${f(p[1][1])}`;
    s += ` L${f((p[0][0] + p[1][0]) / 2)} ${f((p[0][1] + p[1][1]) / 2)}`;
    for (let i = 1; i < p.length - 1; i++)
        s += ` Q${f(p[i][0])} ${f(p[i][1])} ${f((p[i][0] + p[i + 1][0]) / 2)} ${f((p[i][1] + p[i + 1][1]) / 2)}`;
    const last = p[p.length - 1];
    return s + ` L${f(last[0])} ${f(last[1])}`;
}

// where `smooth` passes point i's x: a quarter of each neighbour's midpoint and half the point
function onCurve(ys, i) {
    if (i <= 0 || i >= ys.length - 1) return ys[i];
    return (ys[i - 1] + 6 * ys[i] + ys[i + 1]) / 8;
}

// the band between two curves at the same x
function band(upper, lower) {
    if (upper.length === 0) return "";
    return smooth(upper, false) + " " + smooth(lower, true) + " Z";
}

// the smallest of 1, 2, 2.5, 5 times a power of ten that is at least `raw`
function niceStep(raw) {
    if (!(raw > 0)) return 1;
    const p = Math.pow(10, Math.floor(Math.log10(raw)));
    for (const m of [1, 2, 2.5, 5, 10]) if (m * p >= raw - 1e-9) return m * p;
    return 10 * p;
}

// runs of values at or above `limit`: [{ from, to }] as indices
function runs(values, limit) {
    const out = [];
    let from = -1;
    for (let i = 0; i <= values.length; i++) {
        const hot = i < values.length && values[i] >= limit;
        if (hot && from < 0) from = i;
        if (!hot && from >= 0) {
            out.push({ from, to: i - 1 });
            from = -1;
        }
    }
    return out;
}

// "−15m", "−1h", "now", "+2h30"
function relative(ms) {
    const total = Math.round(ms / 60000);
    if (total === 0) return "now";
    const a = Math.abs(total), h = Math.floor(a / 60), mm = a % 60;
    return (total < 0 ? "−" : "+") + (h === 0 ? `${mm}m` : mm === 0 ? `${h}h` : `${h}h${String(mm).padStart(2, "0")}`);
}

// "−47m35s", "−12s", "+1h20m"
function ago(ms, seconds) {
    const s = Math.round(Math.abs(ms) / 1000);
    if (s < 1) return "now";
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
    const text = (h ? `${h}h` : "") + (m || h ? `${m}m` : "") + (seconds && sec && !h ? `${sec}s` : "");
    return (ms < 0 ? "−" : "+") + (text || `${sec}s`);
}

// rolling windows keep their ticks still while the data slides under them
function rollingStep(span) {
    return span <= 300000 ? 60000 : span <= 900000 ? 300000 : 900000;
}

// a fixed window (battery) takes whole clock steps at least `room` px apart
function clockStep(domain, width, room) {
    const list = [900000, 1800000, 3600000, 7200000, 10800000, 21600000];
    return list.find(s => width * s / domain >= room) ?? list[list.length - 1];
}

// whole power-of-two steps under a total that is not round (62.5 GiB), the total itself on top
function steps(total) {
    let step = 1;
    while (total / step > 4.2) step *= 2;
    const list = [];
    for (let v = 0; v < total - 0.4 * step; v += step) list.push(v);
    return list.concat([total]);
}

// "4:05", "0:40"
function duration(ms) {
    const m = Math.max(0, Math.round(ms / 60000));
    return `${Math.floor(m / 60)}:${String(m % 60).padStart(2, "0")}`;
}

// "40 s", "6 min 25 s", "1 h 25 min"
function span(ms) {
    const s = Math.round(ms / 1000);
    if (s < 60) return `${s} s`;
    const m = Math.round(s / 60);
    if (m < 60) return s < 600 && s % 60 ? `${Math.floor(s / 60)} min ${s % 60} s` : `${m} min`;
    return `${Math.floor(m / 60)} h${m % 60 ? ` ${m % 60} min` : ""}`;
}

// "512 B", "4.2 kB", "84 kB", "1.3 GB": steps of 1000, one decimal under 10
function bytes(v) {
    const units = ["B", "kB", "MB", "GB", "TB"];
    let i = 0;
    while (v >= 999.5 && i < units.length - 1) {
        v /= 1000;
        i++;
    }
    return `${i > 0 && v < 9.95 ? v.toFixed(1) : Math.round(v)} ${units[i]}`;
}
