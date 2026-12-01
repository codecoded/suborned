import * as T from "three";
import { paint as p, cyl, floorFinish } from "./kit.js";
import { finish } from "./architectural-finishes.js";
import { section } from "./sections.js";
import {
    platformHeight as h,
    stations,
    stationFurniture,
    railPiers,
    bridgePiers,
    forecourtBeds,
} from "./skytrain-route.js";

import { lines, platforms, civicLine, lineOf } from "./city-rail.js";
import { expressPiers } from "./viaduct.js";
import { stationCourts, crownCanopy } from "./station-courts.js";
import { rocketTransfer } from "./rail-precincts.js";
import { guideway, forkedPier, stationWing, waitingBay } from "./skytrain-structures.js";
import { railPaint as r } from "./skytrain-stock.js";

function beam(k, line) {
    const local = line === civicLine,
        h = line.height,
        opt = local ? {} : { viaduct: true };
    guideway(k, line, opt);
    if (!local)
        for (const d of [0, line.length]) {
            const q = line.pose(d),
                yaw = q.heading,
                cushion = d === 0 ? 1 : -1;
            k.block(q.x, h - 0.54, q.z, 1.88, 1.12, 0.48, r.cobalt, 0.1, { ...opt, yaw });
            k.block(
                q.x + q.dx * cushion * 0.24,
                h + 0.12,
                q.z + q.dz * cushion * 0.24,
                1.85,
                0.28,
                0.28,
                p.brass,
                0.08,
                { ...opt, yaw },
            );
        }
    for (const s of local ? railPiers : expressPiers.filter((p) => p.line === line)) forkedPier(k, line, s, opt);
}
function platform(k, s) {
    const inward = s.inward,
        line = lineOf(s),
        h = line.height,
        tint = Number.parseInt(line.color.slice(1), 16);
    if (s.area !== "crown")
        for (const [side, off] of [
            [-1, -10],
            [1, 10],
        ]) {
            const x = s.x + off,
                z = s.z + inward * 6.5;
            // Each end has its own swept platform canopy. Daylight reaches the boarding edge between them.
            const w = s === stations[0] ? 18.25 : 16.15;
            stationWing(k, x, h + 3.68, z, w, 5.65);
            for (const dx of [-5, 5]) {
                const postX = x + dx,
                    postZ = s.z + inward * 7.65;
                k.put(cyl(0.14, 0.22, 2.8, 14), postX, h + 1.4, postZ, r.nickel);
                k.put(cyl(0.22, 0.26, 0.33, 14), postX, h + 0.165, postZ, r.cobalt);
                k.rod([postX, h + 2.42, postZ], [postX + side * 0.7, h + 3.82, z - inward * 1.34], 0.16, p.brass);
                k.rod([postX, h + 2.42, postZ], [postX - side * 0.58, h + 3.82, z + inward * 1.38], 0.17, p.stone);
            }
        }
    // Both enamel faces hang above head height, clear of all three boarding gates.
    const crown = s.area === "crown",
        boardX = s.x - (crown ? 12.4 : 10),
        boardZ = s.z + inward * (crown ? 5.3 : 4.7);
    const boardY = h + (crown ? 3.81 : 3.06),
        ceiling = h + (crown ? 4.55 : 3.68);
    waitingBay(k, s.x + 8.8, h, s.z + inward * (crown ? 6.35 : 8.28), inward);
    const clockX = boardX + 4.02,
        clockY = boardY - 0.05,
        clockZ = boardZ + inward * 0.23;
    k.put(cyl(0.486, 0.486, 0.235, 40).rotateZ(Math.PI / 2), clockX, clockY, clockZ, r.brass);
    k.put(cyl(0.448, 0.448, 0.259, 40).rotateZ(Math.PI / 2), clockX, clockY, clockZ, r.nickel);
    k.block(clockX, (clockY + 0.45 + ceiling) / 2, clockZ, 0.103, ceiling - clockY - 0.45, 0.115, r.brass);
    k.block(boardX, boardY, boardZ, 5.58, 0.73, 0.15, r.brass, 0.065);
    for (const dx of [-1.97, 1.97])
        k.block(boardX + dx, (boardY + ceiling + 0.32) / 2, boardZ, 0.068, ceiling - boardY - 0.32, 0.074, r.nickel);
    k.block(s.x, h + 0.022, s.edge + inward * 0.34, s.platform[2] - 0.5, 0.035, 0.34, tint, 0, floorFinish.boarding);
    for (const g of s.gates)
        k.block(g.x, h + 0.025, s.edge + inward * 0.65, 1.65, 0.046, 0.18, p.brass, 0, floorFinish.metal);
}
function bridge(k, x, z0, z1, y, width, rise, bowEnd = z1) {
    const run = z1 - z0;
    for (const side of [-1, 1]) {
        const edge = x + side * (width / 2 + 0.12),
            sample = (t) => [edge, y + 0.22 + 4 * rise * t * (1 - t), z0 + t * (bowEnd - z0)];
        for (let i = 0; i < 10; i++) k.rod(sample(i / 10), sample((i + 1) / 10), 0.155, p.cap);
        for (const t of [0.18, 0.34, 0.5, 0.66, 0.82])
            k.rod([edge, y - 0.18, sample(t)[2]], sample(t), 0.065, r.cobalt);
        k.block(edge, y - 0.35, (z0 + z1) / 2, 0.27, 0.52, run, r.cobalt);
        const arch = (t) => -0.73 - rise * 1.18 * (2 * t - 1) ** 2;
        const upper = Array.from({ length: 15 }, (_, i) => [(i / 14 - 0.5) * run, arch(i / 14)]);
        const lower = upper.map(([u, v]) => [u, v - 0.48 - 0.35 * (u / (run / 2)) ** 2]).reverse();
        k.put(section([...upper, ...lower], 0.54), edge, y, (z0 + z1) / 2, p.plaster, { yaw: Math.PI / 2 });
        for (const t of [0.12, 0.25, 0.75, 0.88]) {
            const top = arch(t),
                at = z0 + t * run;
            k.block(edge, y + (top - 0.43) / 2, at, 0.48, -0.43 - top, 0.31, p.cap);
        }
    }
}
export function skytrainWorks(k) {
    for (const line of lines) beam(k, line);
    stationCourts(k);
    crownCanopy(k);
    for (const [x, z, w, d] of forecourtBeds) {
        k.block(x, 0.25, z, w, 0.5, d, p.cap, 0.75);
        k.block(x, 0.55, z, w - 0.36, 0.16, d - 0.38, 0x6f9380, 0.54);
        for (const off of [-0.3, 0, 0.3]) {
            k.put(cyl(0.09, 0.13, 1.05, 8), x + w * off, 0.96, z, p.brass);
            k.put(new T.SphereGeometry(0.86, 10, 8).scale(0.78, 1.56, 0.7), x + w * off, 2.08, z, 0x739183);
        }
    }
    for (const s of platforms) platform(k, s);
    for (const b of stationFurniture.filter((s) => s.bench)) {
        k.block(b.x, h + 0.5, b.z, 2.96, 0.18, 0.55, 0x77503b, 0.14, {surface:finish.walnut});
        for (const dx of [-0.98, 0.98]) k.block(b.x + dx, h + 0.22, b.z, 0.14, 0.44, 0.34, p.metal);
    }
    // The under-deck girder carries the junction. Seat the raised bow on the
    // approach side so it cannot run through the Rocket Market flight.
    const junction = rocketTransfer.a.z - rocketTransfer.width / 2 - 0.24;
    bridge(k, -40.825, 4.15, 22.7, h, 5.05, 3.18, junction);
    bridge(k, -74.675, 12.8, 22.55, 9.43, 4.35, 1.78);
    // The side bay looks along the café court without roofing its pavement.
    k.block(-82, h - 0.58, -7.6, 5.35, 0.45, 8.15, r.cobalt, 0.42);
    for (const z of [-10.7, -4.5]) k.rod([-85.2, h - 2.8, z], [-80.15, h - 0.55, z], 0.22, p.plaster);
    // Cantilevers meet the actual Starline piers below the face of each span.
    const westPiers = bridgePiers.filter(([x, , level]) => level === 2 && x < -85);
    for (let i = 1; i < westPiers.length; i++) {
        const [ax, az] = westPiers[i - 1],
            [bx, bz] = westPiers[i];
        k.block(-87.81, h - 0.76, (az + bz) / 2, 0.44, 0.65, bz - az, r.cobalt, 0.14);
        k.rod([ax, h - 3, az], [-87.82, h - 0.69, az + 2.75], 0.21, p.stone);
        k.rod([bx, h - 3, bz], [-87.82, h - 0.69, bz - 2.75], 0.21, p.stone);
    }
}
