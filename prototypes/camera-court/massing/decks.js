import { surfaces, heights, contains, lifts, stairs, columns, landings, stairRailExclusions } from "./plan.js";
import { liftFrame } from "./lift-fittings.js";
import { grip, stanchion } from "./transit-trim.js";
import { paint as p, cyl } from "./kit.js";
import { platforms } from "./city-rail.js";
import { stairFlight } from "./stair-flight.js";
import { stairSection } from "./stair-plan.js";

function sorted(values) {
    return [...new Set(values.map((v) => +v.toFixed(3)))].sort((a, b) => a - b);
}
function makeDeck(k, level) {
    const rects = surfaces[level],
        h = heights[level],
        trim = level === 1 ? p.gallery : p.upper;
    const gates = landings[level].map((l) => l.gate);
    const exclusions = stairRailExclusions[level];
    gates.push(...platforms.filter((s) => s.at.level === level).flatMap((s) => s.gates));
    const xs = sorted(rects.flatMap(([x, , w]) => [x, x + w]));
    const zs = sorted(rects.flatMap(([, z, , d]) => [z, z + d]));
    const on = (x, z) => rects.some((r) => contains(r, x, z));
    function inGate(line, u, alongX) {
        return exclusions.some((r) => contains(r, alongX ? u : line, alongX ? line : u, 0.002)) || gates.some(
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
                k.block((begin + xs[i]) / 2, h - stairSection.deckDepth / 2, z, w, stairSection.deckDepth, d, p.plaster, 0, { pavers: true });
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
        k.rod([a[0], h + stairSection.railHeight, a[1]], [b[0], h + stairSection.railHeight, b[1]], 0.065, p.metal, grip(len));
        k.rod([a[0], h + 0.34, a[1]], [b[0], h + 0.34, b[1]], 0.034, trim);
        for (let i = 0; i < Math.ceil(len / 3.2); i++) {
            const t = (i + 0.5) / Math.ceil(len / 3.2);
            k.block(a[0] + dx * t, h + 0.48, a[1] + dz * t, 0.105, 0.96, 0.105, p.metal, 0, stanchion);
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
    const railXs = sorted([...xs, ...exclusions.flatMap(([x, , w]) => [x, x + w]),
        ...gates.filter((g) => g.alongX).flatMap((g) => [g.x - g.halfWidth, g.x + g.halfWidth])]);
    const railZs = sorted([...zs, ...exclusions.flatMap(([, z, , d]) => [z, z + d]),
        ...gates.filter((g) => !g.alongX).flatMap((g) => [g.z - g.halfWidth, g.z + g.halfWidth])]);
    boundaries(zs, railXs, true);
    boundaries(xs, railZs, false);
}
function flight(k, f) {
    const dx = f.b.x - f.a.x,
        dz = f.b.z - f.a.z,
        run = Math.hypot(dx, dz),
        ux = dx / run,
        uz = dz / run;
    const low = heights[f.a.level], rise = heights[f.b.level] - low;
    const g = (t, off = 0, extra = 0) => [f.a.x + dx * t + uz * off, low + rise * t + extra, f.a.z + dz * t - ux * off];
    k.put(stairFlight(run, rise, f.width), ...g(0.5), p.plaster, { yaw: -Math.atan2(dz, dx), pavers: true });
    for (const sign of [-1, 1]) {
        const off = sign * (f.width / 2 - 0.05);
        k.rod(g(0, off, stairSection.railHeight), g(1, off, stairSection.railHeight), 0.07, p.metal, grip(Math.hypot(run, rise)));
        k.rod(g(0, off, -0.22), g(1, off, -0.22), 0.16, p.gallery);
        for (let t = 0.035; t < 1; t += 0.105) k.rod(g(t, off, -0.2), g(t, off, 0.96), 0.051, p.metal, stanchion);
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
    // Share the tall Starline and Clock Hall piers between decks. One kerb pier
    // carries the middle of the southern span. The north gallery bears on its street wall.
    for (const [x, z, bx, bz] of [
        [-86.8, -19.8, -92.1, -19.8], [-94.3, 4.85, -92.1, 4.85],
        [-85.7, 4.85, -85.7, 9.8], [-71, 5, -71, 9.8], [-42.8, 4.88, -42.8, 9.8],
        [-66.2, -28.15, -66.2, -24.6], [-52, -28.15, -52, -24.6], [-38, -28.15, -38, -24.6],
    ]) {
        k.rod([x, 6.55, z], [bx, 8.83, bz], 0.27, p.stone);
        k.block((x + bx) / 2, 8.76, (z + bz) / 2,
            Math.abs(x - bx) + 0.59, 0.44, Math.abs(z - bz) + 0.59, p.stone);
    }
    k.block(-61.9, 8.64, 9.8, 60.4, 0.55, 0.65, p.plaster);
    for (const f of stairs) flight(k, f);
    for (const lift of lifts) liftFrame(k, lift, heights);
}
