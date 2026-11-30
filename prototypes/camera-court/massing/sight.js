// Only test the few opaque masses that a cell member can actually disappear behind.
// The depth buffer clips the coloured profile to the precise silhouette of the rendered wall.
import { nave } from "./orbit-plan.js";
import { masses, surfaces, heights, columns } from "./plan.js";
import { localTowers } from "./tower-sites.js";
import { lines } from "./city-rail.js";
import { broadcast, tidal, zephyr, zephyrPortals } from "./three-districts.js";
const boxes = [];
function box(r, low, high) {
    boxes.push([r[0], low, r[1], r[0] + r[2], high, r[1] + r[3]]);
}
function localBox(d, x, z, w, depth, low, high) {
    box([d.origin[0] + x, d.origin[1] + z, w, depth], low, high);
}
localBox(broadcast, -16, -12, 31, 5.4, 12.8, 13.5);
localBox(tidal, -21, -22, 46, 6, 13.2, 14.1);
localBox(tidal, 13, -14, 10, 10, 0, 5.8);
localBox(zephyr, -7.16, -20.4, 8.02, 38.8, 7.37, 12.96);
localBox(zephyr, -11.87, 4, 17.44, 14.4, 8.75, 17.0);
for (const z of zephyrPortals) localBox(zephyr, -14, z - 0.8, 28, 1.6, 0, 24.5);
localBox(zephyr, -8.6, -0.5, 17.2, 1, 18.36, 24.1);
for (const x of [-8.15, 8.15]) localBox(zephyr, x - 0.37, -11.75, 0.74, 23.5, 17.72, 18.58);
for (const m of masses) {
    if (m.id === "clock_hall") {
        box(m.rect, 0, 22.9);
        const [x, z, w, d] = m.rect;
        for (const left of [x, x + w * 0.803]) box([left, z, w * 0.197, d], 22.9, m.h + 1.77);
        box(m.rect, m.h + 0.5, m.h + 0.52 + w * 0.44);
    } else box(m.rect, 0, m.h);
}
// A tall neighbour can come between the follow camera and the cell at wide zoom.
// The depth test limits each profile to geometry actually drawn in this box.
for (const { x, z, w, d, h, base = 0 } of localTowers) box([x - w / 2, z - d / 2, w, d], base, h);
box([30, -32, 24, 14], 3.5, 11);
box([40.6, -0.85, 15.1, 5.25], 27.44, 28.3);
box(
    [nave.x - nave.length / 2, nave.z - nave.radius, nave.length, nave.radius * 2],
    nave.spring,
    nave.spring + nave.rise + 0.6,
);
for (const l of [1, 2, 3]) for (const r of surfaces[l]) box(r, heights[l] - 0.6, heights[l]);
for (const p of columns) box([p.x - 0.46, p.z - 0.46, 0.92, 0.92], 0, p.h);
// The depth buffer still supplies the silhouette. These coarse ranges also
// cover a passing carriage when it moves between the street camera and the cell.
for (const line of lines) {
    const { outline, height } = line;
    for (let i = 0; i < outline.length - 1; i += 7) {
        const span = outline.slice(i, i + 8),
            xs = span.map((p) => p[0]),
            zs = span.map((p) => p[1]);
        const x = Math.min(...xs) - 1.7,
            z = Math.min(...zs) - 1.7;
        box([x, z, Math.max(...xs) + 1.7 - x, Math.max(...zs) + 1.7 - z], height - 2.5, height + 2.8);
    }
    for (const s of line.stops) box(s.platform, height + 3.55, height + 5.45);
}
function hits(b, x, y, z, dx, dy, dz) {
    let lo = 0,
        hi = 0.975;
    for (let ax = 0; ax < 3; ax++) {
        const v = ax === 0 ? x : ax === 1 ? y : z,
            d = ax === 0 ? dx : ax === 1 ? dy : dz;
        if (Math.abs(d) < 1e-6) {
            if (v < b[ax] || v > b[ax + 3]) return false;
            continue;
        }
        const a = (b[ax] - v) / d,
            c = (b[ax + 3] - v) / d;
        lo = Math.max(lo, Math.min(a, c));
        hi = Math.min(hi, Math.max(a, c));
        if (lo > hi) return false;
    }
    return true;
}
export function screened(camera, a) {
    const dx = a.x - camera.x,
        dz = a.z - camera.z;
    return boxes.some(
        (b) =>
            hits(b, camera.x, camera.y, camera.z, dx, a.y + 1.5 - camera.y, dz) ||
            hits(b, camera.x, camera.y, camera.z, dx, a.y + 0.36 - camera.y, dz),
    );
}
