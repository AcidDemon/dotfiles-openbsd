.pragma library

function clamp01(v) {
    return Math.max(0, Math.min(1, v));
}

function ease(v) {
    return 1 - Math.pow(1 - v, 3);
}

// a value from a per-slot table, interpolated between slots
function tab(table, at) {
    const a = Math.min(at, table.length - 1);
    const i = Math.floor(a);
    return table[i] + (table[Math.min(i + 1, table.length - 1)] - table[i]) * (a - i);
}

const CARD_GAP = 16;
const ROW_GAP = 10;
const ROW = 58;

// centre of row i, measured from the reticle, while row `focus` is the card
function slotY(i, focus, heights, card) {
    if (i === focus) return 0;
    const dir = Math.sign(i - focus);
    let y = card / 2 + CARD_GAP;
    for (let j = focus + dir; j !== i; j += dir) y += (heights[j] ?? ROW) + ROW_GAP;
    return dir * (y + (heights[i] ?? ROW) / 2);
}

// the same between two slots, while the ring turns
function turnY(i, pos, heights, card) {
    const focus = Math.floor(pos);
    const f = pos - focus;
    const y = slotY(i, focus, heights, card);
    return f === 0 ? y : y + (slotY(i, focus + 1, heights, card) - y) * f;
}

// how many rows fit between the card and `limit`, and where the last one ends
function fit(focus, dir, heights, card, limit) {
    let count = 0;
    let end = card / 2;
    for (let i = focus + dir; i >= 0 && i < heights.length; i += dir) {
        const next = end + (count === 0 ? CARD_GAP : ROW_GAP) + heights[i];
        if (next > limit) break;
        end = next;
        count++;
    }
    return { count, end, hidden: (dir > 0 ? heights.length - 1 - focus : focus) - count };
}

// slider value under a point, measured from the hub; the left half of the dial only, so angles never wrap
function valueAt(dx, dy, from, to) {
    const angle = (Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
    return clamp01((angle - from) / (to - from));
}
