import assert from "node:assert";
import { readFileSync } from "node:fs";

const src = readFileSync(new URL("../private_desktop/private_bar/private_TrayMenuPlace.js", import.meta.url), "utf8").replace(/^\.pragma library\n/, "");
const P = new Function(src + "; return { place };")();

// a 700 x 600 window, a 250 px wide menu 6 px below its top, a gap of 6 between the boxes
const at = (menuX, width, height, top) => P.place(700, 600, menuX, 6, 250, width, height, top, 6);

// fits on the right: beside the menu, level with its row
assert.deepEqual(at(225, 200, 300, 100), { x: 481, y: 100, width: 200, side: "right" });

// fills the room on the right exactly: stays right
assert.deepEqual(at(225, 219, 300, 100), { x: 481, y: 100, width: 219, side: "right" });

// fits only on the left
assert.deepEqual(at(400, 200, 300, 100), { x: 194, y: 100, width: 200, side: "left" });

// its left edge lands on the window's edge: goes left
assert.deepEqual(at(400, 394, 300, 100), { x: 0, y: 100, width: 394, side: "left" });

// fits on neither side: on the right, cut to the room there
assert.deepEqual(at(225, 300, 300, 100), { x: 481, y: 100, width: 219, side: "right" });

// would end below the window: moved up until it ends inside
assert.deepEqual(at(225, 200, 300, 450), { x: 481, y: 300, width: 200, side: "right" });

// taller than the window below the menu: starts level with the menu
assert.deepEqual(at(225, 200, 700, 450), { x: 481, y: 6, width: 200, side: "right" });
