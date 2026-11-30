import * as T from "three";
import { paint as p, cyl, floorFinish } from "./kit.js";
import { oval, shell, section } from "./sections.js";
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
// A sweep shares its cross-section at every sample. The train samples the same
// centreline analytically, including the join between the two return bends.
function sweep(poses, profile, closed, origin) {
    const vertices = [],
        indices = [];
    for (const q of poses)
        for (const [out, y] of profile) vertices.push(q.x - origin.x + q.dz * out, y, q.z - origin.z - q.dx * out);
    const n = profile.length;
    for (let j = 0; j < poses.length - 1; j++)
        for (let k = 0; k < (closed ? n : n - 1); k++) {
            const a = j * n + k,
                b = j * n + ((k + 1) % n);
            indices.push(a, b, b + n, a, b + n, a + n);
        }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
    g.setIndex(indices);
    g.computeVertexNormals();
    return g;
}
function beam(k, line) {
    const local = line === civicLine,
        h = line.height,
        opt = local ? {} : { viaduct: true };
    const chunks = local ? 18 : Math.ceil(line.length / 58),
        steps = local ? 10 : 14;
    const section = [
        [-0.45, -1.48],
        [0.45, -1.48],
        [0.89, -0.44],
        [0.89, -0.15],
        [0.7, 0],
        [-0.7, 0],
        [-0.89, -0.15],
        [-0.89, -0.44],
    ];
    for (let i = 0; i < chunks; i++) {
        const poses = Array.from({ length: steps + 1 }, (_, j) => line.pose((line.length * (i + j / steps)) / chunks)),
            o = poses[steps / 2];
        k.put(sweep(poses, section, true, o), o.x, h - 1, o.z, p.cap, opt);
        for (const side of [-1, 1]) {
            const stripe = [
                [side * 0.896, -0.43],
                [side * 0.896, -0.19],
            ];
            if (side < 0) stripe.reverse();
            k.put(sweep(poses, stripe, false, o), o.x, h - 1, o.z, p.gallery, opt);
        }
    }
    if (!local)
        for (const d of [0, line.length]) {
            const q = line.pose(d),
                yaw = q.heading,
                cushion = d === 0 ? 1 : -1;
            k.block(q.x, h - 0.54, q.z, 1.88, 1.12, 0.48, p.gallery, 0.1, { ...opt, yaw });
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
    for (const s of local ? railPiers : expressPiers.filter((p) => p.line === line)) {
        const foot = [s.x, 0, s.z],
            shoulder = [s.x, local ? 17.1 : h - 10, s.z];
        k.put(
            cyl(local ? 0.63 : 0.82, local ? 0.96 : 1.16, shoulder[1], 12),
            foot[0],
            shoulder[1] / 2,
            foot[2],
            p.plaster,
            opt,
        );
        k.put(cyl(0.75, 1.12, 0.63, 12), s.x, 0.315, s.z, p.stone, opt);
        for (const side of [-1, 1]) {
            const x = s.headX + side * s.dx * 2.25,
                z = s.headZ + side * s.dz * 2.25;
            k.rod(shoulder, [x, h - 2.52, z], local ? 0.48 : 0.68, p.plaster, opt);
            k.block(x, h - 2.55, z, 1.55, 0.36, 1.2, p.upper, 0.19, { ...opt, yaw: Math.atan2(s.dx, s.dz) });
        }
    }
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
            k.put(
                shell(oval, [
                    [0, w - 1.1, 4.9],
                    [0.22, w, 5.65],
                    [0.48, w - 0.18, 5.5],
                    [0.72, w - 1.8, 4.15],
                ]),
                x,
                h + 3.68,
                z,
                p.cap,
            );
            k.put(
                shell(oval, [
                    [0, w + 0.04, 5.68],
                    [0.16, w + 0.04, 5.68],
                ]),
                x,
                h + 3.9,
                z,
                line === civicLine ? p.gallery : tint,
            );
            k.block(x, h + 4.43, z, w * 0.63, 0.23, 2.32, p.glazing, 0.9, { window: true });
            for (const dx of [-5, 5]) {
                const postX = x + dx,
                    postZ = s.z + inward * 7.65;
                k.put(cyl(0.16, 0.28, 2.8, 12), postX, h + 1.4, postZ, p.stone);
                k.rod([postX, h + 2.42, postZ], [postX + side * 0.7, h + 3.82, z - inward * 1.34], 0.16, p.brass);
                k.rod([postX, h + 2.42, postZ], [postX - side * 0.58, h + 3.82, z + inward * 1.38], 0.17, p.stone);
            }
        }
    k.block(
        s.x,
        h + 0.022,
        s.edge + inward * 0.34,
        s.platform[2] - 0.5,
        0.035,
        0.34,
        line === civicLine ? p.upper : tint,
        0, floorFinish.boarding,
    );
    for (const g of s.gates) k.block(g.x, h + 0.025, s.edge + inward * 0.65, 1.65, 0.046, 0.18, p.brass, 0, floorFinish.metal);
}
function bridge(k, x, z0, z1, y, width, rise, bowEnd = z1) {
    const run = z1 - z0;
    for (const side of [-1, 1]) {
        const edge = x + side * (width / 2 + 0.12),
            sample = (t) => [edge, y + 0.22 + 4 * rise * t * (1 - t), z0 + t * (bowEnd - z0)];
        for (let i = 0; i < 10; i++) k.rod(sample(i / 10), sample((i + 1) / 10), 0.155, p.cap);
        for (const t of [0.18, 0.34, 0.5, 0.66, 0.82])
            k.rod([edge, y - 0.18, sample(t)[2]], sample(t), 0.065, p.gallery);
        k.block(edge, y - 0.35, (z0 + z1) / 2, 0.27, 0.52, run, p.gallery);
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
        k.block(b.x, h + 0.5, b.z, 2.96, 0.18, 0.55, p.gallery, 0.14);
        for (const dx of [-0.98, 0.98]) k.block(b.x + dx, h + 0.22, b.z, 0.14, 0.44, 0.34, p.metal);
    }
    // The under-deck girder carries the junction. Seat the raised bow on the
    // approach side so it cannot run through the Rocket Market flight.
    const junction = rocketTransfer.a.z - rocketTransfer.width / 2 - 0.24;
    bridge(k, -40.825, 4.15, 22.7, h, 5.05, 3.18, junction);
    bridge(k, -74.675, 12.8, 22.55, 9.43, 4.35, 1.78);
    // The side bay looks along the café court without roofing its pavement.
    k.block(-82, h - 0.58, -7.6, 5.35, 0.45, 8.15, p.gallery, 0.42);
    for (const z of [-10.7, -4.5]) k.rod([-85.2, h - 2.8, z], [-80.15, h - 0.55, z], 0.22, p.plaster);
    // Cantilevers meet the actual Starline piers below the face of each span.
    const westPiers = bridgePiers.filter(([x, , level]) => level === 2 && x < -85);
    for (let i = 1; i < westPiers.length; i++) {
        const [ax, az] = westPiers[i - 1],
            [bx, bz] = westPiers[i];
        k.block(-87.81, h - 0.76, (az + bz) / 2, 0.44, 0.65, bz - az, p.gallery, 0.14);
        k.rod([ax, h - 3, az], [-87.82, h - 0.69, az + 2.75], 0.21, p.stone);
        k.rod([bx, h - 3, bz], [-87.82, h - 0.69, bz - 2.75], 0.21, p.stone);
    }
}
