.pragma library

// one section per app in the order of the entries; everything quiet shares the last one
function sections(entries) {
    const out = [];
    for (const entry of entries) {
        const quiet = entry.level === "low";
        const key = quiet ? "low" : `app ${entry.app}`;
        let section = out.find(s => s.key === key);
        if (!section) out.push(section = { key, quiet, entries: [] });
        section.entries.push(entry);
    }
    return out;
}

// A masonry that stays calm: a section keeps its column (`homes`) when others go, new ones take the
// shortest. Only a column that ran empty deals all of them again.
function arrange(sizes, cols, w, gap, homes) {
    const known = s => homes[s.key] < cols;
    if (new Set(sizes.filter(known).map(s => homes[s.key])).size < cols) homes = {};
    const fill = new Array(cols).fill(0);
    for (const s of sizes.filter(known)) fill[homes[s.key]] += s.h + gap;
    const ys = new Array(cols).fill(0);
    const next = {}, places = {};
    for (const s of sizes) {
        const col = known(s) ? homes[s.key] : fill.indexOf(Math.min(...fill));
        if (!known(s)) fill[col] += s.h + gap;
        next[s.key] = col;
        places[s.key] = { x: col * (w + gap), y: ys[col] };
        ys[col] += s.h + gap;
    }
    return { places, homes: next, height: Math.max(0, Math.max(...ys) - gap) };
}
