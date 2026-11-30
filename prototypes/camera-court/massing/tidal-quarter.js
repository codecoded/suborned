import * as T from "three";
import { paint as p, cyl, hoop, sleeve, floorFinish } from "./kit.js";
import { shell, rounded, section } from "./sections.js";
import { paving, localKit, scaled, band, perimeterKerb, palm, lamp, shopFront } from "./quarter-kit.js";
import { tidal, pools, lidoGalleryPiers } from "./three-districts.js";

function coping(k, ring, cx, cz) {
    k.put(band(ring, cx, cz, 1.093, 0.984), 0, 0.16, 0, p.cap, { ...floorFinish.coping, course: true });
    k.put(band(ring, cx, cz, 1.12, 1.093), 0, 0.065, 0, 0x498880, floorFinish.mosaic);
    const p0 = scaled(ring, cx, cz, 0.985),
        pos = [];
    for (let i = 0; i < ring.length; i++) {
        const [a, b] = p0[i],
            [c, d] = p0[(i + 1) % ring.length];
        pos.push(a, 0.16, b, c, 0.16, d, a, -0.39, b, c, 0.16, d, c, -0.39, d, a, -0.39, b);
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
    g.computeVertexNormals();
    k.put(g, 0, 0, 0, 0x5baca2, floorFinish.mosaic);
}
function hotel(k) {
    const rows = [
        [0, 38, 12],
        [10, 38, 12],
        [10, 34, 11.6],
        [23, 34, 11.6],
        [23, 28.4, 10.9, 1],
        [35, 28.4, 10.9, 1],
        [35, 23, 9.8, 3],
        [47, 23, 9.8, 3],
        [47, 16, 9.2, 5],
        [59, 16, 9.2, 5],
        [59, 10.4, 8, 6.2],
        [71, 10.4, 8, 6.2],
    ];
    k.put(shell(rounded, rows), 3, 0, -31.5, p.plaster, { tower: true, floors: true });
    for (const [y, w, d, dx = 0] of rows.filter((r, i) => i % 2)) {
        k.block(3 + dx, y - 0.52, -31.5, w + 1.05, 0.68, d + 1.05, p.cap, 2.9);
        k.block(3 + dx, y - 0.89, -31.5, w + 0.7, 0.17, d + 0.7, p.gallery, 2.8);
    }
    for (const [x, h] of [
        [8, 78.8],
        [10.5, 82],
        [13, 75.8],
    ]) {
        k.put(
            shell(rounded, [
                [0, 1.25, 3],
                [h * 0.73, 1.25, 2.65],
                [h, 1.1, 1.1],
            ]),
            x,
            0,
            -27.5,
            p.cap,
        );
        k.block(x, h * 0.49, -26.07, 0.28, h * 0.92, 0.16, p.brass);
    }
    shopFront(k, -2, -26.7, 24, 4.4, p.upper);
}
function diving(k) {
    // Two cast-concrete diving blades spring out of one plant-room wall. The tips hang over water.
    for (const [z, h, len] of [
        [-2, 6.4, 12.5],
        [3, 3.9, 9.6],
    ]) {
        const x = z < 0 ? -20.3 : -21.5;
        const blade = [
            [0, 0],
            [-0.84, 0.4],
            [-0.82, h * 0.47],
            [-0.3, h * 0.78],
            [1.0, h - 0.04],
            [3.2, h + 0.44],
            [len, h + 0.52],
            [len + 0.3, h + 0.28],
            [3.3, h + 0.01],
            [1.55, h - 0.45],
            [0.68, h * 0.65],
            [0.62, 0],
        ];
        k.put(section(blade, 1.45), x, 0, z, p.cap);
        k.block(x + len - 1.35, h + 0.54, z, 2.9, 0.075, 1.45, p.upper, 0.06);
        for (const y of [1.2, 2.1, 3.0]) k.block(x - 0.88, y, z, 0.16, 0.12, 1.04, p.brass);
    }
    k.block(-22, 2.7, -8, 3.9, 5.4, 6.8, p.gallery, 1);
    for (const x of lidoGalleryPiers)
        k.put(cyl(0.27, 0.52, 9.15, 12), x, 4.57, -18, p.cap);
    for (const x of [-17, -7, 3, 13, 24]) {
        if (x < 24) {
            k.block(x + 4.7, 13.65, -19.5, 10.2, 0.42, 5.7, p.cap, 2.15);
            k.block(x + 4.7, 13.89, -19.6, 7.6, 0.11, 3.8, p.gallery, 1.8);
        }
        k.block(x, 11.4, -20.45, 0.22, 4.15, 0.28, p.brass);
    }
}
function rotunda(k) {
    const x = 18,
        z = -9;
    k.put(sleeve(4.86, 3.65, 0.55, Math.PI * 2 - 1.1), x, 2.18, z, p.glazing, { window: true });
    for (let i = 1; i <= 11; i++) {
        const a = 0.55 + ((i - 1) * (Math.PI * 2 - 1.1)) / 10;
        k.put(cyl(0.105, 0.14, 4.2, 8), x + 4.87 * Math.sin(a), 2.1, z + 4.87 * Math.cos(a), p.brass);
    }
    for (const y of [0.42, 4.05]) k.put(sleeve(4.9, 0.45, 0.55, Math.PI * 2 - 1.1), x, y, z, p.gallery);
    k.put(cyl(5.6, 5.15, 0.38, 36), x, 4.38, z, p.cap);
    k.put(cyl(4.25, 4.85, 0.57, 32), x, 4.83, z, p.gallery);
    k.put(cyl(2.95, 3.6, 0.52, 28), x, 5.34, z, p.glazing, { window: true });
    k.put(hoop(3.42, 0.1), x, 5.44, z, p.brass);
    k.put(cyl(0.42, 0.54, 0.53, 16), x, 0.27, z - 2.9, p.stone);
}
export function lidoArchitecture(k0) {
    const k = localKit(k0, tidal);
    k.put(paving(tidal.outline, pools), 0, 0.035, 0, 0xe7d3b9, { pavers: true });
    perimeterKerb(k,tidal.outline,.035);
    coping(k, pools[0], -5, -1);
    coping(k, pools[1], 8, 15.2);
    hotel(k);
    diving(k);
    rotunda(k);
    for (const z of [13, 17, 21]) {
        k.block(-21.45, 1.15, z, 3.05, 2.3, 2.75, 0xde9b7c, 0.39);
        k.block(-19.94, 1.02, z, 0.11, 1.76, 1.65, p.recess);
        k.block(-21.15, 2.36, z, 4.15, 0.25, 3.38, p.cap, 0.65);
        for (let i = -1; i < 2; i++) k.block(-19.15, 2.5, z + i * 0.78, 0.83, 0.07, 0.36, p.upper);
    }
    for (const [x, z, h] of [
        [-22, 24, 7],
        [21, 24, 6.2],
        [28, 14, 7.2],
        [28, -3, 6],
        [30, -20, 7.5],
        [-23, -15, 6.4],
    ])
        palm(k, x, z, h, x);
    for (const [x, z] of [
        [-13, 28],
        [17, 24],
        [27, 6],
        [-18, 10],
    ])
        lamp(k, x, z, 3.4);
}
