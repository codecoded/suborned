import { paint as p, cyl, floorFinish } from "./kit.js";
import { oval, shell } from "./sections.js";
import { outerPrecincts, forecourtPostOffsets } from "./rail-precincts.js";
import { sphereLine, sunsetLine, expressHeight as h } from "./city-rail.js";
// The two faces of the Crown island share one butterfly roof and a central spine.
export function crownCanopy(k) {
    const north = sunsetLine.stops.at(-1),
        south = sphereLine.stops.at(-1),
        x = north.x,
        z = (north.z + south.z) / 2;
    for (const [off, len] of [
        [-12.4, 13.4],
        [0, 9.5],
        [12.4, 13.4],
    ]) {
        k.put(
            shell(oval, [
                [0, len - 1.25, 6.45],
                [0.34, len, 7.75],
                [0.53, len - 0.35, 7.44],
                [0.81, len - 1.5, 5.75],
            ]),
            x + off,
            h + 4.55,
            z,
            p.cap,
        );
        for (const sign of [-1, 1]) {
            k.rod([x + off, h + 2.8, z], [x + off + sign * 1.8, h + 4.64, z + sign * 2.69], 0.22, p.stone);
            k.block(x + off, h + 4.85, z + sign * 3.66, len * 0.65, 0.18, 0.21, sign > 0 ? 0x40918a : 0xcf9a52, 0.08);
        }
        k.put(cyl(0.23, 0.45, 3.24, 14), x + off, h + 1.62, z, p.stone);
        k.put(cyl(0.34, 0.48, 0.25, 14), x + off, h + 0.125, z, p.gallery);
    }
    for (const off of [-18, 18]) {
        k.block(x + off, h - 2.7, z, 2.8, 4.5, 7, p.plaster, 1);
        k.block(x + off, h - 1.18, z, 4.5, 1.4, 12.4, p.stone, 1);
        k.put(cyl(1.04, 1.48, h - 4.8, 14), x + off, (h - 4.8) / 2, z, p.stone);
    }
}
export function stationCourts(k) {
    // Local porcelain cornice colours. Route stripes on the platforms keep their rail liveries.
    const cornice = { boulevard: 0x52678b, crown: 0x855968, sunset: 0xc48665, park: 0x878357 };
    for (const r of outerPrecincts) {
        const {
                stop: s,
                plot: [x, z, w, d],
                exit,
            } = r,
            side = s.inward,
            tint = cornice[s.area];
        const back = side > 0 ? z + d : z;
        // A sheltered public frontage at the far side leaves the main lift-to-street axis clear.
        const archX = exit.x + 12,
            archZ = back - side * 1.75;
        for (const dx of forecourtPostOffsets) {
            k.put(cyl(0.23, 0.42, 3.45, 10), archX + dx, 1.725, archZ, p.stone);
            k.block(archX + dx, 3.28, archZ, 0.94, 0.46, 1.3, p.cap, 0.23);
        }
        k.block(archX, 3.77, archZ, 17.8, 0.58, 4.25, p.cap, 1.1);
        k.block(archX, 3.87, archZ, 17.96, 0.15, 4.34, tint, 1.05);
        k.block(archX, 4.14, archZ, 14, 0.28, 2.35, p.metal, 0.7);
        for (const off of [-21, -13]) {
            const ax = s.x + off,
                az = back - side * 2;
            k.block(ax, 0.3, az, 4.15, 0.6, 1.88, p.cap, 0.65);
            k.block(ax, 0.62, az, 3.75, 0.16, 1.52, 0x748674, 0.6, floorFinish.planting);
            for (const dx of [-0.9, 0.9]) {
                k.put(cyl(0.13, 0.16, 1.7, 8), ax + dx, 1.45, az, p.stone);
                k.put(cyl(0.32, 0.71, 1.85, 10), ax + dx, 2.76, az, 0x658675);
            }
        }
        for (const dx of [-16, 15]) {
            k.put(cyl(0.7, 1.08, h - 3.15, 12), s.x + dx, (h - 3.15) / 2, s.z + side * 6.9, p.stone);
            k.rod([s.x + dx, h - 5.4, s.z + side * 6.9], [s.x + dx + 2.2, h - 0.65, s.z + side * 3.2], 0.46, p.plaster);
        }
    }
}
