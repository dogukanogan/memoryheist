// Records the browser version's searches so the Godot port can be checked against them.
// Run from this folder: node make_golden.js
const fs = require("fs");
const path = require("path");
const S = require("../../search.js");
let seed = 465;
const random = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
const cases = [];
function record(rows, start, goal) {
  const maze = S.makeMaze(rows);
  for (const algorithm of Object.keys(S.algorithms)) {
    const r = S.search(maze, start, goal, algorithm);
    cases.push({ rows, start, goal, algorithm, found: r.found, path: r.path, cost: r.cost ?? -1,
      expanded: r.expanded, frontier: [...r.frontier].sort((a, b) => a - b) });
  }
}
const m = S.maze;
const facility = Array.from({ length: m.height }, (_, y) => m.tiles.slice(y * m.width, (y + 1) * m.width));
record(facility, m.hunter, m.player);
for (let i = 0; i < 40; i++) {
  const w = 6 + Math.floor(random() * 12), h = 5 + Math.floor(random() * 9);
  const rows = Array.from({ length: h }, () => Array.from({ length: w }, () => {
    const r = random();
    return r < .26 ? "#" : r < .36 ? "w" : r < .48 ? "m" : r < .55 ? "g" : ".";
  }).join(""));
  const open = [...rows.join("")].flatMap((t, index) => t === "#" ? [] : [index]);
  const pick = () => open[Math.floor(random() * open.length)];
  record(rows, pick(), pick());
}
fs.writeFileSync(path.join(__dirname, "golden.json"), JSON.stringify(cases));
console.log(cases.length + " searches recorded");
