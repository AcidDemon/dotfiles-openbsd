.pragma library

// The island's outline: one polygon of right angles whose corners are rounded outwards and
// filleted inwards, as an SVG path. A vertex is [x, y, radius, reach along the horizontal,
// reach along the vertical]; the radius counts where the corner points out, the reaches where
// it points in. Vertices run clockwise.

// 0 to 1 between two moments, landing softly and never past the end
function ease(time, from, to) {
    const x = Math.max(0, Math.min(1, (time - from) / (to - from)));
    return 1 - Math.pow(1 - x, 5);
}

// without doubled points and points on a straight line
function corners(vertices) {
    const bend = (vertex, i, all) => {
        const [px, py] = all[(i + all.length - 1) % all.length];
        const [x, y] = vertex;
        const [nx, ny] = all[(i + 1) % all.length];
        return Math.abs(x - px) + Math.abs(y - py) > 0.4 && Math.abs((x - px) * (ny - y) - (y - py) * (nx - x)) > 0.01;
    };
    // one at a time: dropping a point changes what its neighbours are
    const kept = vertices.slice();
    for (let i; (i = kept.findIndex((vertex, at) => !bend(vertex, at, kept))) >= 0;) kept.splice(i, 1);
    return kept;
}

function path(vertices) {
    const points = corners(vertices);
    const at = (x, y) => `${x.toFixed(2)} ${y.toFixed(2)}`;
    let out = "";
    points.forEach(([x, y, radius, across = 0, down = 0], i) => {
        const before = points[(i + points.length - 1) % points.length];
        const after = points[(i + 1) % points.length];
        const inX = before[0] - x, inY = before[1] - y;
        const outX = after[0] - x, outY = after[1] - y;
        const inLength = Math.abs(inX) + Math.abs(inY);
        const outLength = Math.abs(outX) + Math.abs(outY);
        const convex = inY * outX - inX * outY > 0;
        const round = Math.min(radius, inLength / 2, outLength / 2);
        const a = convex ? round : Math.min(inX !== 0 ? across : down, inLength / 2);
        const b = convex ? round : Math.min(outX !== 0 ? across : down, outLength / 2);
        // from the corner to where the curve starts and ends
        const ux = inX / inLength * a, uy = inY / inLength * a;
        const wx = outX / outLength * b, wy = outY / outLength * b;
        // a quarter ellipse as two quadratics
        out += `${i ? "L" : "M"}${at(x + ux, y + uy)}`
            + `Q${at(x + ux * 0.5858, y + uy * 0.5858)} ${at(x + (ux + wx) * 0.2929, y + (uy + wy) * 0.2929)}`
            + `Q${at(x + wx * 0.5858, y + wy * 0.5858)} ${at(x + wx, y + wy)}`;
    });
    return out + "Z";
}

// neighbours that end almost level share the lower edge, so every step is a real one
function skyline(bottoms, least) {
    const result = bottoms.slice();
    for (let pass = 0; pass < 2; pass++) {
        for (let i = 0; i < result.length - 1; i++) {
            if (Math.abs(result[i] - result[i + 1]) < least) result[i] = result[i + 1] = Math.max(result[i], result[i + 1]);
        }
    }
    return result;
}

// the pill, and below `shoulder` a body whose columns run from edges[i] to edges[i + 1]
function hub(center, pill, top, shoulder, edges, bottoms) {
    const left = center - pill / 2, right = center + pill / 2;
    const lowest = Math.max.apply(null, bottoms);
    if (lowest < shoulder + 0.5) return path([[left, top, 19], [right, top, 19], [right, lowest, 19], [left, lowest, 19]]);
    const ends = bottoms.map(bottom => Math.max(bottom, shoulder + 0.5));
    const last = ends.length;
    const vertices = [[left, top, 19], [right, top, 19], [right, shoulder, 0, 20, 12], [edges[last], shoulder, 30]];
    for (let i = last - 1; i >= 0; i--) {
        vertices.push([edges[i + 1], ends[i], 34, 26, 26], [edges[i], ends[i], 34, 26, 26]);
    }
    vertices.push([edges[0], shoulder, 30], [left, shoulder, 0, 20, 12]);
    return path(vertices);
}

// Where each drop hangs: `grow` runs 0 to 1, width and height are its full size. A neck joins
// a drop to the one above and goes with it; the first drop joins the pill directly.
function hang(drops, pill, shoulder, neck, gap) {
    let y = shoulder;
    let above = 0;
    return drops.map(drop => {
        y += gap * Math.min(1, above * 4, drop.grow * 4);
        const joint = above > 0 ? neck : pill;
        const height = drop.height * drop.grow;
        const placed = { y, width: joint + (drop.width - joint) * Math.min(1, drop.grow * 1.6), height };
        y += height;
        above = Math.max(above, drop.grow);
        return placed;
    });
}

// the pill and its hanging drops
function chain(center, pill, top, rest, shoulder, neck, placed) {
    const drops = placed.filter(drop => drop.height > 0.5);
    if (drops.length === 0) return hub(center, pill, top, shoulder, [], [rest]);
    const side = [[pill / 2, top, 19]];
    drops.forEach((drop, i) => {
        const joint = i === 0 ? pill : neck;
        const from = i === 0 ? drop.y : drops[i - 1].y + drops[i - 1].height;
        side.push([joint / 2, from, 0, 30, 14], [joint / 2, drop.y, 0, 30, 14]);
        side.push([drop.width / 2, drop.y, 26], [drop.width / 2, drop.y + drop.height, 26]);
    });
    return path(side.map(([x, ...rest]) => [center + x, ...rest])
        .concat(side.reverse().map(([x, ...rest]) => [center - x, ...rest])));
}
