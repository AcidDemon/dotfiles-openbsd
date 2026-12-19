.pragma library

// milliseconds without a message before the axis breaks
const QUIET = 5 * 60000;
const DAY = 24 * 60 * 60000;

// the panel's measures; the gutter is the time column, the spine and the edge
function metrics(screenWidth) {
    const m = screenWidth < 3000
        ? { sheet: 560, pad: 16, edge: 8, spine: 28, time: 62, icon: 32, body: 14, title: 17, label: 13 }
        : { sheet: 600, pad: 18, edge: 8, spine: 30, time: 66, icon: 36, body: 15, title: 18, label: 14 };
    m.gutter = m.edge + m.spine + m.time;
    m.content = m.sheet - m.pad - m.gutter;
    return m;
}

function pad(number) {
    return String(number).padStart(2, "0");
}

function gapLabel(milliseconds) {
    const minutes = Math.round(milliseconds / 60000);
    if (minutes < 60) return `${minutes} min`;
    if (minutes < 24 * 60) return minutes % 60 ? `${Math.floor(minutes / 60)} h ${pad(minutes % 60)}` : `${minutes / 60} h`;
    const days = Math.round(minutes / (24 * 60));
    return `${days} day${days === 1 ? "" : "s"}`;
}

// longer gaps are taller, but only a little
function gapHeight(milliseconds) {
    return Math.round(Math.max(24, Math.min(38, 12 + 4 * Math.log2(milliseconds / 60000))));
}

function gap(key, milliseconds) {
    return { kind: "gap", key: `gap\n${key}`, label: gapLabel(milliseconds), height: gapHeight(milliseconds) };
}

// Entries from now downwards: critical ones pinned on top, then by arrival whatever the urgency.
// A gap is the time from an entry's newest message to the next later one, or to now.
function past(entries, arrivals, now) {
    const at = n => arrivals[n.id] ?? now;
    const rows = entries.map((entry, index) => ({ kind: "entry", key: entry.key, entry, index, times: entry.items.map(at) }));
    const pinned = row => row.entry.level === "critical" ? 1 : 0;
    rows.sort((a, b) => pinned(b) - pinned(a) || b.times[0] - a.times[0] || a.index - b.index);
    const seen = [Math.max(now, ...rows.map(row => row.times[0]))];
    const result = [];
    for (const row of rows) {
        const quiet = Math.min(...seen.filter(time => time >= row.times[0])) - row.times[0];
        if (!pinned(row) && quiet >= QUIET) result.push(gap(row.key, quiet));
        result.push(row);
        seen.push(...row.times);
    }
    return result;
}

function daysBetween(from, to) {
    const utc = iso => Date.UTC(...iso.split("-").map((part, i) => Number(part) - (i === 1 ? 1 : 0)));
    return Math.round((utc(to) - utc(from)) / DAY);
}

// To-dos from the far end down to today: undated, then by due date, overdue last. Done ones stay only if kept.
function future(todos, today, keep) {
    const rows = todos.filter(todo => !todo.done || keep(todo))
        .map(todo => ({ kind: "todo", key: `todo:${todo.id}`, todo, due: todo.due || "9999-99-99", overdue: !todo.done && !!todo.due && todo.due < today }));
    rows.sort((a, b) => a.due !== b.due ? (a.due < b.due ? -1 : 1) : a.todo.id - b.todo.id);
    const result = [];
    let last = today;
    for (const row of rows) {
        if (row.todo.due > last) {
            const days = daysBetween(last, row.todo.due);
            if (days > 2) result.push(gap(row.key, days * DAY));
            last = row.todo.due;
        }
        result.push(row);
    }
    return result.reverse();
}

// for the narrow time column; weekdays are the short names from Sunday on
function dayLabel(iso, today, weekdays) {
    if (!iso) return "anytime";
    if (iso === today) return "today";
    const [year, month, day] = iso.split("-");
    const days = daysBetween(today, iso);
    if (days > 0 && days < 7) return `${weekdays[new Date(Number(year), Number(month) - 1, Number(day)).getDay()]} ${Number(day)}`;
    return year === today.slice(0, 4) ? `${day}.${month}` : `${day}.${month}.${year.slice(2)}`;
}

function timeLabel(milliseconds, now, weekdays) {
    const date = new Date(milliseconds);
    const clock = `${pad(date.getHours())}:${pad(date.getMinutes())}`;
    if (date.toDateString() === new Date(now).toDateString()) return clock;
    return now - milliseconds < 6 * DAY ? `${weekdays[date.getDay()]} ${clock}` : `${pad(date.getDate())}.${pad(date.getMonth() + 1)}`;
}
