.pragma library
.import "../../Match.js" as Match

// desktop categories to the launchpad's sections; the first group that claims one of an app's categories wins
const groups = [
    ["Development", ["Development", "IDE", "Debugger", "RevisionControl", "TerminalEmulator", "TextEditor"]],
    ["Graphics", ["Graphics", "2DGraphics", "3DGraphics", "Photography", "RasterGraphics", "VectorGraphics"]],
    ["Media & games", ["AudioVideo", "Audio", "Video", "Music", "Player", "Recorder", "Game"]],
    ["Office", ["Office", "Spreadsheet", "WordProcessor", "Presentation", "Calendar", "ContactManagement", "Finance", "Education", "Science", "Viewer", "Dictionary"]],
    ["Internet", ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging", "IRCClient", "P2P", "FileTransfer", "RemoteAccess", "News"]],
    ["System", ["System", "Settings", "DesktopSettings", "HardwareSettings", "Monitor", "Security", "FileManager", "FileTools", "Filesystem", "PackageManager"]]
];
const order = ["Development", "Internet", "System", "Office", "Graphics", "Media & games", "Utilities"];

function category(categories) {
    for (const [name, list] of groups) {
        if (categories.some(c => list.includes(c))) return name;
    }
    return "Utilities";
}

// apps arrive alphabetical, so every app keeps its place inside its section
function appSections(apps) {
    const found = {};
    for (const app of apps) {
        const name = category(app.entry?.categories ?? []);
        (found[name] = found[name] || []).push(app);
    }
    return order.filter(name => found[name]).map(name => ({ key: name, title: name, items: found[name] }));
}

// sections side by side in centred lines, each `rows` deep; null when one section is wider than the area
function flow(sections, rows, m, width) {
    const lines = [];
    let line = null;
    for (const section of sections) {
        const cols = Math.max(1, Math.ceil(section.count / rows));
        const w = Math.max(cols * m.w, section.label * m.char);
        if (w > width) return null;
        if (!line || line.width + m.gap + w > width) lines.push(line = { width: -m.gap, rows: 0, boxes: [] });
        line.boxes.push({ cols, width: w, count: section.count, label: section.label });
        line.width += m.gap + w;
        line.rows = Math.max(line.rows, Math.ceil(section.count / cols));
    }
    // a line with room to spare gets shallower, so a short last line does not cost a full row
    for (const l of lines) {
        for (let r = l.rows - 1; r >= 1; r--) {
            const widths = l.boxes.map(b => Math.max(Math.ceil(b.count / r) * m.w, b.label * m.char));
            const total = widths.reduce((a, b) => a + b, 0) + m.gap * (l.boxes.length - 1);
            if (total > width) break;
            l.boxes.forEach((b, i) => {
                b.cols = Math.ceil(b.count / r);
                b.width = widths[i];
            });
            l.width = total;
            l.rows = r;
        }
    }
    const boxes = [];
    let y = 0;
    for (const l of lines) {
        let x = (width - l.width) / 2;
        for (const box of l.boxes) {
            boxes.push({ x, y, width: box.width, cols: box.cols });
            x += box.width + m.gap;
        }
        y += m.header + l.rows * m.h + m.lineGap;
    }
    return { m, boxes, lines: lines.length, height: Math.max(0, y - m.lineGap) };
}

// the fewest lines of sections that fit the height at one cell size, and the shortest arrangement tried
function arrange(counts, m, width, height) {
    const most = Math.max(...counts.map(s => s.count));
    const across = Math.floor(width / m.w);
    let best = null, shortest = null;
    if (across < 1) return { best, shortest };
    // fewer rows would make the biggest section wider than the area
    for (let rows = Math.ceil(most / across); rows <= most; rows++) {
        const lay = flow(counts, rows, m, width);
        if (!lay) continue;
        if (lay.height <= height && (!best || lay.lines < best.lines)) best = lay;
        if (!shortest || lay.height < shortest.height) shortest = lay;
        // every deeper row count reflows to this same single line
        if (lay.lines === 1) break;
    }
    return { best, shortest };
}

// the biggest cell (size.max down to size.min in steps of 2) at which every section fits width x height,
// in as few lines of sections as possible; at the smallest cell the shortest arrangement wins and the page scrolls
// ponytail: one row count for all sections; per-section depths would pack uneven libraries tighter
function search(sections, width, height, size) {
    const counts = sections.filter(s => s.count > 0);
    const none = { m: size.at(size.max), boxes: [], lines: 0, height: 0 };
    if (counts.length === 0 || width <= 0) return none;
    const at = i => arrange(counts, size.at(size.max - 2 * i), width, height);
    const steps = Math.floor((size.max - size.min) / 2);
    const smallest = at(steps);
    if (!smallest.best) return smallest.shortest ?? none;
    // every measure grows with the cell, so what fits at one cell fits at every smaller one
    let lo = 0, hi = steps, found = smallest.best;
    while (lo < hi) {
        const mid = (lo + hi) >> 1;
        const best = at(mid).best;
        if (best) {
            hi = mid;
            found = best;
        } else {
            lo = mid + 1;
        }
    }
    return found;
}

// emoji re-fit on every keystroke, mostly with the same counts
const fits = new Map();

function fit(sections, width, height, size) {
    const id = [size.id, size.max, size.min, width, height, ...sections.map(s => `${s.count}/${s.label}`)].join(" ");
    let lay = fits.get(id);
    if (!lay) {
        if (fits.size >= 64) fits.clear();
        fits.set(id, lay = search(sections, width, height, size));
    }
    return lay;
}

// every item's cell, in section order; dist is how many cells the cell sits from the middle of the band
function cells(sections, lay, width) {
    const out = [];
    let box = 0;
    for (const section of sections) {
        if (section.items.length === 0) continue;
        const b = lay.boxes[box++];
        if (!b) break;
        section.items.forEach((item, j) => {
            const x = b.x + (j % b.cols) * lay.m.w;
            const y = b.y + lay.m.header + Math.floor(j / b.cols) * lay.m.h;
            out.push({ key: item.key, item, group: section.key, x, y, w: lay.m.w, h: lay.m.h - lay.m.rowGap, dist: Math.abs(x + lay.m.w / 2 - width / 2) / lay.m.w });
        });
    }
    return out;
}

// the nearest rect from rects[from] towards (dx, dy): distance along that direction plus `cross` times the sideways offset
function neighbour(rects, from, dx, dy, cross) {
    const a = rects[from];
    const ax = a.x + a.w / 2, ay = a.y + a.h / 2;
    let best = -1, score = Infinity;
    rects.forEach((b, i) => {
        const bx = b.x + b.w / 2, by = b.y + b.h / 2;
        const along = dx ? (bx - ax) * dx : (by - ay) * dy;
        if (i === from || along < 1) return;
        const s = along + (dx ? Math.abs(by - ay) : Math.abs(bx - ax)) * cross;
        if (s < score) {
            score = s;
            best = i;
        }
    });
    return best;
}

// the next rect in reading order (rows top to bottom, then left to right), for Left/Right at a row's end
function reading(rects, from, delta) {
    const order = rects.map((r, i) => i).sort((i, j) => Math.round(rects[i].y - rects[j].y) || rects[i].x - rects[j].x);
    const at = order.indexOf(from) + delta;
    return at >= 0 && at < order.length ? order[at] : -1;
}

// at most `max` characters of text that keep the first typed word whole, with ellipses where it was cut
function excerpt(text, query, max) {
    const source = text || "";
    if (source.length <= max) return source;
    const lower = source.toLowerCase();
    let at = -1;
    for (const token of query.toLowerCase().split(/\s+/).filter(Boolean)) {
        const i = lower.indexOf(token);
        if (i >= 0 && (at < 0 || i < at)) at = i;
    }
    const start = Math.min(at - 3, source.length - (max - 1));
    if (at < 0 || start <= 0) return source.slice(0, max - 1) + "…";
    if (start + max - 1 >= source.length) return "…" + source.slice(source.length - (max - 1));
    return "…" + source.slice(start, start + max - 2) + "…";
}

// a name for two wrapped lines of `perLine`: whole while its first match shows in them, else cut around the
// match; a word joiner keeps the ellipsis from wrapping onto a line of its own
function nameCut(text, query, perLine) {
    const head = Math.floor(perLine * 1.5);
    const lower = (text || "").toLowerCase();
    const ends = query.toLowerCase().split(/\s+/).filter(Boolean).map(t => lower.indexOf(t) < 0 ? Infinity : lower.indexOf(t) + t.length);
    const end = Math.min(...ends);
    return end > head && end < Infinity ? excerpt(text, query, head).replace(/^…\s*/, "…\u2060") : text;
}

// typed letters coloured, bold and underlined so they read on the muted themes too; spaces may wrap again
// and line breaks survive StyledText
function mark(text, query, color) {
    return Match.highlight(text, query, color)
        .replace(/(<font [^>]*>)/g, "$1<b><u>")
        .replace(/<\/font>/g, "</u></b></font>")
        .replace(/ /g, " ")
        .replace(/\n/g, "<br>");
}

function wrapped(chars, perLine, most) {
    return Math.max(1, Math.min(most, Math.ceil(chars / Math.max(1, perLine))));
}

// a clipboard entry as a card: its kind, what it shows, and its height at column width w (scale s);
// `est` comes from the one-line preview only, so the column an entry lands in never waits for decoding
function clipCard(item, full, w, s) {
    // a failed decode leaves "", which keeps the preview
    const text = full || item.title;
    const inner = w - 44 * s;
    const pad = 22 * s + 14 * s + 38 * s;
    const card = { key: item.key, item, kind: "text", text: text.replace(/^\s*\n|\s+$/g, "") };
    const image = item.title.match(/^\[\[ binary data ([\d.]+ \w+) (\w+) (\d+)x(\d+)/);
    if (image) {
        const pic = Math.max(150 * s, Math.min(380 * s, w * image[4] / image[3]));
        return Object.assign(card, { kind: "image", meta: `${image[3]} × ${image[4]} ${image[2].toUpperCase()}`, size: image[1], pic, h: pic + 52 * s, est: pic + 52 * s });
    }
    const one = card.text.split("\n").length === 1;
    if (one && /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(card.text)) return Object.assign(card, { kind: "colour", h: 150 * s + pad + 38 * s, est: 150 * s + pad + 38 * s });
    if (Match.clipKind(item) === "links") {
        const url = card.text.replace(/^https?:\/\//, "");
        const slash = url.indexOf("/");
        const domain = slash < 0 ? url : url.slice(0, slash);
        const path = slash < 0 ? "" : url.slice(slash);
        const h = pad + 40 * s + (path ? 8 * s + wrapped(path.length, inner / (9.6 * s), 2) * 22 * s : 0);
        return Object.assign(card, { kind: "link", domain, path, h, est: h });
    }
    const lines = card.text.split("\n");
    const code = /[{};]|=>|\s=\s/.test(card.text) && !/[.!?]$/.test(card.text);
    const command = one && /^(sudo\s+)?[a-z.~\/][\w.+\/-]*\s/.test(card.text) && !/[.!?]$/.test(card.text) && !/, /.test(card.text);
    const estOf = t => {
        if (/[{};]|=>|\s=\s/.test(t) && !/[.!?]$/.test(t)) return pad + Math.min(8, t.split("\n").length) * 25.6 * s;
        return pad + wrapped(t.length, inner / (13.2 * s), 5) * 32 * s;
    };
    if (code) {
        const shown = lines.slice(0, 8);
        return Object.assign(card, { kind: "code", lines: shown, more: lines.length - shown.length, h: pad + shown.length * 25.6 * s, est: estOf(item.title) });
    }
    if (command) {
        const h = pad + wrapped(card.text.length + 2, inner / (10.8 * s), 3) * 24.3 * s;
        return Object.assign(card, { kind: "command", h, est: h });
    }
    // each line of the text wraps on its own, five at most in all
    const rows = Math.min(5, lines.reduce((n, line) => n + wrapped(line.length, inner / (13.2 * s), 5), 0));
    return Object.assign(card, { h: pad + rows * 32 * s, est: estOf(item.title) });
}

// greedy masonry: each card goes to the column shortest by estimate, then stacks by its real height
function masonry(cards, cols, w, gap) {
    const fill = new Array(cols).fill(0);
    const ys = new Array(cols).fill(0);
    const places = {};
    for (const card of cards) {
        const col = fill.indexOf(Math.min(...fill));
        fill[col] += card.est + gap;
        places[card.key] = { x: col * (w + gap), y: ys[col], w, h: card.h };
        ys[col] += card.h + gap;
    }
    return { places, height: Math.max(0, Math.max(...ys) - gap) };
}

// "(1440*32)/9" reads as "(1440 × 32) ÷ 9"
function pretty(expression) {
    return expression.replace(/\s*([-+*\/=×÷])\s*/g, " $1 ").replace(/\*/g, "×").replace(/\//g, "÷").replace(/\(\s+/g, "(").replace(/\s+\)/g, ")").replace(/\s+/g, " ").trim();
}
