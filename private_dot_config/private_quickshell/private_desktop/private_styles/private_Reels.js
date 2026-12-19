.pragma library

// the parts in the order the wheels stop
var parts = ["Bar", "Launcher", "Notifications", "Lock screen", "Power menu"];
var families = [
    { name: "Classic", styles: ["classic", "drawer", "classic", "classic", "classic"] },
    { name: "Capsule", styles: ["capsule", "capsule", "capsule", "capsule", "capsule"] },
    { name: "Launchpad", styles: ["launchpad", "launchpad", "dayboard", "launchpad", "launchpad"] },
    { name: "Orrery", styles: ["orrery", "orrery", "orrery", "orrery", "orrery"] },
    { name: "Sidecar", styles: ["sidecar", "sidecar", "sidecar", "sidecar", "sidecar"] },
    { name: "Chamfer", styles: ["chamfer", "chamfer", "chamfer", "chamfer", "chamfer"] }
];
// styles without a family, per part
var extras = [["slash"], [], ["island", "timeline", "bento"], ["tag"], []];
// names that are more than the slug with a capital
var names = { tag: "Hanging tag" };

function mod(i, n) {
    return ((i % n) + n) % n;
}

// what a wheel carries: the styles of the families, then the ones without a family
function ring(part) {
    return families.map(f => f.styles[part]).concat(extras[part]);
}

function label(part, style) {
    return families.find(f => f.styles[part] === style)?.name ?? names[style] ?? style[0].toUpperCase() + style.slice(1);
}

function matches(look, family) {
    return look.filter((style, part) => families[family].styles[part] === style).length;
}

// the family most parts belong to; the bar decides a tie
function baseOf(look) {
    const counts = families.map((f, i) => matches(look, i) + (f.styles[0] === look[0] ? 0.5 : 0));
    return counts.indexOf(Math.max(...counts));
}

// a random family, never the one shown
function otherFamily(base, random) {
    return mod(base + 1 + Math.floor(random() * (families.length - 1)), families.length);
}

// every wheel on its own random style that exists
function wildMix(built, random) {
    return parts.map((name, part) => {
        const list = ring(part).filter(style => built[part].includes(style));
        return list[Math.floor(random() * list.length)];
    });
}

// the shorter way round
function direction(list, from, to) {
    return mod(list.indexOf(to) - list.indexOf(from), list.length) <= list.length / 2 ? 1 : -1;
}

// A quick start over the part `rise` of the time, then slower and slower until it stands still.
function travel(t, rise) {
    const total = rise / 2 + (1 - rise) / 3;
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    if (t < rise) return t * t / (2 * rise) / total;
    const left = (1 - t) / (1 - rise);
    return 1 - left * left * left * (1 - rise) / 3 / total;
}
