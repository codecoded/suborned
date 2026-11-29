// Only test the few opaque masses that a cell member can actually disappear behind.
// The depth buffer clips the coloured profile to the precise silhouette of the rendered wall.
import { masses, surfaces, heights, columns } from "./plan.js";
import { localTowers } from "./tower-sites.js";
const boxes = [];
function box(r, low, high) {
    boxes.push([r[0], low, r[1], r[0] + r[2], high, r[1] + r[3]]);
}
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
for (const l of [1, 2]) for (const r of surfaces[l]) box(r, heights[l] - 0.6, heights[l]);
for (const p of columns) box([p.x - 0.46, p.z - 0.46, 0.92, 0.92], 0, p.h);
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
