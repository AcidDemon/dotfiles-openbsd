.pragma library

// svg drawings of every style: launcher 760x560, notifications 600x560, lock and power 560x400, bar 64 high
let palette = {};
let ids = 0;

const V = n => palette[n];
// qt's svg does not read #aarrggbb
const paint = (attr, color) => {
    const c = String(color);
    return c.length === 9 ? `${attr}="#${c.slice(3)}" ${attr}-opacity="${parseInt(c.slice(1, 3), 16) / 255}"` : `${attr}="${c}"`;
};
const R = (x, y, w, h, r, f, e = "") => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${Math.min(r, h / 2, w / 2)}" ${paint("fill", f)} ${e}/>`;
const C = (x, y, r, f, e = "") => `<circle cx="${x}" cy="${y}" r="${r}" ${paint("fill", f)} ${e}/>`;
const P = (d, f, e = "") => `<path d="${d}" ${paint("fill", f)} ${e}/>`;
// narrow squeezes the letters, qt's svg knows no textLength; from 700 on qt would smear the variable font
const T = (x, y, s, str, f = V("text"), w = 600, a = "start", fam = "Archivo", narrow = 1) =>
    `<text transform="translate(${x} ${y}) scale(${narrow} 1)" font-size="${s}" font-weight="${fam === "Archivo" ? Math.min(w, 690) : w}" text-anchor="${a}" font-family="${fam}" ${paint("fill", f)}>${str}</text>`;
const MONO = "JetBrainsMono Nerd Font",
    SANS = "NotoSans Nerd Font";
const G = (x, y, s, cp, f) =>
    `<text x="${x}" y="${y + s * 0.36}" font-size="${s}" text-anchor="middle" font-family="Symbols Nerd Font" ${paint("fill", f)}>${String.fromCodePoint(cp)}</text>`;
const L = (x, y, w, h = 9, f = V("line")) => R(x, y, w, h, h / 2, f);
const stroke = (c, w = 2) => `${paint("stroke", c)} stroke-width="${w}"`;
// a function, as the palette changes with the theme
const edgeOf = () => stroke(V("edge"), 1.5);
const ICO = {
    power: 0xf0425,
    lock: 0xf033e,
    out: 0xf0343,
    sleep: 0xf04b2,
    hib: 0xf0717,
    boot: 0xf0709,
    wifi: 0xf05a9,
    bt: 0xf00af,
    bell: 0xf009a,
    search: 0xf0349,
    music: 0xf075a,
    prev: 0xf04ae,
    next: 0xf04ad,
    pause: 0xf03e4,
    cpu: 0xf0ee0,
    vol: 0xf057e,
    term: 0xf018d,
    chat: 0xf0361,
    grid: 0xf003b,
    clock: 0xf0954,
    moon: 0xf0594,
    folder: 0xf024b,
    panel: 0xf0bb2,
    rocket: 0xf0463,
    arrow: 0xf0054,
};
const HUE = ["blueA", "orange", "green", "purple", "yellow", "red"];
const pol = (cx, cy, r, d) => [cx + r * Math.cos((d * Math.PI) / 180), cy + r * Math.sin((d * Math.PI) / 180)].map(v => +v.toFixed(1));
function arc(cx, cy, r, a, b) {
    const [x1, y1] = pol(cx, cy, r, a),
        [x2, y2] = pol(cx, cy, r, b);
    return `M${x1} ${y1}A${r} ${r} 0 ${b - a > 180 ? 1 : 0} 1 ${x2} ${y2}`;
}
function wedge(cx, cy, r0, r1, a, b) {
    const p = [pol(cx, cy, r1, a), pol(cx, cy, r1, b), pol(cx, cy, r0, b), pol(cx, cy, r0, a)];
    const big = b - a > 180 ? 1 : 0;
    return `M${p[0]}A${r1} ${r1} 0 ${big} 1 ${p[1]}L${p[2]}A${r0} ${r0} 0 ${big} 0 ${p[3]}Z`;
}
function ticks(cx, cy, r, n, len, a = 0, b = 360, col = V("dim")) {
    let s = "";
    for (let i = 0; i <= n; i++) {
        const d = a + ((b - a) * i) / n,
            l = i % 5 ? len : len * 1.8;
        const [x1, y1] = pol(cx, cy, r, d),
            [x2, y2] = pol(cx, cy, r - l, d);
        s += `M${x1} ${y1}L${x2} ${y2}`;
    }
    return P(s, "none", stroke(col, 2) + ' opacity=".6"');
}
const app = (x, y, s, i, o = 1) => R(x, y, s, s, s * 0.26, V(HUE[i % 6]), `opacity="${o}"`);
const album = (x, y, s, r = 10) =>
    R(x, y, s, s, r, V("purple")) +
    P(
        `M${x + s * 0.1} ${y + s * 0.7}Q${x + s * 0.4} ${y + s * 0.1} ${x + s * 0.9} ${y + s * 0.35}`,
        "none",
        `stroke="${V("green")}" stroke-width="${s * 0.17}" stroke-linecap="round"`,
    );
function haze(cx, cy, rx, ry, o = 0.9, at = 0.62) {
    const id = "g" + ids++;
    return `<defs><radialGradient id="${id}"><stop offset="0" stop-color="${V("b00")}" stop-opacity="${o}"/><stop offset="${at}" stop-color="${V("b00")}" stop-opacity="${o * 0.86}"/><stop offset="1" stop-color="${V("b00")}" stop-opacity="0"/></radialGradient></defs><ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="url(#${id})"/>`;
}

// the chamfer family: plates with every corner cut at 45°, the two on the `\` deeper and lit
const cut = (x, y, w, h, d = 10, l = 4) => `M${x + l} ${y}H${x + w - d}L${x + w} ${y + d}V${y + h - l}L${x + w - l} ${y + h}H${x + d}L${x} ${y + h - d}V${y + l}Z`;
const cuts = (x, y, w, h, d = 10, c = V("acc")) =>
    P(`M${x + w - d + 3} ${y - 2}L${x + w + 2} ${y + d - 3}M${x - 2} ${y + h - d + 3}L${x + d - 3} ${y + h + 2}`, "none", stroke(c, 2));
const plate = (x, y, w, h, d = 10, l = 4, f = V("b00"), e = edgeOf()) => P(cut(x, y, w, h, d, l), f, e) + cuts(x, y, w, h, d);
// a row of slanted meter segments, the first `on` lit
function segs(x, y, n, h, on, c = V("acc"), gap = 6) {
    let a = "",
        b = "";
    for (let i = 0; i < n; i++) {
        const d = `M${x + i * gap} ${y}L${x + i * gap + h * 0.5} ${y + h}`;
        if (i < on) a += d;
        else b += d;
    }
    return (b ? P(b, "none", stroke(V("b03"), 2.2)) : "") + (a ? P(a, "none", stroke(c, 2.2)) : "");
}
const wire = (d, c = V("edge"), w = 2) => P(d, "none", stroke(c, w));
const pin = (x, y, c = V("edge")) => R(x - 3, y - 3, 6, 6, 0, V("b00"), stroke(c, 1.5));
// brackets round a selected thing, at its deep corners
const brackets = (x, y, w, h, c = V("acc")) => wire(`M${x + w - 14} ${y - 5}H${x + w - 6}L${x + w + 5} ${y + 6}V${y + 14}M${x + 14} ${y + h + 5}H${x + 6}L${x - 5} ${y + h - 6}V${y + h - 14}`, c);

const BAR = {
    // one continuous rail, black island in the middle, clock pill in accent at the far right
    classic(w) {
        const n = 5;
        let s = R(8, 5, w - 16, 36, 13, V("rail"), edgeOf()) + C(28, 23, 12, V("b02")) + G(28, 23, 14, ICO.power, V("purple"));
        s += R(48, 10, n * 34, 26, 13, V("b02")) + R(50, 12, 42, 22, 11, V("acc")) + G(71, 23, 15, ICO.term, V("onacc"));
        for (let i = 1; i < n; i++) s += C(80 + i * 30, 23, 5, V("dim"));
        const iw = 260;
        s +=
            R(w / 2 - iw / 2, 9, iw, 28, 14, V("island")) +
            G(w / 2 - iw / 2 + 18, 23, 14, ICO.music, V("green")) +
            L(w / 2 - iw / 2 + 34, 19, iw - 56, 8, V("islandtext"));
        s += R(w - 88, 9, 74, 28, 14, V("acc")) + T(w - 51, 29, 17, "21:27", V("onacc"), 700, "middle", MONO);
        const g = [70, 86, 118];
        let x = w - 94;
        g.forEach((v, i) => {
            x -= v;
            s += R(x, 10, v - 6, 26, 13, V("b02")) + C(x + 15, 23, 5.5, V(["yellow", "acc", "green"][i])) + L(x + 26, 19, v - 42, 8);
        });
        return s;
    },
    // three separate floating capsules
    capsule(w) {
        const lw = 250,
            rw = 250,
            cw = 390;
        const cap = (x, v) => R(x, 4, v, 38, 19, V("glass"), edgeOf());
        let s = cap(10, lw) + C(30, 23, 13, V("b02")) + G(30, 23, 14, ICO.power, V("purple")) + R(48, 9, 46, 28, 14, V("acc")) + G(71, 23, 16, ICO.term, V("onacc"));
        for (let i = 0; i < 4; i++) s += C(116 + i * 34, 23, 8, V(i == 2 ? "b04" : "dim"));
        const cx = w / 2 - cw / 2;
        s += cap(cx, cw) + C(cx + 20, 23, 14, V("purple")) + `<circle cx="${cx + 20}" cy="23" r="15" fill="none" ${stroke(V("acc"), 2.5)}/>`;
        s += T(w / 2, 31, 24, "21:27", V("text"), 300, "middle", SANS);
        s += L(cx + 46, 19, 86, 8) + [0, 1, 2].map(i => G(cx + cw - 72 + i * 26, 23, 15, [ICO.prev, ICO.pause, ICO.next][i], V("green"))).join("");
        const rx = w - 10 - rw;
        s += cap(rx, rw);
        for (let i = 0; i < 3; i++)
            s +=
                C(rx + 21 + i * 68, 23, 11, "none", stroke(V("acc"), 3)) + C(rx + 21 + i * 68, 23, 4, V(["yellow", "acc", "orange"][i])) + L(rx + 38 + i * 68, 19, 24, 8);
        s += C(w - 30, 23, 13, V("b02")) + G(w - 30, 23, 15, ICO.bell, V("text"));
        return s;
    },
    // a centred dock that stops well short of the screen edges, wells, thin large clock
    launchpad(w) {
        const d = w * 0.7,
            x = (w - d) / 2;
        let s = R(x, 2, d, 42, 10, V("glass"), edgeOf());
        const well = (a, v) => R(a, 7, v, 32, 8, V("well"), edgeOf());
        s += well(x + 6, 222) + G(x + 22, 23, 15, ICO.power, V("purple")) + R(x + 38, 11, 44, 24, 8, V("acc")) + G(x + 60, 23, 15, ICO.term, V("onacc"));
        for (let i = 0; i < 4; i++) s += R(x + 96 + i * 32, 16, 15, 14, 4, V(i == 2 ? "b04" : "dim"));
        s += well(x + 236, 122) + [0, 1].map(i => R(x + 250 + i * 56, 16, 14, 14, 3, V(["green", "purple"][i])) + L(x + 268 + i * 56, 19, 26, 8)).join("");
        s += T(w / 2, 35, 36, "21:27", V("text"), 200, "middle", MONO);
        const r = x + d;
        s += well(r - 190, 184) + G(r - 174, 23, 15, ICO.vol, V("yellow")) + R(r - 158, 20, 56, 7, 4, V("b04")) + R(r - 158, 20, 36, 7, 4, V("acc"));
        s += app(r - 88, 14, 18, 0) + app(r - 62, 14, 18, 2) + app(r - 36, 14, 18, 3) + G(w / 2 - 76, 23, 17, ICO.bell, V("text")) + L(w / 2 + 70, 19, 74, 8);
        return s;
    },
    // half dial hanging in the middle, an engraved scale line, round gauges
    orrery(w) {
        const m = w / 2,
            rr = 88;
        let s = P(`M0 23H${w}`, "none", stroke(V("tick"), 2)),
            t = "";
        for (let x = 12; x < w; x += 20) t += `M${x} ${x % 100 == 12 ? 14 : 18}V${x % 100 == 12 ? 32 : 28}`;
        s += P(t, "none", stroke(V("tick"), 2));
        const pill = (x, v) => R(x, 5, v, 36, 18, V("b00"), edgeOf());
        s += C(24, 23, 18, V("b00"), edgeOf()) + G(24, 23, 17, ICO.power, V("purple"));
        const gauge = (x, c, p) => C(x, 23, 12, "none", stroke(V("b04"), 3)) + P(arc(x, 23, 12, -90, -90 + p), "none", stroke(V("acc"), 3.5)) + C(x, 23, 4.5, V(c));
        s += pill(50, 172) + gauge(70, "green", 80);
        s += gauge(126, "purple", 210) + gauge(182, "orange", 170) + [0, 1].map(i => L(88 + i * 56, 19, 18, 8)).join("");
        s +=
            pill(w - 180, 168) +
            gauge(w - 160, "yellow", 220) +
            L(w - 142, 19, 24, 8) +
            gauge(w - 96, "acc", 260) +
            C(w - 60, 23, 10, V("blueA")) +
            C(w - 32, 23, 10, V("green"));
        s +=
            pill(m - 340, 220) +
            C(m - 320, 23, 13, V("b03")) +
            G(m - 320, 23, 15, ICO.music, V("green")) +
            L(m - 300, 19, 90, 8) +
            C(m - 146, 23, 12, V("acc")) +
            G(m - 146, 23, 14, ICO.pause, V("onacc"));
        s += pill(m + 124, 216);
        const ax = m + 146;
        s += P(`M${m + rr - 8} 23H${ax}`, "none", stroke(V("acc"), 3)) + C(ax, 23, 16, V("b00"), stroke(V("acc"), 3.5)) + G(ax, 23, 16, ICO.term, V("text"));
        for (let i = 0; i < 4; i++)
            s += C(ax + 44 + i * 38, 23, 13, V("b03")) + G(ax + 44 + i * 38, 23, 14, [ICO.folder, ICO.chat, ICO.grid, ICO.music][i], V(i == 2 ? "dim" : "text"));
        const dr = 112,
            cy = 60 - dr;
        s += C(m, cy, dr, V("dial"), stroke(V("b04"), 2)) + ticks(m, cy, dr - 5, 60, 5, 0, 360);
        return s + T(m, 29, 28, "21:27", V("text"), 750, "middle") + L(m - 22, 38, 44, 6, V("dim"));
    },
    // solid tabs grown from the top edgeOf() with inverted shoulders
    sidecar(w) {
        const f = V("crust");
        const tab = (x, v, l, r) =>
            P(
                `M${x - (l ? 14 : 0)} 0${l ? `Q${x} 0 ${x} 14V28Q${x} 42 ${x + 14} 42` : `V42`}H${x + v - (r ? 14 : 0)}${r ? `Q${x + v} 42 ${x + v} 28V14Q${x + v} 0 ${x + v + 14} 0` : "V0"}Z`,
                f,
            );
        let s = R(0, 0, w, 4, 0, f);
        const a = 230,
            c = 540,
            b = 240,
            x = w / 2 - c / 2;
        s +=
            tab(0, a, 0, 1) +
            tab(x, c, 1, 1) +
            tab(w - b, b, 1, 0) +
            G(22, 21, 18, ICO.power, V("purple")) +
            [0, 1, 2].map(i => R(46 + i * 58, 14, 14, 14, 3, V(["green", "purple", "orange"][i])) + L(64 + i * 58, 17, 22, 8)).join("");
        s +=
            P(`M${x + 8} 42Q${x + 18} 42 ${x + 18} 32V16Q${x + 18} 6 ${x + 28} 6H${x + 72}Q${x + 82} 6 ${x + 82} 16V32Q${x + 82} 42 ${x + 92} 42Z`, V("acc")) +
            G(x + 50, 23, 19, ICO.term, V("onacc"));
        for (let i = 0; i < 3; i++) s += G(x + 112 + i * 44, 21, 16, [ICO.folder, ICO.chat, ICO.grid][i], V(i == 2 ? "dim" : "text"));
        s += album(x + 350, 7, 28, 6) + L(x + 388, 12, 74, 8, V("text")) + L(x + 388, 25, 50, 7);
        s += T(w / 2 + 14, 30, 25, "21:27", V("text"), 800, "middle", "Archivo", 0.85);
        const q = w - b;
        s +=
            R(q + 16, 14, 14, 14, 4, V("yellow")) +
            L(q + 34, 17, 30, 8) +
            R(q + 16, 36, 48, 4, 2, V("acc")) +
            app(q + 84, 12, 18, 0) +
            app(q + 112, 12, 18, 2) +
            app(q + 140, 12, 18, 3) +
            G(w - 22, 21, 18, ICO.bell, V("text"));
        return s;
    },
    // machined plates on wires, the clock a `\` parallelogram the plates beside it step into
    chamfer(w) {
        const m = w / 2,
            a = m - 330;
        const pl = (x, v) => plate(x, 6, v, 34);
        let s = wire(`M338 23H${a - 40}L${a - 30} 33H${a}`) + wire(`M${m + 190} 23H${m + 230}L${m + 240} 13H${w - 380}`) + pin(a - 2, 33) + pin(w - 382, 13);
        s += pl(10, 36) + G(28, 23, 15, ICO.power, V("purple"));
        s += pl(52, 150) + P(cut(58, 10, 56, 26, 7, 2), V("acc")) + G(74, 23, 14, ICO.term, V("onacc")) + L(86, 19, 20, 8, V("onacc"));
        s += [ICO.panel, ICO.chat, ICO.grid].map((g, i) => G(134 + i * 22, 23, 13, g, V(i == 2 ? "dim" : "text"))).join("");
        s += pl(208, 130) + ["green", "purple", "orange"].map((c, i) => C(224 + i * 40, 23, 6, V(c)) + L(234 + i * 40, 19, 18, 8, V("text"))).join("");
        s += P(`M${a + 4} 6H${m - 101}L${m - 67} 40H${a + 10}L${a} 30V10Z`, V("b00"), edgeOf()) + wire(`M${a - 2} 33L${a + 7} 42`, V("acc"));
        s += P(cut(a + 8, 11, 24, 24, 5, 2), V("b02")) + G(a + 20, 23, 13, ICO.music, V("green")) + L(a + 42, 18, 110, 10, V("text"));
        s += G(m - 170, 23, 12, ICO.prev, V("green")) + P(cut(m - 152, 10, 26, 26, 6, 2), V("acc")) + G(m - 139, 23, 13, ICO.pause, V("onacc")) + G(m - 110, 23, 12, ICO.next, V("green"));
        s += P(`M${m - 95} 6H${m + 61}L${m + 95} 40H${m - 61}Z`, V("b00"), edgeOf()) + wire(`M${m - 88} 6H${m + 56}`, V("acc"), 3);
        s += T(m - 22, 32, 23, "21:27", V("text"), 600, "middle", MONO) + wire(`M${m + 24} 12L${m + 34} 34`, V("dim"), 1.5) + L(m + 40, 13, 16, 6, V("acc")) + L(m + 40, 25, 26, 7);
        s += P(`M${m + 67} 6H${m + 180}L${m + 190} 16V36L${m + 186} 40H${m + 101}Z`, V("b00"), edgeOf()) + wire(`M${m + 183} 4L${m + 192} 13`, V("acc"));
        s += G(m + 130, 23, 14, ICO.bell, V("text")) + G(m + 162, 23, 13, ICO.panel, V("purple"));
        s += pl(w - 380, 120) + G(w - 362, 23, 14, ICO.wifi, V("acc")) + L(w - 344, 19, 70, 8, V("text"));
        s += pl(w - 254, 100) + G(w - 236, 23, 13, ICO.vol, V("yellow")) + L(w - 220, 19, 22, 8, V("text")) + C(w - 188, 23, 6, V("orange")) + L(w - 178, 19, 20, 8, V("text"));
        s += pl(w - 148, 60) + R(w - 136, 16, 8, 14, 2, V("green")) + L(w - 122, 19, 24, 8, V("text"));
        s += pl(w - 82, 72) + app(w - 72, 14, 16, 0) + app(w - 50, 14, 16, 3) + app(w - 28, 14, 16, 4);
        return s;
    },
    // solid islands cut on the `/` lean, apart on the wallpaper; the time between accent slashes
    slash(w) {
        const m = w / 2;
        const isl = (x, v) => P(`M${x + 16} 10H${x + v + 2}L${x + v - 12} 43H${x - 2}Z`, V("crust"), 'opacity=".35"') + P(`M${x + 14} 7H${x + v}L${x + v - 14} 40H${x}Z`, V("b00"), edgeOf());
        const meter = (x, c) => wire(`M${x} 30L${x + 6} 17`, V(c), 2.5);
        let s = isl(10, 52) + G(37, 23, 15, ICO.power, V("purple"));
        s += isl(72, 200) + ["green", "purple", "orange"].map((c, i) => C(98 + i * 58, 23, 6, V(c)) + meter(110 + i * 58, c) + L(122 + i * 58, 19, 18, 8, V("text"))).join("");
        s += isl(m - 340, 236) + G(m - 312, 23, 14, ICO.music, V("green")) + L(m - 294, 18, 130, 10, V("text")) + R(m - 294, 31, 74, 2, 1, V("acc")) + G(m - 140, 23, 13, ICO.pause, V("acc"));
        s += wire(`M${m - 104} 40L${m - 90} 7M${m - 96} 40L${m - 82} 7M${m + 92} 40L${m + 106} 7M${m + 100} 40L${m + 114} 7`, V("acc"), 3);
        s += isl(m - 84, 176) + T(m - 26, 33, 25, "21:27", V("text"), 300, "middle", SANS) + L(m + 22, 19, 34, 8, V("text")) + G(m + 72, 23, 13, ICO.bell, V("text"));
        s += isl(m + 126, 176) + wire(`M${m + 146} 30L${m + 152} 17`, V("acc"), 3) + G(m + 166, 23, 13, ICO.term, V("acc")) + L(m + 178, 19, 26, 8, V("text"));
        s += [ICO.panel, ICO.chat, ICO.grid].map((g, i) => G(m + 222 + i * 22, 23, 13, g, V(i == 2 ? "dim" : "text"))).join("");
        s += isl(w - 470, 160) + G(w - 444, 23, 14, ICO.wifi, V("acc")) + L(w - 428, 19, 90, 8, V("text"));
        s += isl(w - 300, 106) + G(w - 274, 23, 13, ICO.vol, V("yellow")) + meter(w - 262, "yellow") + L(w - 250, 19, 22, 8, V("text"));
        s += isl(w - 186, 176) + R(w - 160, 16, 8, 14, 2, V("green")) + meter(w - 148, "green") + L(w - 136, 19, 22, 8, V("text")) + app(w - 104, 14, 16, 0) + app(w - 82, 14, 16, 3) + app(w - 60, 14, 16, 4);
        return s;
    },
};

const LAUNCH = {
    drawer() {
        let s = P("M96 560C172 548 194 470 194 370V96Q194 64 226 64H534Q566 64 566 96V370C566 470 588 548 664 560Z", V("sheet"), stroke(V("b04"), 2));
        s += R(226, 82, 308, 30, 15, V("b02")) + R(228, 84, 66, 26, 13, V("acc")) + [0, 1, 2, 3].map(i => L(308 + i * 56, 93, 36, 8)).join("");
        s += R(214, 124, 332, 36, 10, V("b02")) + G(234, 142, 18, ICO.search, V("acc")) + T(252, 149, 21, "fi", V("text"), 600, "start", MONO);
        for (let i = 0; i < 7; i++) {
            const y = 172 + i * 41;
            if (!i) s += R(210, y, 340, 38, 9, V("acc"));
            s +=
                app(220, y + 7, 24, i) +
                L(256, y + 14, [150, 120, 170, 130, 90, 100, 130][i], 10, i ? V("text") : V("onacc")) +
                (i % 2 ? "" : L(480, y + 15, 56, 8, i ? V("line") : V("onacc")));
        }
        for (let i = 0; i < 8; i++) s += app(206 + i * 45, 502, 30, i + 2);
        return s;
    },
    capsule() {
        let s =
            R(80, 58, 600, 74, 37, V("glass"), edgeOf()) +
            G(120, 95, 32, ICO.search, V("acc")) +
            T(152, 109, 42, "fi", V("text"), 300, "start", SANS) +
            R(190, 74, 3, 42, 1, V("acc")) +
            R(490, 76, 74, 38, 19, V("acc")) +
            G(527, 95, 20, ICO.grid, V("onacc")) +
            [0, 1, 2].map(i => C(588 + i * 30, 95, 8, V("dim"))).join("");
        s += R(92, 148, 576, 352, 34, V("glass"), edgeOf()) + R(104, 160, 552, 48, 24, V("acc"));
        for (let i = 0; i < 6; i++) {
            const y = 160 + i * 46;
            s +=
                C(132, y + 24, 14, V(HUE[i])) +
                L(162, y + 19, [190, 150, 210, 170, 110, 140][i], 11, i ? V("text") : V("onacc")) +
                L(580 - [0, 60, 30, 0, 20, 40][i], y + 20, [60, 120, 90, 60, 80, 100][i], 8, i ? V("line") : V("onacc"));
        }
        for (let i = 0; i < 8; i++) s += C(134 + i * 42, 466, 15, V("b02")) + C(134 + i * 42, 466, 9, V(HUE[(i + 1) % 6]));
        return s;
    },
    launchpad() {
        let s =
            haze(380, 280, 380, 350, 0.95, 0.84) +
            G(322, 64, 36, ICO.grid, V("acc")) +
            T(352, 88, 78, "fi", V("text"), 200, "start", MONO) +
            R(450, 26, 4, 70, 1, V("acc"));
        const lit = [2, 9, 12, 14, 19, 21, 22, 26, 28];
        const X = i => 62 + i * 70 + (i > 2 ? 24 : 0) + (i > 5 ? 24 : 0);
        [0, 3, 6].forEach((c, k) => (s += L(X(c), 122, [80, 60, 90][k], 9, V("text"))));
        for (let j = 0; j < 4; j++)
            for (let i = 0; i < 9; i++) {
                const n = j * 9 + i,
                    on = lit.includes(n),
                    x = X(i),
                    y = 146 + j * 78;
                if (n == 22) s += R(x - 10, y - 9, 66, 78, 12, V("b03"), stroke(V("acc"), 3));
                s += app(x, y, 46, n + j, on ? 1 : 0.24) + (on ? L(x + 4, y + 52, 38, 7, V("text")) : "");
            }
        s += R(186, 474, 388, 66, 14, V("well2"), edgeOf());
        for (let i = 0; i < 7; i++) s += app(202 + i * 52, 486, 42, i + 1);
        return s;
    },
    orrery() {
        const cx = 300,
            cy = 280;
        let s = haze(400, 280, 358, 310, 0.97);
        s +=
            `<circle cx="${cx}" cy="${cy}" r="236" fill="none" ${stroke(V("tick2"), 2)}/>` +
            C(cx, cy, 102, V("dial"), stroke(V("b04"), 2)) +
            ticks(cx, cy, 160, 72, 8, -110, 110) +
            G(cx, cy - 46, 22, ICO.search, V("dim")) +
            T(cx, cy + 18, 54, "fi", V("text"), 300, "middle", MONO) +
            L(cx - 30, cy + 42, 60, 8);
        for (let i = 0; i < 5; i++) {
            const a = 128 + i * 25;
            s += P(wedge(cx, cy, 112, i == 4 ? 162 : 150, a + 1.5, a + 23.5), V(i == 4 ? "acc" : "b03"));
            const [x, y] = pol(cx, cy, 132, a + 12.5);
            s += G(x, y, 20, [ICO.cpu, ICO.chat, ICO.folder, ICO.panel, ICO.grid][i], V(i == 4 ? "onacc" : "text"));
        }
        for (let i = 0; i < 8; i++) {
            const [x, y] = pol(cx, cy, 236, 122 + i * 16.5);
            s += C(x, y, 20, V("b00"), edgeOf()) + C(x, y, 12, V(HUE[i % 6]));
        }
        s +=
            P(`M${cx + 102} ${cy}H${cx + 206}`, "none", stroke(V("acc"), 4)) +
            C(cx + 108, cy, 6, V("acc")) +
            C(cx + 236, cy, 31, V("b00"), stroke(V("acc"), 5)) +
            app(cx + 222, cy - 14, 28, 0);
        s += T(cx + 282, cy - 2, 30, "Files", V("text"), 750) + L(cx + 282, cy + 13, 110, 9);
        [
            [16, 118, 1],
            [30, 104, 0.85],
            [43, 84, 0.6],
            [-16, 100, 0.8],
            [-30, 80, 0.5],
        ].forEach(([a, w, o], i) => {
            const [x, y] = pol(cx, cy, 236, a);
            s += `<g opacity="${o}">` + C(x, y, 17, V("b02")) + C(x, y, 11, V(HUE[i + 1])) + L(x + 28, y - 5, w, 10, V("text")) + "</g>";
        });
        return s;
    },
    sidecar() {
        let s = P("M0 0H664Q690 0 690 26V534Q690 560 664 560H0Z", V("b00"), edgeOf()) + R(0, 0, 286, 560, 0, V("mantle")) + R(0, 0, 58, 560, 0, V("crust"));
        for (let i = 0; i < 4; i++) s += G(29, 34 + i * 48, 22, [ICO.grid, ICO.panel, ICO.folder, ICO.chat][i], V(i ? "dim" : "acc"));
        for (let i = 0; i < 6; i++) s += app(16, 246 + i * 42, 26, i + 1);
        s +=
            G(84, 36, 20, ICO.search, V("dim")) +
            T(104, 44, 25, "fi", V("text"), 600, "start", MONO) +
            P("M70 78Q70 66 82 66H274Q286 66 286 54V124Q286 112 274 112H82Q70 112 70 100Z", V("acc"));
        for (let i = 0; i < 10; i++) {
            const y = 66 + i * 48;
            s += app(82, y + 10, 26, i) + L(120, y + 18, [100, 84, 120, 96, 70, 76, 110, 90, 60, 98][i], 10, i ? V("text") : V("onacc"));
        }
        s +=
            R(314, 34, 92, 92, 22, V("text")) +
            G(360, 80, 58, ICO.folder, V("blueA")) +
            T(426, 108, 98, "Files", V("text"), 800, "start", "Archivo", 0.83) +
            L(314, 158, 180, 11) +
            L(314, 180, 250, 11);
        for (let i = 0; i < 4; i++)
            s += R(314, 226 + i * 50, 42, 26, 6, V("b02")) + L(370, 234 + i * 50, [90, 120, 70, 100][i], 10, V("text")) + L(530, 234 + i * 50, [110, 80, 126, 90][i], 9);
        return s + R(314, 498, 110, 40, 10, V("b02"), stroke(V("acc"), 3)) + L(342, 514, 54, 9, V("text")) + R(436, 498, 90, 40, 10, V("b02")) + L(456, 514, 50, 9);
    },
    // a search plate dropped from the bar's clock, the list on a wire spine, the selected app's detail beside it
    chamfer() {
        let s = wire("M380 0V20", V("acc")) + pin(380, 4, V("acc"));
        s += plate(14, 30, 124, 40, 10, 4) + P(cut(20, 36, 48, 28, 6, 2), V("acc")) + G(32, 50, 13, ICO.grid, V("onacc")) + L(44, 46, 18, 8, V("onacc")) + L(78, 46, 48, 8);
        s += plate(150, 20, 450, 56, 22, 6) + G(178, 48, 20, ICO.search, V("acc")) + T(196, 59, 30, "fi", V("text"), 500, "start", MONO) + R(236, 34, 3, 30, 1, V("acc")) + L(520, 44, 48, 9);
        s += plate(612, 30, 128, 40, 10, 4) + [0, 1, 2, 3].map(i => app(622 + i * 28, 40, 20, i + 1)).join("");
        s += P(cut(170, 92, 330, 452, 18, 6), V("b00"), edgeOf()) + cuts(170, 92, 330, 452, 18);
        s += wire("M188 104V530");
        for (let i = 0; i < 8; i++) {
            const y = 108 + i * 53,
                on = !i;
            s += wire(`M188 ${y + 21}H206`, V(on ? "acc" : "edge")) + pin(188, y + 21, V(on ? "acc" : "edge"));
            s += P(cut(206, y, 280, 44, 8, 3), V(on ? "b03" : "b02"), on ? stroke(V("acc"), 2) : "");
            s += app(218, y + 10, 24, i) + L(254, y + 13, [90, 110, 80, 120, 96, 70, 60, 84][i], 10, V("text")) + (i % 3 == 2 ? "" : L(410, y + 18, 62, 7));
        }
        s += brackets(206, 108, 280, 44) + wire("M486 129H512", V("acc")) + pin(512, 129, V("acc"));
        s += plate(512, 92, 232, 250, 18, 6);
        s += L(532, 116, 84, 7, V("acc")) + app(532, 138, 56, 0) + L(602, 146, 90, 13, V("text")) + L(602, 170, 110, 8);
        s += L(532, 214, 190, 9, V("text")) + L(532, 234, 60, 7, V("dim")) + R(532, 254, 50, 20, 3, V("b02"), edgeOf()) + R(588, 254, 90, 20, 3, V("b02"), edgeOf());
        s += P(cut(648, 296, 78, 28, 6, 2), V("b02"), edgeOf()) + L(664, 306, 46, 8, V("text"));
        return s;
    },
};

const toggle = (x, y, w, h, r, on, ic) =>
    R(x, y, w, h, r, V(on ? "acc" : "b02")) +
    G(x + 20, y + h / 2, 19, ic, V(on ? "onacc" : "text")) +
    (w > 70 ? L(x + 38, y + h / 2 - 4, w - 62, 8, V(on ? "onacc" : "line")) : "");
const slider = (x, y, w, h, p, c = "acc") => R(x, y, w, h, h / 2, V("b03")) + R(x, y, w * p, h, h / 2, V(c));
const month = (x, y, w, h, today = 7) => {
    let s = "";
    for (let i = 0; i < 28; i++) {
        const cx = x + (w * ((i % 7) + 0.5)) / 7,
            cy = y + (h * (Math.floor(i / 7) + 0.5)) / 4;
        s += i == today ? R(cx - w / 16, cy - h / 10, w / 8, h / 5, 5, V("acc")) : C(cx, cy, Math.min(w / 44, 5), V("dim"));
    }
    return s;
};
const note = (x, y, w, h, r, i, f = "b02", e = "") =>
    R(x, y, w, h, r, V(f), e) + app(x + 12, y + (h - 28) / 2, 28, i) + L(x + 52, y + h / 2 - 13, w * 0.36, 10, V("text")) + L(x + 52, y + h / 2 + 5, w * 0.56, 8);

const NOTIF = {
    classic() {
        let s = P("M600 4H296Q268 4 268 32V516Q268 544 296 544H600Z", V("sheet"), stroke(V("b04"), 2));
        [0, 1, 2, 3, 4, 5].forEach(
            i => (s += toggle(282 + (i % 2) * 154, 18 + Math.floor(i / 2) * 42, 146, 36, 18, i < 2, [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon, ICO.panel][i])),
        );
        s += slider(282, 152, 300, 18, 0.7, "green") + C(492, 161, 11, V("knob")) + slider(282, 180, 300, 18, 0.6) + C(462, 189, 11, V("knob"));
        s +=
            R(282, 210, 300, 56, 8, V("b02")) +
            album(290, 218, 40, 6) +
            L(342, 226, 100, 10, V("text")) +
            L(342, 244, 70, 8) +
            [0, 1, 2].map(i => G(506 + i * 26, 238, 18, [ICO.prev, ICO.pause, ICO.next][i], V("text"))).join("");
        for (let i = 0; i < 3; i++) s += note(282, 278 + i * 54, 300, 48, 6, [1, 0, 5][i], "mantle") + R(282, 278 + i * 54, 5, 48, 0, V(i ? "acc" : "red"));
        return s + R(282, 446, 34, 24, 6, V("acc")) + R(282, 476, 34, 24, 6, V("b02")) + R(282, 506, 34, 24, 6, V("b02")) + month(326, 442, 256, 94);
    },
    capsule() {
        const cap = (y, h, r = h / 2, e = edgeOf()) => R(176, y, 410, h, r, V("glass"), e);
        let s =
            cap(10, 58) +
            C(206, 39, 21, V("b03")) +
            T(206, 47, 23, "6", V("acc"), 400, "middle", SANS) +
            T(244, 48, 27, "Montag", V("text"), 300, "start", SANS) +
            R(478, 22, 56, 34, 17, V("acc")) +
            G(506, 39, 18, ICO.bell, V("onacc")) +
            G(560, 39, 18, ICO.clock, V("text"));
        s +=
            cap(78, 72) +
            [0, 1, 2, 3, 4, 5]
                .map(
                    i =>
                        C(212 + i * 67.5, 114, 24, V([0, 1, 4].includes(i) ? "acc" : "b03")) +
                        G(212 + i * 67.5, 114, 22, [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.vol, ICO.panel][i], V([0, 1, 4].includes(i) ? "onacc" : "text")),
                )
                .join("");
        s +=
            R(176, 160, 200, 40, 20, V("glass"), edgeOf()) +
            R(180, 164, 136, 32, 16, V("green")) +
            R(386, 160, 200, 40, 20, V("glass"), edgeOf()) +
            R(390, 164, 116, 32, 16, V("acc"));
        s +=
            cap(210, 64) +
            C(210, 242, 24, V("purple"), stroke(V("acc"), 3)) +
            L(246, 228, 120, 11, V("text")) +
            L(246, 247, 84, 8) +
            C(528, 242, 20, V("acc")) +
            G(528, 242, 20, ICO.pause, V("onacc")) +
            G(490, 242, 18, ICO.prev, V("text")) +
            G(566, 242, 18, ICO.next, V("text"));
        s +=
            note(176, 292, 410, 56, 28, 1, "glass", stroke(V("red"), 3)) +
            note(176, 358, 410, 56, 28, 0, "glass", edgeOf()) +
            note(176, 424, 410, 56, 28, 5, "glass", edgeOf()) +
            note(176, 490, 410, 50, 25, 2, "glass", edgeOf());
        return s;
    },
    dayboard() {
        const b = (x, y, w, h, e = edgeOf()) => R(x, y, w, h, 10, V("glass"), e);
        let s =
            b(132, 12, 336, 92) +
            G(160, 58, 28, ICO.bell, V("acc")) +
            T(184, 84, 72, "21:27", V("text"), 200, "start", MONO, 0.91) +
            L(398, 42, 54, 9, V("text")) +
            L(398, 62, 40, 8);
        s +=
            R(10, 118, 66, 20, 10, V("b02")) +
            b(10, 146, 112, 134) +
            month(16, 154, 100, 118) +
            R(10, 294, 56, 20, 10, V("b02")) +
            b(10, 322, 112, 138) +
            [0, 1, 2, 3].map(i => C(26, 344 + i * 30, 7, i == 3 ? V("acc") : "none", stroke(V("acc"), 2)) + L(42, 340 + i * 30, [64, 50, 58, 40][i], 8)).join("");
        s +=
            R(132, 118, 70, 20, 10, V("b02")) +
            b(132, 146, 162, 130, stroke(V("acc"), 3)) +
            P("M132 156Q132 146 142 146H284Q294 146 294 156V176H132Z", V("red")) +
            L(146, 157, 80, 8, V("onacc")) +
            T(146, 212, 30, "Tea", V("text"), 400, "start", MONO) +
            L(146, 228, 120, 9) +
            R(146, 246, 60, 20, 6, V("b03"));
        s +=
            R(306, 118, 70, 20, 10, V("b02")) +
            b(306, 146, 162, 158) +
            L(320, 166, 70, 12, V("text")) +
            R(320, 190, 130, 28, 6, V("b02")) +
            R(320, 226, 130, 28, 6, V("b02")) +
            R(320, 266, 52, 22, 6, V("b03")) +
            R(380, 266, 70, 22, 6, V("b03"));
        s +=
            b(132, 290, 162, 62) +
            app(144, 306, 28, 2) +
            L(182, 308, 90, 10, V("text")) +
            L(182, 326, 70, 8) +
            b(306, 318, 162, 88) +
            app(318, 332, 28, 5) +
            L(356, 340, 90, 10, V("text")) +
            L(318, 376, 120, 8);
        s +=
            R(480, 118, 70, 20, 10, V("b02")) +
            b(480, 146, 110, 190) +
            album(480, 146, 110, 10) +
            L(492, 270, 74, 10, V("text")) +
            slider(492, 290, 86, 6, 0.5) +
            C(535, 316, 13, V("acc")) +
            G(535, 316, 14, ICO.pause, V("onacc")) +
            b(480, 350, 110, 110) +
            T(535, 408, 38, "0:00", V("text"), 300, "middle", MONO) +
            R(490, 428, 40, 18, 6, V("b03")) +
            R(538, 428, 40, 18, 6, V("b03"));
        s +=
            b(132, 478, 336, 60) +
            R(142, 488, 70, 40, 8, V("acc")) +
            G(177, 508, 22, ICO.wifi, V("onacc")) +
            R(218, 488, 70, 40, 8, V("acc")) +
            G(253, 508, 22, ICO.bt, V("onacc")) +
            R(294, 488, 48, 40, 8, V("b02")) +
            G(318, 508, 20, ICO.moon, V("text")) +
            slider(354, 494, 100, 9, 0.6) +
            slider(354, 514, 100, 9, 0.7);
        return s;
    },
    orrery() {
        const cx = 600,
            cy = 280;
        let s =
            haze(600, 280, 340, 320, 0.95) +
            `<circle cx="${cx}" cy="${cy}" r="308" fill="none" ${stroke(V("tick2"), 2)}/>` +
            C(cx, cy, 116, V("dial"), stroke(V("b04"), 2)) +
            T(554, 296, 62, "6", V("text"), 500, "middle") +
            R(518, 316, 66, 22, 11, V("b03"));
        const seg = [
            [104, 0],
            [127, 0],
            [150, 0],
            [196, 1],
            [219, 1],
            [242, 0],
        ];
        seg.forEach(([a, on], i) => {
            s += P(wedge(cx, cy, 126, 204, a + 1.5, a + 21.5), V(on ? "acc" : "b02"), on ? "" : edgeOf());
            const [x, y] = pol(cx, cy, 166, a + 11.5);
            s += G(x, y, 27, [ICO.panel, ICO.moon, ICO.bell, ICO.wifi, ICO.bt, ICO.lock][i], V(on ? "onacc" : "text"));
        });
        s +=
            P(arc(cx, cy, 216, 197, 242), "none", stroke(V("acc"), 7) + ' stroke-linecap="round"') +
            P(arc(cx, cy, 216, 106, 170), "none", stroke(V("b04"), 7) + ' stroke-linecap="round"') +
            P(arc(cx, cy, 216, 106, 146), "none", stroke(V("green"), 7) + ' stroke-linecap="round"');
        s +=
            R(22, 230, 296, 100, 26, V("sheet"), edgeOf()) +
            P(`M318 280H484`, "none", stroke(V("acc"), 4)) +
            C(484, 280, 6, V("acc")) +
            T(46, 270, 30, "Mara", V("text"), 750) +
            L(46, 284, 160, 9) +
            R(46, 302, 66, 18, 9, V("b03"), stroke(V("acc"), 2)) +
            R(120, 302, 80, 18, 9, V("b03")) +
            C(292, 280, 33, V("b00"), stroke(V("acc"), 5)) +
            app(277, 265, 30, 0);
        [
            [196, 1],
            [211.5, 3],
            [163.5, 5],
            [149, 2],
            [134.5, 4],
        ].forEach(([a, h], i) => {
            const [x, y] = pol(cx, cy, 308, a);
            s +=
                i == 1
                    ? R(x - 190, y - 25, 196, 50, 25, V("sheet"), edgeOf()) +
                      L(x - 168, y - 12, 90, 10, V("text")) +
                      L(x - 168, y + 6, 60, 8) +
                      C(x, y, 27, V("purple"), stroke(V("green"), 4))
                    : `<g opacity="${i > 3 ? 0.8 : 1}">` +
                      R(x - 178, y - 19, 178, 38, 19, V("sheet"), edgeOf()) +
                      L(x - 158, y - 9, 84, 9, V(i ? "text" : "red")) +
                      L(x - 158, y + 5, 110, 7) +
                      C(x, y, 21, V("b00"), stroke(V(i ? "b04" : "red"), 2.5)) +
                      C(x, y, 12, V(HUE[h])) +
                      "</g>";
        });
        return s;
    },
    sidecar() {
        let s =
            P("M600 0H36Q14 0 14 22V388Q14 410 36 410H320V514Q320 536 342 536H600Z", V("b00"), edgeOf()) +
            P("M300 0H600V536H322Q300 536 300 514Z", V("mantle")) +
            R(544, 0, 56, 536, 0, V("crust")) +
            [0, 1, 2, 3].map(i => G(572, 34 + i * 46, 22, [ICO.bell, ICO.clock, ICO.moon, ICO.vol][i], V(i ? "dim" : "acc"))).join("") +
            [0, 1, 2, 3].map(i => app(559, 236 + i * 42, 26, i)).join("");
        s +=
            [0, 1, 2, 3, 4]
                .map(
                    i =>
                        R(314 + i * 45, 18, 38, 36, 8, V(i < 2 ? "acc" : "b02")) +
                        G(333 + i * 45, 36, 19, [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon][i], V(i < 2 ? "onacc" : "text")),
                )
                .join("") +
            slider(314, 68, 216, 9, 0.6) +
            slider(314, 88, 216, 9, 0.7);
        s +=
            P("M300 112Q300 124 312 124H518Q530 124 530 136V164Q530 176 518 176H312Q300 176 300 188Z", V("acc")) +
            app(318, 136, 28, 1) +
            L(358, 138, 70, 11, V("onacc")) +
            L(358, 156, 110, 8, V("onacc"));
        for (let i = 0; i < 5; i++)
            s +=
                app(318, 202 + i * 60, 28, [0, 5, 2, 3, 4][i]) +
                L(358, 204 + i * 60, [80, 120, 130, 70, 96][i], 11, V("text")) +
                L(358, 222 + i * 60, [140, 100, 120, 130, 80][i], 8);
        s +=
            R(40, 34, 82, 82, 20, V("text")) +
            C(81, 75, 30, V("b00")) +
            P("M81 56V75L94 82", "none", stroke(V("text"), 4)) +
            T(138, 108, 96, "Tea", V("text"), 800, "start", "Archivo", 0.72) +
            L(40, 138, 110, 10) +
            R(40, 168, 236, 54, 4, V("mantle")) +
            R(40, 168, 6, 54, 0, V("red")) +
            L(62, 190, 180, 11, V("text"));
        return (
            s +
            R(40, 244, 236, 64, 8, V("mantle")) +
            album(50, 254, 44, 6) +
            L(106, 262, 90, 10, V("text")) +
            L(106, 280, 60, 8) +
            slider(106, 296, 150, 4, 0.6) +
            R(40, 344, 104, 38, 9, V("b02"), stroke(V("acc"), 3)) +
            L(64, 359, 56, 9, V("text"))
        );
    },
    island() {
        const f = V("island"),
            it = V("islandtext");
        let s =
            P("M4 0H596V450Q596 480 566 480H214Q184 480 184 450V378H34Q4 378 4 348Z", f) +
            [0, 1, 2, 3, 4, 5]
                .map(
                    i =>
                        R(18 + (i % 2) * 79, 18 + Math.floor(i / 2) * 46, 73, 38, 19, V(i < 2 ? "acc" : "iwell")) +
                        G(38 + (i % 2) * 79, 37 + Math.floor(i / 2) * 46, 18, [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon, ICO.panel][i], i < 2 ? V("onacc") : it),
                )
                .join("");
        s +=
            L(18, 172, 60, 8, it) +
            R(18, 190, 152, 24, 12, V("iwell")) +
            R(18, 190, 108, 24, 12, V("green")) +
            L(18, 234, 50, 8, it) +
            R(18, 252, 152, 24, 12, V("iwell")) +
            R(18, 252, 96, 24, 12, V("acc")) +
            R(18, 300, 152, 10, 5, V("iwell")) +
            R(18, 300, 100, 10, 5, V("acc")) +
            R(18, 326, 152, 10, 5, V("iwell"));
        s +=
            album(196, 18, 58, 12) +
            L(266, 26, 78, 11, it) +
            R(266, 52, 90, 6, 3, V("iwell")) +
            R(266, 52, 46, 6, 3, V("acc")) +
            C(390, 46, 19, it) +
            G(390, 46, 20, ICO.pause, f) +
            R(196, 94, 220, 60, 14, V("ired"), stroke(V("red"), 2.5)) +
            app(208, 110, 28, 1) +
            L(248, 111, 70, 10, it) +
            L(248, 130, 120, 8, V("idim"));
        for (let i = 0; i < 4; i++)
            s +=
                app(208, 176 + i * 72, 30, [0, 5, 2, 3][i]) +
                L(250, 178 + i * 72, [70, 110, 124, 80][i], 10, it) +
                L(250, 197 + i * 72, [130, 100, 116, 140][i], 8, V("idim")) +
                (i < 2 ? R(250, 213 + i * 72, 56, 17, 8, V("iwell")) : "");
        s +=
            C(458, 46, 24, "none", stroke(V("iwell"), 5)) +
            T(492, 58, 34, "0:00", it, 600) +
            [0, 1, 2].map(i => R(434 + i * 50, 88, 43, 20, 10, V("iwell"))).join("") +
            [0, 1, 2, 3].map(i => C(444, 140 + i * 30, 8, i == 3 ? V("acc") : "none", stroke(V("acc"), 2)) + L(462, 136 + i * 30, [100, 80, 92, 70][i], 8, it)).join("");
        for (let i = 0; i < 28; i++) {
            const x = 442 + (i % 7) * 23,
                y = 296 + Math.floor(i / 7) * 34;
            s += i == 7 ? C(x, y, 12, V("acc")) : C(x, y, 4, V("idim"));
        }
        return s;
    },
    timeline() {
        let s =
            P("M600 0H246Q222 0 222 24V512Q222 536 246 536H600Z", V("sheet"), edgeOf()) +
            [0, 1, 2, 3, 4]
                .map(
                    i =>
                        R(236 + i * 70, 12, 62, 46, 8, V(i < 2 ? "acc" : "b02")) +
                        G(267 + i * 70, 35, 23, [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon][i], V(i < 2 ? "onacc" : "text")),
                )
                .join("");
        s +=
            slider(236, 70, 300, 7, 0.7) +
            slider(236, 88, 300, 7, 0.5) +
            [0, 1, 2, 3, 4, 5, 6]
                .map(i => (i ? "" : R(234, 106, 38, 44, 7, V("acc"))) + T(253 + i * 43, 136, 20, 7 + i, V(i ? "text" : "onacc"), 700, "middle"))
                .join("") +
            [0, 1].map(i => R(240, 162 + i * 24, 14, 14, 3, "none", stroke(V("dim"), 2)) + L(264, 165 + i * 24, [130, 100][i], 8, V("text"))).join("");
        s +=
            P("M570 110V528", "none", stroke(V("dim"), 4)) +
            R(222, 216, 378, 66, 0, V("nowband")) +
            P("M222 212H146Q132 212 132 226V272Q132 286 146 286H222Z", V("acc")) +
            T(177, 258, 26, "21:27", V("onacc"), 800, "middle") +
            album(234, 225, 48, 7) +
            L(294, 232, 110, 11, V("text")) +
            slider(294, 256, 120, 6, 0.5) +
            R(448, 232, 40, 34, 8, V("acc")) +
            G(468, 249, 20, ICO.pause, V("onacc")) +
            C(570, 249, 12, V("b00"), stroke(V("acc"), 5));
        [
            [298, 1],
            [362, 0],
            [426, 5],
            [484, 2],
        ].forEach(
            ([y, h], i) =>
                (s +=
                    note(236, y, 298, [54, 54, 48, 42][i], 8, h, "b02", i ? "" : stroke(V("acc"), 2.5)) +
                    (i ? C(570, y + 24, 8, V("text")) : R(561, y + 17, 18, 18, 3, V("red"), `transform="rotate(45 570 ${y + 26})"`)) +
                    P(`M534 ${y + 24}H562`, "none", stroke(V("b04"), 3))),
        );
        s += C(570, 169, 7, V("b00"), stroke(V("text"), 3)) + C(570, 193, 7, V("b00"), stroke(V("text"), 3));
        return s;
    },
    bento() {
        const w = (x, y, a, b) => R(x, y, a, b, 14, V("b00"), edgeOf());
        let s =
            R(138, 8, 452, 544, 24, V("crust"), edgeOf()) +
            [0, 1, 2, 3, 4, 5]
                .map(
                    i =>
                        R(150 + (i % 3) * 144, 20 + Math.floor(i / 3) * 48, 138, 42, 10, V(i < 2 ? "acc" : "b02")) +
                        G(
                            174 + (i % 3) * 144,
                            41 + Math.floor(i / 3) * 48,
                            21,
                            [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon, ICO.panel][i],
                            V(i < 2 ? "onacc" : "text"),
                        ) +
                        L(194 + (i % 3) * 144, 37 + Math.floor(i / 3) * 48, 60, 8, V(i < 2 ? "onacc" : "line")),
                )
                .join("");
        s +=
            w(150, 118, 428, 186) +
            T(164, 148, 27, "6", V("text"), 800) +
            R(188, 127, 250, 24, 8, V("crust")) +
            R(160, 158, 408, 44, 9, V("redwell"), stroke(V("acc"), 2.5)) +
            app(170, 168, 24, 1) +
            L(206, 168, 70, 9, V("text")) +
            L(206, 184, 130, 7) +
            note(160, 207, 408, 44, 9, 0) +
            note(160, 256, 408, 42, 9, 5);
        s +=
            w(150, 314, 222, 128) +
            T(162, 340, 22, "Dezember", V("text"), 800, "start", "Archivo", 0.76) +
            month(158, 348, 206, 90) +
            w(382, 314, 196, 84) +
            T(394, 374, 60, "5:00", V("text"), 800, "start", "Archivo", 0.85) +
            R(518, 336, 46, 40, 10, V("acc")) +
            G(541, 356, 22, ICO.arrow, V("onacc"));
        return (
            s +
            w(382, 408, 196, 62) +
            [0, 1].map(i => R(394, 420 + i * 24, 14, 14, 3, "none", stroke(V("dim"), 2)) + L(418, 423 + i * 24, [120, 90][i], 8, V("text"))).join("") +
            w(150, 452, 222, 88) +
            album(160, 462, 68, 10) +
            L(240, 470, 100, 11, V("text")) +
            L(240, 490, 60, 8) +
            R(264, 506, 44, 26, 8, V("acc")) +
            w(382, 480, 196, 60) +
            slider(394, 492, 170, 14, 0.62) +
            slider(394, 514, 170, 14, 0.72, "green")
        );
    },
    // drops from the bar's bell: a thin strip, labelled tiles, meters, media, calendar and timer, cards on a spine
    chamfer() {
        let s = wire("M500 0V8", V("acc")) + P(cut(250, 8, 342, 22, 8, 3), V("b00"), edgeOf()) + R(250, 8, 342, 2, 0, V("acc"));
        s += G(268, 19, 12, ICO.bell, V("acc")) + L(282, 15, 12, 8, V("text"));
        s += P(cut(254, 36, 338, 516, 16, 5), V("b00"), edgeOf()) + cuts(254, 36, 338, 516, 16) + wire("M266 46V540");
        const row = (y, h) => wire(`M266 ${y + h / 2}H278`) + pin(266, y + h / 2);
        s += row(44, 80);
        [ICO.wifi, ICO.bt, ICO.lock, ICO.bell, ICO.moon, ICO.panel].forEach((g, i) => {
            const x = 280 + (i % 3) * 102,
                y = 44 + Math.floor(i / 3) * 42,
                on = i < 2,
                c = V(["acc", "acc", "red", "purple", "orange", "purple"][i]);
            s += P(cut(x, y, 96, 36, 7, 2), V("b02")) + C(x + 17, y + 18, 11, "none", stroke(on ? c : V("b04"), 2)) + G(x + 17, y + 18, 12, g, c) + L(x + 34, y + 12, 46, 7, V("text")) + L(x + 34, y + 23, 26, 5, V("dim"));
        });
        s += row(134, 48) + P(cut(280, 134, 300, 48, 8, 3), V("b02")) + G(294, 146, 12, ICO.vol, V("acc")) + segs(310, 140, 30, 12, 20) + G(294, 170, 12, ICO.moon, V("yellow")) + segs(310, 164, 30, 12, 23, V("yellow")) + L(510, 142, 16, 8, V("text"));
        s += row(190, 56) + P(cut(280, 190, 300, 56, 8, 3), V("b02")) + album(288, 196, 44, 4) + L(342, 202, 100, 10, V("text")) + L(342, 218, 64, 7);
        s += G(500, 218, 13, ICO.prev, V("acc")) + P(cut(516, 206, 26, 26, 6, 2), V("acc")) + G(529, 219, 13, ICO.pause, V("onacc")) + G(558, 218, 13, ICO.next, V("acc"));
        s += row(254, 122) + P(cut(280, 254, 300, 122, 8, 3), V("b02")) + L(290, 264, 40, 6, V("dim")) + month(288, 280, 174, 90, 11) + wire("M470 264V368", V("b03"), 1.5);
        s += T(524, 304, 24, "00:00", V("dim"), 500, "middle", MONO) + segs(482, 314, 14, 10, 0) + [0, 1, 2, 3].map(i => P(cut(480 + (i % 2) * 48, 334 + Math.floor(i / 2) * 20, 42, 16, 4, 1), V("b00"), edgeOf())).join("");
        [0, 1, 2].forEach(i => {
            const y = 386 + i * 54;
            s += row(y, 46) + P(cut(280, y, 300, 46, 8, 3), V("b02"), i ? "" : stroke(V("red"), 2)) + app(290, y + 8, 14, [5, 0, 1][i]) + L(310, y + 10, 60, 6, V(i ? "dim" : "red")) + L(290, y + 26, [150, 110, 170][i], 9, V("text"));
        });
        s += plate(10, 400, 210, 100, 14, 5, V("b00"), stroke(V("acc"), 2)) + wire("M220 450H266", V("acc")) + pin(266, 450, V("acc"));
        s += app(24, 414, 14, 0) + L(44, 417, 60, 6, V("dim")) + app(24, 438, 32, 0) + L(66, 440, 70, 11, V("text")) + L(66, 458, 120, 7);
        s += [0, 1, 2].map(i => P(cut(24 + i * 62, 476, 56, 16, 4, 1), V("b02"), edgeOf())).join("");
        return s;
    },
};

const pw = (x, y, w, h, r = h / 2) =>
    R(x, y, w, h, r, V("b02"), stroke(V("acc"), 2.5)) + [0, 1, 2, 3, 4].map(i => C(x + w / 2 - 32 + i * 16, y + h / 2, 5, V("text"))).join("");
const face = (x, y, r) =>
    C(x, y, r + 4, V("acc")) +
    C(x, y, r, V("b03")) +
    C(x, y - r * 0.22, r * 0.34, V("text")) +
    P(`M${x - r * 0.62} ${y + r * 0.74}Q${x} ${y - r * 0.1} ${x + r * 0.62} ${y + r * 0.74}Q${x} ${y + r * 1.1} ${x - r * 0.62} ${y + r * 0.74}Z`, V("text"));
const LOCK = {
    classic: () =>
        T(266, 120, 112, "21", V("text"), 400, "middle", "Archivo Black") +
        T(294, 208, 112, "27", V("acc"), 400, "middle", "Archivo Black") +
        L(220, 224, 130, 10, V("text")) +
        face(280, 283, 29) +
        pw(190, 336, 180, 38),
    capsule: () => {
        const pill = (x, y, w, h) => R(x, y, w, h, h / 2, V("glass"), edgeOf());
        const well = (x, y, r, g, c = V("text")) => C(x, y, r, V("b03")) + G(x, y, r * 1.05, g, c);
        return (
            P("M146 166H160M400 166H414", "none", stroke(V("edge"), 1.5)) +
            pill(0, 148, 146, 36) +
            C(19, 166, 11, "none", stroke(V("b03"), 3)) +
            P(arc(19, 166, 11, -90, 170), "none", stroke(V("acc"), 3) + ' stroke-linecap="round"') +
            L(34, 162, 18, 8, V("text")) +
            well(68, 166, 12, ICO.wifi) +
            L(84, 162, 22, 8, V("text")) +
            well(120, 166, 12, ICO.bell) +
            C(127, 156, 5, V("acc")) +
            L(135, 162, 8, 8, V("dim")) +
            pill(160, 128, 240, 76) +
            face(196, 166, 25) +
            T(292, 184, 48, "21:", V("text"), 300, "end", SANS, 0.9) +
            T(292, 184, 48, "27", V("acc"), 300, "start", SANS, 0.9) +
            L(346, 150, 40, 9, V("text")) +
            L(346, 166, 36, 7) +
            L(346, 179, 28, 7) +
            pill(414, 148, 146, 36) +
            C(432, 166, 12, V("purple")) +
            P(arc(432, 166, 6, 0, 250), "none", stroke(V("green"), 4)) +
            L(450, 158, 38, 8, V("text")) +
            L(450, 170, 26, 6) +
            G(500, 166, 12, ICO.prev, V("text")) +
            well(522, 166, 11, ICO.pause) +
            G(544, 166, 12, ICO.next, V("text")) +
            pill(190, 214, 180, 38) +
            well(209, 233, 14, ICO.lock) +
            L(240, 229, 74, 8) +
            R(322, 226, 18, 14, 7, V("b03")) +
            C(353, 233, 15, V("acc")) +
            G(353, 233, 18, ICO.arrow, V("onacc")) +
            pill(242, 262, 76, 32) +
            [ICO.moon, ICO.boot, ICO.power].map((g, i) => well(258 + i * 22, 278, 10, g)).join("")
        );
    },
    launchpad: () => {
        const tile = (x, y, s, f, e = "") => R(x, y, s, s, s * 0.24, f, e);
        let grid = "";
        for (let r = 0; r < 6; r++) for (let c = 0; c < 9; c++) grid += tile(22 + c * 60, 10 + r * 66, 44, V("well"), 'opacity=".5"');
        const zone = (x, w) => R(x, 236, w, 86, 12, V("glass"), edgeOf()) + L(x + 4, 222, 70, 8, V("text"));
        return (
            grid +
            haze(280, 200, 300, 220, 0.55) +
            T(184, 114, 112, "21", V("text"), 100, "middle", MONO) +
            T(376, 114, 112, "27", V("text"), 100, "middle", MONO) +
            C(280, 56, 8, V("acc")) +
            C(280, 92, 8, V("acc")) +
            L(220, 128, 120, 10, V("dim")) +
            R(96, 146, 368, 62, 18, V("glass"), edgeOf()) +
            tile(106, 152, 50, V("purple")) +
            C(152, 155, 7, V("red")) +
            [0, 1, 2, 3, 4, 5].map(i => tile(164 + i * 38, 160, 34, V(i ? "well" : "dial"), i ? "" : stroke(V("acc"), 2.5))).join("") +
            tile(402, 152, 50, V("b02")) +
            G(427, 177, 26, ICO.arrow, V("acc")) +
            R(436, 142, 26, 14, 7, V("b03")) +
            zone(60, 214) +
            T(90, 302, 64, "3", V("text"), 100, "middle", MONO) +
            L(126, 256, 90, 10, V("text")) +
            L(126, 274, 60, 8, V("dim")) +
            L(126, 302, 120, 6, V("line")) +
            zone(286, 214) +
            album(298, 246, 50, 10) +
            L(360, 252, 100, 10, V("text")) +
            L(360, 270, 64, 8, V("dim")) +
            R(360, 288, 30, 26, 8, V("acc")) +
            G(375, 301, 18, ICO.pause, V("onacc")) +
            [ICO.moon, ICO.boot, ICO.power].map((g, i) => tile(207 + i * 56, 344, 34, V("well")) + G(224 + i * 56, 361, 20, g, V(["blueA", "orange", "red"][i])) + L(212 + i * 56, 384, 24, 6, V("dim"))).join("")
        );
    },
    orrery: () => {
        const cx = 280,
            cy = 200,
            hair = (r, w = 2) => `<circle cx="${cx}" cy="${cy}" r="${r}" fill="none" ${stroke(V("tick2"), w)}/>`,
            sat = (d, g, col, fill = "b02") => {
                const [x, y] = pol(cx, cy, 135, d);
                return C(x, y, 14, V(fill), stroke(V(col), 2.5)) + G(x, y, 14, g, V(col === "edge" ? "text" : col));
            };
        return (
            haze(cx, cy, 300, 220, 0.85) +
            P("M-1000 200H1560", "none", stroke(V("tick2"), 2)) +
            hair(135) +
            ticks(cx, cy, 135, 60, 6) +
            hair(104, 1.5) +
            C(cx, cy, 88, V("dial"), edgeOf()) +
            ticks(cx, cy, 84, 60, 4, 0, 360, V("tick2")) +
            L(244, 150, 72, 8) +
            T(cx, 218, 54, "21:27", V("text"), 690, "middle") +
            L(250, 240, 60, 7) +
            R(258, 254, 16, 12, 4, V("b02"), edgeOf()) +
            L(280, 256, 26, 7) +
            sat(-90, ICO.bell, "orange") +
            C(...pol(cx, cy, 135, -90).map((v, i) => v + (i ? -11 : 11)), 5.5, V("orange")) +
            sat(-132, ICO.wifi, "acc") +
            sat(-48, 0xf0079, "green") +
            [132, 90, 48].map((d, i) => sat(d, [ICO.sleep, ICO.boot, ICO.power][i], "edge")).join("") +
            face(...pol(cx, cy, 135, 180), 24) +
            R(112, 236, 66, 20, 10, V("b00"), edgeOf()) +
            L(122, 242, 46, 8, V("text")) +
            C(...pol(cx, cy, 135, 0), 20, V("b00"), edgeOf()) +
            G(...pol(cx, cy, 135, 0), 20, ICO.lock, V("text")) +
            R(0, 186, 100, 28, 14, V("glass"), edgeOf()) +
            C(16, 200, 9, V("purple")) +
            L(30, 196, 20, 8, V("text")) +
            [62, 76, 90].map(x => C(x, 200, 5.5, V("b02"))).join("") +
            R(458, 186, 102, 28, 14, V("glass"), edgeOf()) +
            L(470, 195, 30, 10, V("text")) +
            L(506, 197, 44, 7)
        );
    },
    sidecar: () => {
        const list = V("light") ? V("crust") : V("mantle"),
            card = list;
        return (
            P("M0 0H474Q480 0 480 6V394Q480 400 474 400H0Z", V("b00")) +
            R(0, 0, 186, 400, 0, list) +
            R(0, 0, 23, 400, 0, V("crust")) +
            G(12, 16, 13, ICO.lock, V("acc")) +
            G(12, 38, 12, ICO.music, V("green")) +
            [ICO.sleep, ICO.boot, ICO.power].map((g, i) => R(4, 326 + i * 19, 15, 15, 4, V(V("light") ? "b00" : "b02")) + G(11.5, 333.5 + i * 19, 9, g, V(["blueA", "yellow", "red"][i]))).join("") +
            L(33, 12, 40, 7, V("text")) +
            L(146, 13, 30, 5, V("dim")) +
            T(31, 160, 62, "21:", V("text"), 800, "start", "Archivo", 0.62) +
            T(91, 160, 62, "27", V("acc"), 800, "start", "Archivo", 0.62) +
            L(33, 172, 72, 6, V("dim")) +
            face(48, 217, 14) +
            L(72, 208, 48, 7, V("text")) +
            L(72, 221, 78, 5, V("dim")) +
            P("M28 252Q28 246 34 246H180Q186 246 186 240V279Q186 273 180 273H34Q28 273 28 267Z", V("acc")) +
            R(34, 254, 11, 11, 3, V("onacc"), 'opacity=".35"') +
            [0, 1, 2, 3, 4].map(i => C(56 + i * 11, 259.5, 3.4, V("onacc"))).join("") +
            L(33, 281, 110, 5, V("dim")) +
            album(200, 52, 119, 8) +
            L(200, 182, 50, 5, V("dim")) +
            R(200, 190, 126, 18, 4, V("text")) +
            L(200, 216, 96, 6, V("dim")) +
            R(200, 231, 16, 16, 4, card) +
            R(221, 231, 24, 16, 4, V("b02")) +
            R(250, 231, 16, 16, 4, card) +
            L(200, 251, 145, 3, card) +
            L(200, 251, 62, 3, V("green")) +
            ["purple", "blueA", "green"].map((h, i) => {
                const x = 200 + i * 91;
                return R(x, 298, 84, 74, 7, card) + C(x + 10, 309, 3.5, V(h)) + R(x + 8, 337, [14, 62, 36][i], 15, 3, V("text")) + L(x + 8, 360, 60, 4, V("dim"));
            }).join("") +
            L(200, 389, 145, 5, V("dim"))
        );
    },
    // two doors meet on the `\` seam: bolts across it, a window in each, the clock on the right door, the field on the left
    chamfer: () => {
        const seam = "M220 -1000V140L340 260V1400",
            door = d => P(d, V("mantle"), 'fill-rule="evenodd"'),
            win = (x, y, w, h) => cut(x, y, w, h, 24, 8),
            lw = [18, 16, 140, 70],
            rw = [398, 316, 140, 70];
        let s = door(`M-1000 -1000H217V141L337 261V1400H-1000Z${win(...lw)}`) + door(`M223 -1000H1560V1400H343V259L223 139Z${win(...rw)}`);
        [lw, rw].forEach(([x, y, w, h]) => {
            s += P(win(x - 8, y - 12, w + 16, h + 24), "none", stroke(V("b03"), 1.5)) + P(win(x, y, w, h), V("crust"), `fill-opacity=".3" ${stroke(V("b02"), 4)}`);
            s += wire(`M${x + w - 22} ${y - 2}L${x + w + 2} ${y + 22}M${x - 2} ${y + h - 22}L${x + 22} ${y + h + 2}`, V("acc"), 1.5) + P(`M${x + 30} ${y}L${x + 70} ${y}L${x + 30 + h} ${y + h}H${x + h - 10}Z`, V("text"), 'opacity=".07"');
        });
        s += wire(seam, V("acc"), 2.5) + wire("M214 -1000V137L334 257", V("b04"), 1) + wire("M346 263L346 1400", V("b04"), 1);
        [20, 52, 84].forEach(y => (s += R(186, y - 6, 60, 12, 2, V("b02"), edgeOf()) + R(226, y - 4, 10, 8, 1, V("acc"))));
        [290, 330, 370].forEach(y => (s += R(314, y - 6, 60, 12, 2, V("b02"), edgeOf()) + R(324, y - 4, 10, 8, 1, V("acc"))));
        s += L(84, 110, 74, 11, V("text")) + L(108, 128, 50, 5, V("dim")) + P(cut(166, 100, 40, 40, 10, 3), V("b03"), stroke(V("acc"), 1.5)) + face(186, 116, 12);
        s += P("M244 150H420L470 200H294Z", V("b02"), edgeOf()) + wire("M248 150H418", V("acc"), 2.5);
        s += T(352, 189, 34, "21:27", V("text"), 700, "middle", MONO) + wire("M406 162L418 186", V("dim"), 1.5) + L(420, 166, 14, 6, V("acc")) + L(420, 178, 24, 6) + segs(300, 194, 22, 5, 16);
        s += wire("M462 175H478V146H486M478 175H486M478 175V204H486", V("edge"), 1.5);
        [146, 175, 204].forEach((y, i) => (s += P(cut(486, y - 10, 64, 20, 5, 2), V("b02"), edgeOf()) + G(496, y, 10, [ICO.wifi, 0xf0079, ICO.bell][i], V(["acc", "green", "orange"][i])) + L(506, y - 3, [30, 26, 34][i], 6, V("text"))));
        s += P("M130 222H292L328 258H166Z", V("b02"), edgeOf()) + wire("M134 222H290", V("acc"), 2.5) + R(146, 234, 14, 10, 2, V("b03")) + segs(174, 233, 10, 12, 10, V("text"), 9) + G(296, 240, 12, ICO.arrow, V("acc"));
        s += wire("M136 240H112V300H100", V("edge"), 1.5) + P(cut(16, 272, 84, 56, 8, 3), V("b02"), edgeOf()) + album(24, 280, 26, 3) + L(56, 284, 36, 6, V("text")) + L(56, 296, 24, 5) + segs(56, 312, 6, 6, 3, V("green"));
        s += L(360, 236, 90, 7, V("dim")) + P("M352 268H496L520 292H376Z", V("b02"), edgeOf()) + [ICO.sleep, ICO.boot, ICO.power].map((g, i) => G(398 + i * 38, 280, 12, g, V("text"))).join("");
        return s;
    },
    // a thick plate hangs on two cables from a rail under the LOCKED plate, media and system beside it, power under it
    tag: () => {
        const slab = (x, y, w, h, t, d = 14, l = 5) => P(cut(x, y + t, w, h, d, l), V("crust")) + P(cut(x, y, w, h, d, l), V("b02"), edgeOf()) + wire(`M${x + l + 2} ${y + 1.5}H${x + w - d - 2}`, V("b04"), 1.5) + cuts(x, y, w, h, d, V("b04"));
        const hang = (xs, y0, y1, c = V("edge")) => xs.map(([a, b]) => wire(`M${a} ${y0}L${b} ${y1}`, c, 1.5) + pin(a, y0, c) + pin(b, y1 + 6, c)).join("");
        let s = wire("M-1000 44H1560", V("edge"), 2) + [40, 520].map(x => pin(x, 44)).join("");
        s += P("M226 0H334L318 26H242Z", V("b02"), edgeOf()) + R(232, 0, 96, 2.5, 0, V("acc")) + G(250, 13, 11, ICO.lock, V("acc")) + L(262, 9, 30, 7, V("text")) + L(298, 10, 18, 5) + wire("M280 26V44") + pin(280, 44);
        s += hang([[60, 64], [132, 130]], 44, 166) + hang([[436, 440], [508, 506]], 44, 176) + hang([[200, 202], [360, 358]], 44, 114, V("acc"));
        s += slab(40, 166, 116, 72, 5, 10, 4) + L(52, 176, 40, 5, V("dim")) + album(52, 188, 34, 3) + L(94, 190, 50, 8, V("text")) + L(94, 204, 34, 6) + P(cut(104, 216, 18, 16, 4, 1), V("acc"));
        s += slab(406, 176, 116, 72, 5, 10, 4) + L(418, 186, 34, 5, V("dim")) + G(424, 204, 10, ICO.wifi, V("acc")) + L(492, 200, 18, 6, V("text")) + G(424, 220, 10, ICO.bell, V("orange")) + L(436, 216, 40, 7, V("text")) + segs(436, 230, 10, 8, 7, V("green"));
        s += slab(170, 120, 220, 168, 8, 16, 5);
        s += T(246, 176, 42, "21:27", V("text"), 800, "middle", MONO) + wire("M318 142L330 174", V("dim"), 1.5) + L(334, 146, 44, 7, V("acc")) + L(334, 160, 36, 9, V("text"));
        s += wire("M186 190H374", V("b04"), 1.5) + face(198, 212, 12) + L(218, 202, 76, 10, V("text")) + L(218, 218, 96, 5, V("dim"));
        s += P(cut(186, 236, 154, 26, 6, 2), V("b00"), edgeOf()) + G(198, 249, 11, 0xf0306, V("dim")) + segs(214, 243, 12, 12, 12, V("text"), 8) + R(316, 243, 18, 12, 2, V("b03")) + P(cut(346, 236, 28, 26, 6, 2), V("b00"), edgeOf()) + G(360, 249, 12, ICO.arrow, V("acc"));
        s += L(186, 272, 60, 5, V("dim"));
        s += hang([[224, 226], [336, 334]], 296, 304) + slab(212, 310, 136, 34, 4, 8, 3) + [ICO.sleep, ICO.boot, ICO.power].map((g, i) => G(230 + i * 24, 327, 11, g, V("text"))).join("") + L(304, 322, 32, 6, V("text"));
        return s;
    },
};
const PI = [ICO.lock, ICO.out, ICO.sleep, ICO.hib, ICO.boot, ICO.power];
const POWER = {
    classic: () => R(20, 78, 520, 244, 16, V("slab")) + PI.map((g, i) => G(64 + i * 86.5, 186, 40, g, V("text")) + L(42 + i * 86.5, 272, 44, 8, V("text"))).join(""),
    capsule: () => {
        const pill = (x, y, w, h) => R(x, y, w, h, h / 2, V("glass"), edgeOf());
        const well = (x, y, r, g, c = V("text")) => C(x, y, r, V("b03")) + G(x, y, r * 0.95, g, c);
        return (
            P("M98 200H154M406 200H462", "none", stroke(V("edge"), 1.5)) +
            pill(0, 176, 94, 48) +
            C(24, 200, 17, V("b03")) +
            C(24, 195, 5, V("acc")) +
            P("M15 209Q24 198 33 209Z", V("acc")) +
            L(48, 190, 30, 9, V("text")) +
            L(48, 205, 38, 7) +
            pill(158, 166, 244, 68) +
            [ICO.lock, ICO.out, ICO.moon, ICO.hib, ICO.boot, ICO.power].map((g, i) => well(184 + i * 38.4, 200, 17, g)).join("") +
            [..."LEUHRS"].map((_, i) => C(184 + i * 38.4, 248, 2, V("dim"))).join("") +
            L(244, 262, 72, 6, V("dim")) +
            pill(466, 176, 94, 48) +
            L(478, 188, 40, 11, V("text")) +
            L(482, 205, 32, 7) +
            C(538, 200, 17, V("b03")) +
            P("M538 200L541 188", "none", stroke(V("acc"), 3) + ' stroke-linecap="round"')
        );
    },
    launchpad: () => {
        const col = ["acc", "purple", "blueA", "acc", "orange", "red"];
        const zone = (x, w) => R(x, 264, w, 104, 12, V("glass"), edgeOf()) + L(x + 4, 248, 80, 8, V("text"));
        return (
            haze(280, 200, 320, 240, 0.6) +
            G(160, 62, 30, ICO.power, V("acc")) +
            T(280, 84, 70, "21:27", V("text"), 100, "middle", MONO) +
            L(394, 50, 74, 10, V("text")) +
            L(394, 68, 50, 8, V("dim")) +
            [0, 1, 2].map(i => L(30 + i * 172, 110, 56, 8, V("text")) + R(30 + i * 172, 124, 158, 2, 1, V("line"))).join("") +
            R(30, 136, 90, 98, 16, V("acc"), 'fill-opacity=".18" ' + stroke(V("acc"), 3)) +
            PI.map((g, i) => {
                const x = 75 + i * 82,
                    on = !i;
                return (
                    R(x - 25, 150, 50, 50, 14, V(on ? "b02" : "well")) +
                    G(x, 175, 28, i == 2 ? ICO.moon : g, V(col[i])) +
                    C(x - 24, 152, on ? 10 : 7, V(on ? "acc" : "b03")) +
                    (on ? R(x - 24, 212, 48, 14, 7, V("acc")) : L(x - 22, 214, 44, 9, V("text")))
                );
            }).join("") +
            zone(30, 242) +
            C(62, 296, 18, V("acc")) +
            L(90, 286, 80, 12, V("text")) +
            [0, 1, 2].map(i => L(46, 324 + i * 14, 210, 6, V("line"))).join("") +
            zone(288, 242) +
            T(302, 312, 40, "3d 4h", V("text"), 100, "start", MONO) +
            [0, 1, 2].map(i => L(304, 324 + i * 14, 210, 6, V("line"))).join("")
        );
    },
    orrery: () => {
        const cx = 280,
            cy = 200,
            G6 = [ICO.lock, ICO.out, ICO.sleep, ICO.hib, ICO.boot, ICO.power];
        return (
            haze(cx, cy, 300, 220, 0.85) +
            P("M-1000 200H1560", "none", stroke(V("tick2"), 2)) +
            C(cx, cy, 150, V("b00"), stroke(V("tick2"), 2)) +
            ticks(cx, cy, 148, 72, 5) +
            G6.map((g, i) => {
                const a = -120 + i * 60,
                    on = i === 0,
                    [x, y] = pol(cx, cy, 103, a + 30);
                return (
                    P(wedge(cx, cy, 64, on ? 156 : 138, a + 1.5, a + 58.5), V(on ? "acc" : "crust"), on ? "" : edgeOf()) +
                    G(x, y - 7, 26, g, V(on ? "onacc" : "text")) +
                    L(x - 15, y + 10, 30, 7, V(on ? "onacc" : "text"))
                );
            }).join("") +
            C(cx, cy, 62, V("b03")) +
            C(cx, cy, 51, V("dial"), edgeOf()) +
            ticks(cx, cy, 48, 60, 3, 0, 360, V("tick2")) +
            P("M280 149V138", "none", stroke(V("acc"), 2.5)) +
            C(280, 136, 3.5, V("b00"), stroke(V("acc"), 2)) +
            T(cx, 203, 30, "21:27", V("text"), 690, "middle") +
            L(264, 211, 32, 6) +
            L(264, 224, 32, 5, V("acc")) +
            R(0, 186, 100, 28, 14, V("glass"), edgeOf()) +
            G(16, 200, 14, 0xf0004, V("acc")) +
            L(30, 196, 30, 8, V("text")) +
            L(66, 197, 26, 7) +
            R(460, 186, 100, 28, 14, V("glass"), edgeOf()) +
            C(474, 200, 5, V("green")) +
            [486, 520].map(x => R(x, 192, 24, 16, 5, V("b02"), edgeOf())).join("")
        );
    },
    sidecar: () => {
        const list = V("light") ? V("crust") : V("mantle"),
            tile = V(V("light") ? "b00" : "b02"),
            rows = [[ICO.lock, 76], [ICO.out, 104], [ICO.sleep, 145], [ICO.hib, 172], [ICO.boot, 214], [ICO.power, 241]],
            hue = ["onacc", "purple", "blueA", "blueA", "yellow", "red"];
        return (
            P("M0 17H474Q480 17 480 23V400H0Z", V("b00")) +
            R(0, 17, 186, 383, 0, list) +
            R(0, 0, 23, 400, 0, V("crust")) +
            G(11.5, 33, 11, ICO.power, V("acc")) +
            rows.map(([g, y], i) => R(5, y - 6, 12, 12, 3, i ? tile : V("acc"))).join("") +
            L(35, 30, 66, 7, V("text")) +
            L(140, 31, 36, 5, V("dim")) +
            [57, 126, 195].map(y => L(33, y - 2, 26, 4, V("dim"))).join("") +
            P("M28 69Q28 63 34 63H180Q186 63 186 57V96Q186 90 180 90H34Q28 90 28 84Z", V("acc")) +
            rows.map(([g, y], i) => G(36, y, 11, g, V(hue[i])) + L(45, y - 6, [28, 30, 32, 36, 30, 36][i], 6, V(i ? "text" : "onacc")) + L(45, y + 3, [82, 54, 76, 64, 92, 88][i], 4, V(i ? "dim" : "onacc"))).join("") +
            [0, 1, 2, 3, 4].map(i => L(33, 320 + i * 10, 20, 4, V("dim")) + L(70, 320 + i * 10, [16, 24, 30, 26, 38][i], 4, V("text"))).join("") +
            R(200, 34, 36, 36, 8, V("light") ? list : V("b02")) +
            G(218, 52, 16, ICO.lock, V("blueA")) +
            T(244, 60, 38, "Lock", V("text"), 800, "start", "Archivo", 0.72) +
            L(245, 67, 74, 5, V("dim")) +
            L(245, 77, 196, 5, V("text")) +
            L(245, 85, 28, 5, V("text")) +
            [0, 1, 2].map(i => L(245, 101 + i * 10, 18, 4, V("dim")) + L(282, 101 + i * 10, [8, 64, 76][i], 4, V("text"))).join("") +
            R(200, 205, 266, 165, 8, list) +
            L(208, 213, 88, 5, V("dim")) +
            [0, 1, 2, 3].map(c => {
                const x = 207 + c * 64.5;
                const cells = c ? [[235, 128]] : [[235, 40], [279, 40], [323, 40]];
                return L(x, 225, 18, 4, V("dim")) + cells.map(([y, h], j) => R(x, y, 60, h, 5, tile) + G(x + 9, y + 9, 8, c ? [ICO.bell, ICO.chat, ICO.music][c - 1] : [ICO.term, ICO.search, ICO.term][j], V(c == 3 ? "green" : j == 1 ? "orange" : "blueA")) + L(x + 5, y + h - 12, 40, 5, V("text"))).join("");
            }).join("") +
            R(200, 383, 33, 14, 5, "none", stroke(V("acc"), 1.5)) +
            L(212, 388, 16, 4, V("text")) +
            L(452, 388, 14, 4, V("dim"))
        );
    },
    // tiles hang on cables from a rail that drops from the bar's clock; the chosen one swings out, lit
    chamfer: () => {
        let s = P("M232 0H328L314 14H246Z", V("b02"), edgeOf()) + wire("M280 14V40", V("acc")) + wire("M40 40H520", V("edge")) + wire("M280 40H450", V("acc"));
        PI.forEach((g, i) => {
            const on = i === 4,
                x = 40 + i * 82,
                y = [160, 164, 166, 160, 172, 168][i],
                w = on ? 80 : 70,
                h = on ? 126 : 112,
                ox = on ? x - 5 : x,
                c = V(on ? "acc" : "edge");
            s += wire(`M${x + 8} 40L${ox + 8} ${y + 6}M${x + 62} 40L${ox + w - 8} ${y + 6}`, c, 1.5) + pin(x + 8, 40, c) + pin(x + 62, 40, c);
            s += P(cut(ox, y + 5, w, h, 10, 3), V("crust"), 'opacity=".5"') + P(cut(ox, y, w, h, 10, 3), V(on ? "b03" : "b02"), on ? stroke(V("acc"), 2) : edgeOf());
            s += pin(ox + 8, y + 7, c) + pin(ox + w - 8, y + 7, c) + G(ox + w / 2, y + h * 0.34, on ? 30 : 26, g, V(on ? "acc" : "text"));
            s += L(ox + w / 2 - 22, y + h * 0.58, 44, 9, V("text")) + L(ox + w / 2 - 16, y + h * 0.58 + 15, 32, 5, V("dim"));
            s += P(cut(ox + w / 2 - 9, y + h - 26, 18, 16, 4, 1), V(on ? "acc" : "b00"), on ? "" : edgeOf());
            if (on) s += brackets(ox, y, w, h);
        });
        return s + plate(180, 330, 200, 30, 10, 4) + [0, 1, 2].map(i => R(196 + i * 62, 339, 18, 12, 3, V("b02"), edgeOf()) + L(220 + i * 62, 341, 28, 7, V("text"))).join("");
    },
};

const DRAW = [BAR, LAUNCH, NOTIF, LOCK, POWER];
const BOX = [[0, 0, 0, 64], [0, 0, 752, 560], [-8, 0, 608, 560], [0, 3.2, 560, 393.6], [0, 3.2, 560, 393.6]];

// a drawing keeps its shape on a face of any other: the room around it shows more of the wallpaper
function svg(part, style, colors, aspect) {
    // the bars are neutral in the work themes
    const grey = colors.muted && part === 0 ? { blueA: colors.dim, red: colors.dim, orange: colors.dim, yellow: colors.dim, green: colors.dim, purple: colors.dim } : {};
    palette = Object.assign({}, colors, grey);
    ids = 0;
    const [x, y, w, h] = BOX[part];
    const width = Math.max(w, h * aspect), height = width / aspect;
    // the notifications hang at the right edge of the screen, everything of the sidecar else at the left one
    const left = x - (width - w) * (part === 2 ? 1 : part > 0 && style === "sidecar" ? 0 : part > 0 ? 0.5 : 0), top = y - (height - h) / 2;
    const wash = part === 3 ? `<rect x="${left}" y="${top}" width="${width}" height="${height}" fill="${V("b00")}" opacity=".5"/>` : "";
    return (
        "data:image/svg+xml;utf8," +
        encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${left} ${top} ${width} ${height}" width="${width}" height="${height}">${wash}${DRAW[part][style](width)}</svg>`)
    );
}
