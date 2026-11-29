import * as T from "three";
import { paint as p, cyl, hoop } from "./kit.js";
import { vault } from "./sections.js";
import { sheet, lettering } from "./garden-forms.js";
import { gardenBeds, nave, naveSills, cropAisle } from "./orbit-plan.js";

const leaf = [0x396f62, 0x548773, 0x6c9a73, 0x397b72],
    darkSoil = 0x6c7964;
function palm(k, x, z, h, seed) {
    const bend = 0.47 * Math.sin(seed);
    k.rod([x, 0.5, z], [x + bend * 0.3, h * 0.53, z + 0.09], h * 0.039, 0xa69b7c);
    k.rod([x + bend * 0.3, h * 0.53, z + 0.09], [x + bend, h, z + 0.22], h * 0.028, 0x9d9777);
    const length = h * 0.52;
    for (let n = 0; n < 9; n++) {
        const a = n * 2.39996 + seed,
            ca = Math.cos(a),
            sa = Math.sin(a);
        const span = length * (0.78 + (n % 3) * 0.1);
        const mid = (v) => [ca * span * v, length * (0.82 * Math.sin(v * Math.PI * 0.94) - 0.29 * v), sa * span * v];
        const tri = [];
        for (let i = 0; i < 11; i++) {
            const t = i / 11,
                next = (i + 1) / 11,
                u = mid(t),
                v = mid(next);
            const half = length * 0.22 * (0.13 + Math.sin(Math.PI * (t + 0.035)) ** 0.8);
            for (const side of [-1, 1]) {
                const tip = mid(t + 0.115);
                tip[0] -= sa * side * half;
                tip[2] += ca * side * half;
                tip[1] -= 0.9 * half;
                if (side > 0) tri.push(...v, ...u, ...tip, ...tip, ...u, ...v);
                else tri.push(...u, ...v, ...tip, ...tip, ...v, ...u);
            }
        }
        const g = new T.BufferGeometry();
        g.setAttribute("position", new T.Float32BufferAttribute(tri, 3));
        g.computeVertexNormals();
        k.put(g, x + bend, h, z + 0.22, leaf[n % leaf.length]);
        k.rod(
            [x + bend, h, z + 0.22],
            [x + bend + ca * span * 0.25, h + length * 0.49, z + 0.22 + sa * span * 0.25],
            0.047,
            leaf[3],
        );
    }
}
function flowerBed(k, x, z, w, d, index) {
    k.block(x, 0.25, z, w, 0.48, d, p.stone, Math.min(0.65, d * 0.3));
    k.block(x, 0.505, z, w + 0.1, 0.11, d + 0.12, p.cap, 0.48);
    k.block(x, 0.58, z, w - 0.22, 0.16, d - 0.23, darkSoil, 0.43);
    const along = w > d,
        n = Math.max(2, Math.floor(Math.max(w, d) / 1.65));
    for (let i = 0; i < n; i++) {
        const offset = ((i + 0.5) / n - 0.5) * (along ? w : d);
        const cx = x + (along ? offset : 0.2 * Math.sin(i)),
            cz = z + (along ? 0.22 * Math.cos(i) : offset);
        k.put(new T.IcosahedronGeometry(1, 1).scale(0.78, 0.46, 0.59), cx, 0.94, cz, leaf[(i + index) % 4]);
        for (let j = 0; j < 3; j++) {
            const a = i * 2.4 + j * 2.35;
            k.put(
                new T.IcosahedronGeometry(0.145 + (i % 2) * 0.045, 0),
                cx + 0.45 * Math.cos(a),
                1.16 + 0.13 * Math.sin(j + 0.5),
                cz + 0.38 * Math.sin(a),
                [0xe09a83, 0xd28786, 0xebbc94][(i + j) % 3],
            );
        }
    }
}
export function palmHouse(k) {
    const { x, z, length, radius, spring, rise } = nave;
    const arch = (angle, across = 0) => [across, spring + rise * Math.sin(angle), radius * Math.cos(angle)];
    for (const [bx, bz, w, d] of naveSills) {
        k.block(bx, 0.38, bz, w, 0.76, d, p.stone, 0.12);
        k.block(bx, 0.79, bz, w + 0.12, 0.15, d + 0.12, p.gallery, 0.13);
    }
    const bays = 6;
    for (let i = 0; i <= bays; i++) {
        const dx = length * (i / bays - 0.5);
        for (const side of [-1, 1]) {
            k.block(x + dx, spring / 2, z + side * radius, 0.31, spring, 0.42, p.plaster, 0.07);
            k.block(x + dx, 1.32, z + side * (radius - 0.04), 0.46, 0.23, 0.65, p.gallery, 0.09);
        }
        k.put(
            vault(radius * 2 + 0.4, rise + 0.2, i % 3 === 0 ? 0.39 : 0.21, i % 3 === 0 ? 0.54 : 0.31),
            x + dx,
            spring,
            z,
            p.plaster,
            { yaw: Math.PI / 2 },
        );
        if (i === bays) continue;
        const x0 = dx + 0.13,
            x1 = dx + length / bays - 0.13;
        // Open axial portals and glazed vaults: look into the garden from street or gallery.
        k.put(
            sheet(1, 20, (u, v) => arch(0.03 + v * (Math.PI - 0.06), x0 + (x1 - x0) * u)),
            x,
            0,
            z,
            p.water,
            { glass: true },
        );
    }
    for (let j = 1; j < 10; j++) {
        const q = arch((j * Math.PI) / 10);
        k.rod(
            [x - length / 2, q[1], z + q[2]],
            [x + length / 2, q[1], z + q[2]],
            j === 5 ? 0.15 : 0.077,
            j === 5 ? p.brass : p.gallery,
        );
    }
    for (const side of [-1, 1]) {
        const dx = side * (length / 2 + 0.24);
        k.put(vault(radius * 2 + 0.72, rise + 0.4, 0.37, 0.37), x + dx, spring, z, p.gallery, { yaw: Math.PI / 2 });
        // A small fanlight hangs high above the clear street doorway and the upper catwalk.
        k.rod([x + dx, 13.05, z - 5.2], [x + dx, 13.05, z + 5.2], 0.12, p.brass);
        for (let j = 0; j < 5; j++) {
            const a = ((j + 1) * Math.PI) / 6;
            k.rod([x + dx, 13.07, z], [x + dx, 13.03 + 2.45 * Math.sin(a), z + 4.35 * Math.cos(a)], 0.072, p.metal);
        }
        k.block(x + dx, 12.45, z, 0.32, 1.05, 6.8, p.gallery, 0.12);
        lettering(k, "PALM HOUSE", x + dx + side * 0.17, 12.16, z, 0.57, p.cap, (side * Math.PI) / 2);
    }
    for (const [i, b] of gardenBeds.entries()) flowerBed(k, ...b, i);
    for (const [dx, dz, h, seed] of [
        [-6, -7.4, 7, 2.1],
        [0, -7.5, 9.2, -0.67],
        [6, -7.4, 6.6, 1.3],
        [-5, 7.8, 5.9, 2.8],
        [5, 7.6, 6.9, 4.2],
    ])
        palm(k, x + dx, z + dz, h, seed);
    palm(k, 59.4, -30, 6.8, 0.7);
    palm(k, 59.0, 1.62, 7.4, 1.6);
    for (const [px, pz, h, s] of [
        [96, -28.8, 8.1, 0.72],
        [100, -28.8, 6.8, 2.2],
        [96, -11.9, 7.5, 1.1],
        [101, -11.9, 8.1, 3.3],
        [103, -18.8, 6, 2.8],
    ])
        palm(k, px, pz, h, s);
    // A curved seat and trellis close the east garden, with a walk around each side.
    const arbor = (t, h) => [98.8 + 4.05 * Math.sin(t * Math.PI), h, -29.3 + 17.8 * t];
    for (let i = 0; i < 16; i++)
        for (const y of [3.65, 4.04]) k.rod(arbor(i / 16, y), arbor((i + 1) / 16, y), 0.095, p.gallery);
    for (const t of [0, 0.2, 0.5, 0.8, 1]) {
        const [xx, , zz] = arbor(t, 0);
        k.put(cyl(0.11, 0.17, 3.98, 12), xx, 1.99, zz, p.brass);
        k.put(cyl(0.26, 0.22, 0.16, 12), xx, 4.03, zz, p.cap);
    }
}
export function gardenPaving(k) {
    const [x, z, w] = cropAisle,
        joints = 0xafa594;
    // The paving changes at the garden portal; two terrazzo bands lead through the nave to the other street.
    for (const side of [-1, 1]) {
        k.block(x + w / 2, 0.008, z + side * 2.52, w, 0.013, 0.23, p.gallery);
        k.block(x + w / 2, 0.012, z + side * 2.75, w, 0.016, 0.075, p.brass);
    }
    for (let i = 0; i <= 17; i++) {
        const xx = x + i * 3.06;
        k.block(xx, 0.007, z, 0.032, 0.012, 4.82, joints);
        if (i % 2 === 0) k.block(xx + 1.5, 0.007, z, 2.99, 0.013, 0.025, joints);
    }
    // The floor medallion is the threshold of the greenhouses.
    k.put(hoop(1.4, 0.058, 48), 63.4, 0.026, z, p.brass);
    k.put(hoop(1.15, 0.045, 40).scale(1, 1, 0.55), 63.4, 0.034, z, p.gallery, { yaw: -0.61 });
    k.put(cyl(0.2, 0.21, 0.04, 20), 63.4, 0.022, z, p.brass);
    // A tied arch carries the postal walk over Apron Road from kerb to kerb.
    for (const zz of [-10.25, -6.63]) {
        const shape = (t) => [15.25 + 13.7 * t, 19.45 + 3.91 * Math.sin(t * Math.PI), zz];
        for (let i = 0; i < 12; i++) k.rod(shape(i / 12), shape((i + 1) / 12), 0.22, p.cap);
        for (const t of [0.22, 0.78]) {
            const v = shape(t);
            k.rod(v, [v[0], 23.48, zz], 0.115, p.gallery);
        }
    }
}
