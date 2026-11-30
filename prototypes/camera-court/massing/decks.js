import { surfaces, heights, contains, lifts, shaft, stairs, columns, landings } from "./plan.js";
import { cabinPoint } from "./landings.js";
import { paint as p, cyl, sleeve, hoop } from "./kit.js";
import { platforms } from "./city-rail.js";

function sorted(values) {
    return [...new Set(values.map((v) => +v.toFixed(3)))].sort((a, b) => a - b);
}
function makeDeck(k, level) {
    const rects = surfaces[level],
        h = heights[level],
        trim = level === 1 ? p.gallery : p.upper;
    const gates = landings[level].map((l) => l.gate);
    gates.push(...platforms.filter((s) => s.at.level === level).flatMap((s) => s.gates));
    const xs = sorted([
        ...rects.flatMap((r) => [r[0], r[0] + r[2]]),
        ...gates.filter((g) => g.alongX).flatMap((g) => [g.x - g.halfWidth, g.x + g.halfWidth]),
    ]);
    const zs = sorted([
        ...rects.flatMap((r) => [r[1], r[1] + r[3]]),
        ...gates.filter((g) => !g.alongX).flatMap((g) => [g.z - g.halfWidth, g.z + g.halfWidth]),
    ]);
    const on = (x, z) => rects.some((r) => contains(r, x, z));
    function inGate(line, u, alongX) {
        return gates.some(
            (g) =>
                g.alongX === alongX &&
                Math.abs((alongX ? g.z : g.x) - line) < 0.002 &&
                Math.abs((alongX ? g.x : g.z) - u) < g.halfWidth,
        );
    }
    // Coalesce each stripe into one slab. Rails only follow the union's exterior.
    for (let j = 0; j < zs.length - 1; j++) {
        const z = (zs[j] + zs[j + 1]) / 2,
            d = zs[j + 1] - zs[j];
        let begin = null;
        for (let i = 0; i < xs.length; i++) {
            const filled = i + 1 < xs.length && on((xs[i] + xs[i + 1]) / 2, z);
            if (filled && begin === null) begin = xs[i];
            if (!filled && begin !== null) {
                const w = xs[i] - begin;
                k.block((begin + xs[i]) / 2, h - 0.3, z, w, 0.6, d, p.plaster, 0, { pavers: true });
                begin = null;
            }
        }
    }
    function edge(a, b) {
        const dx = b[0] - a[0],
            dz = b[1] - a[1],
            len = Math.hypot(dx, dz);
        if (len < 0.2) return;
        const x = (a[0] + b[0]) / 2,
            z = (a[1] + b[1]) / 2;
        k.block(x, h - 0.29, z, dx || 0.12, 0.19, dz || 0.12, trim);
        k.rod([a[0], h + 0.96, a[1]], [b[0], h + 0.96, b[1]], 0.065, p.metal);
        k.rod([a[0], h + 0.34, a[1]], [b[0], h + 0.34, b[1]], 0.034, trim);
        for (let i = 0; i < Math.ceil(len / 3.2); i++) {
            const t = (i + 0.5) / Math.ceil(len / 3.2);
            k.block(a[0] + dx * t, h + 0.48, a[1] + dz * t, 0.085, 0.96, 0.085, p.metal);
        }
    }
    // Merge consecutive boundary spans, so unrelated grid cuts never multiply rail joints.
    function boundaries(lines, marks, isX) {
        for (const line of lines) {
            let run = null,
                prior = 0;
            for (let i = 0; i < marks.length; i++) {
                const u = (marks[i] + (marks[i + 1] ?? marks[i])) / 2;
                const side = (offset) => (isX ? on(u, line + offset) : on(line + offset, u));
                const facing =
                    i + 1 < marks.length && !inGate(line, u, isX) ? Number(side(-0.008)) - Number(side(0.008)) : 0;
                if (run !== null && facing !== prior) {
                    edge(isX ? [run, line] : [line, run], isX ? [marks[i], line] : [line, marks[i]]);
                    run = null;
                }
                if (facing && run === null) run = marks[i];
                prior = facing;
            }
        }
    }
    boundaries(zs, xs, true);
    boundaries(xs, zs, false);
}
function flight(k, f) {
    const dx = f.b.x - f.a.x,
        dz = f.b.z - f.a.z,
        run = Math.hypot(dx, dz),
        ux = dx / run,
        uz = dz / run;
    const low = heights[f.a.level],
        rise = heights[f.b.level] - low,
        n = Math.ceil(rise / 0.185);
    const g = (t, off = 0, extra = 0) => [f.a.x + dx * t + uz * off, low + rise * t + extra, f.a.z + dz * t - ux * off];
    for (let i = 0; i < n; i++) {
        const [x, y, z] = g((i + 0.5) / n);
        k.block(x, y - 0.23, z, dx ? run / n + 0.007 : f.width, 0.46, dz ? run / n + 0.007 : f.width, p.plaster, 0, { pavers: true });
    }
    for (const sign of [-1, 1]) {
        const off = sign * (f.width / 2 - 0.05);
        k.rod(g(0, off, 0.96), g(1, off, 0.96), 0.07, p.metal);
        k.rod(g(0, off, -0.22), g(1, off, -0.22), 0.16, p.gallery);
        for (let t = 0.035; t < 1; t += 0.105) k.rod(g(t, off, -0.2), g(t, off, 0.96), 0.043, p.metal);
    }
}
export function infrastructure(k) {
    makeDeck(k, 1);
    makeDeck(k, 2);
    makeDeck(k, 3);
    for (const { x, z, h } of columns) {
        k.put(cyl(0.4, 0.53, h - 0.35, 12), x, (h - 0.35) / 2, z, p.stone);
        k.put(cyl(0.96, 0.4, 0.65, 16), x, h - 0.78, z, p.plaster);
    }
    // The west gallery cantilevers from the Starline kerb. Its supports are
    // on the service side of the café, beside the stair.
    for (const z of [-22.4, -8.5]) {
        k.rod([-89.96, 6.05, z], [-93.28, 8.94, z], 0.23, p.stone);
        k.block(-91.88, 8.87, z, 4.2, 0.39, 0.55, p.stone);
    }
    for (const x of [-83.3, -71, -50.5, -41.7]) {
        k.rod([x, 6.3, 5], [x, 8.91, 10.7], 0.32, p.stone);
        k.block(x, 8.83, 7.9, 0.67, 0.46, 6.2, p.stone);
    }
    for (const f of stairs) flight(k, f);
    for (const l of lifts) {
        const s = shaft(l),
            top = heights[l.stops.at(-1)] + 3.25;
        k.put(sleeve(s.r, top), s.x, top / 2, s.z, p.water, { glass: true, yaw: l.yaw });
        for (let j = 0; j < l.stops.length; j++) {
            const y = heights[l.stops[j]],
                next = j + 1 < l.stops.length ? heights[l.stops[j + 1]] : top;
            if (next - y > 2.75)
                k.put(sleeve(s.r, next - y - 2.55, -0.68, 1.36), s.x, (next + y + 2.55) / 2, s.z, p.water, {
                    glass: true,
                    yaw: l.yaw,
                });
            k.put(hoop(s.r, 0.066), s.x, y + 0.12, s.z, p.brass);
            k.put(hoop(s.r, 0.06), s.x, y + 2.52, s.z, p.metal);
            // Flat threshold meets the sliding doors on the public side.
            const sill = cabinPoint(l, 0, 1.6);
            k.block(sill.x, y - 0.046, sill.z, 1.88, 0.1, 1.03, p.cap, 0.07, { yaw: l.yaw });
        }
        for (const a of [-2.45, -1.05, 1.05, 2.45]) {
            const { x, z } = cabinPoint(l, (s.r - 0.03) * Math.sin(a), (s.r - 0.03) * Math.cos(a));
            k.put(cyl(0.047, 0.06, top, 8), x, top / 2, z, p.metal);
        }
        for (const side of [-1, 1]) {
            const jamb = cabinPoint(l, side * 1.03, 1.3);
            k.put(cyl(0.085, 0.095, top, 8), jamb.x, top / 2, jamb.z, p.metal);
        }
        k.put(cyl(s.r + 0.32, s.r + 0.24, 0.24, 40), s.x, top + 0.06, s.z, p.cap);
        k.put(hoop(s.r + 0.25, 0.052), s.x, top - 0.06, s.z, p.brass);
        k.put(cyl(s.r + 0.12, s.r + 0.24, 0.14, 32), s.x, 0.05, s.z, p.stone);
    }
}
