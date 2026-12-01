// Street-scale buildings and roof gardens give each landmark an inhabited edge.
import * as T from "three";
import { canvasIvory, finish } from "./architectural-finishes.js";
import { parasolGore } from "./surface-uv.js";
import { paint as p, cyl, hoop, floorFinish } from "./kit.js";
import { rounded, oval, shell, section, vault } from "./sections.js";
import { paving, localKit, cypress, palm } from "./quarter-kit.js";
import { broadcast, tidal, zephyr, lidoGalleryPiers } from "./three-districts.js";

function flowerBed(k, x, y, z, w, depth) {
    k.block(x, y + 0.24, z, w, 0.48, depth, p.cap, depth * 0.46);
    k.block(x, y + 0.57, z, w - 0.3, 0.28, depth - 0.22, 0x65866b, depth * 0.41, floorFinish.planting);
    for (let j = 0; j < Math.ceil(w / 1.2); j++) {
        const u = ((j + 0.5) * w) / Math.ceil(w / 1.2) - w / 2;
        k.put(
            new T.IcosahedronGeometry(0.37 + (j % 3) * 0.048, 0).scale(1.38, 0.55, 0.83),
            x + u,
            y + 0.73,
            z + 0.17 * Math.sin(j * 2),
            [0xb57376, 0xdeaa88, 0xa77f8d][j % 3],
        );
    }
}
function parasol(k, x, y, z, r = 1.4) {
    k.put(cyl(0.06, 0.09, 2.75, 8), x, y + 1.38, z, p.brass);
    for (let i = 0; i < 8; i++) {
        const g = new T.ConeGeometry(r, 0.57, 3, 1, true, (i * Math.PI) / 4, Math.PI / 4);
        k.put(parasolGore(g), x, y + 2.82, z, i % 2 === 0 ? 0xc87d67 : canvasIvory, { surface: finish.canvas, surfaceUV:true });
    }
    k.put(cyl(r * 0.47, r * 0.45, 0.14, 16), x, y + 0.97, z, p.cap);
    for (const side of [-1, 1]) {
        k.block(x + side * r * 0.65, y + 0.42, z, 0.53, 0.16, 0.59, p.gallery, 0.1);
        k.block(x + side * r * 0.77, y + 0.72, z, 0.11, 0.52, 0.57, p.gallery, 0.04);
    }
}
function front(k, x, z, w, d, h, finish) {
    k.put(
        shell(rounded, [
            [0, w, d],
            [h * 0.38, w, d],
            [h * 0.38, w * 0.93, d * 0.96],
            [h, w * 0.93, d * 0.96],
        ]),
        x,
        0,
        z,
        finish,
        { tower: true, floors: true },
    );
    k.block(x, 3.3, z + d * 0.43, w + 0.6, 0.45, d * 0.26, p.gallery, 1.28);
    k.block(x, h - 0.1, z, w * 0.95, 0.52, d * 0.97, p.cap, 2.4);
    k.block(x + w * 0.13, h + 0.83, z, w * 0.52, 1.23, d * 0.55, p.glazing, 2.4, { window: true });
    for (const u of [-0.36, 0.36]) k.block(x + u * w, h * 0.49, z + d * 0.48, 0.34, h * 0.97, 1.1, p.cap, 0.14);
}
function radiogramCourt(base) {
    const k = localKit(base, broadcast);
    // A curved studio cantilevers from the upper gallery: the arcade below stays open.
    k.put(
        shell(rounded, [
            [6.7, 18.5, 7.2],
            [7.4, 21, 8.6],
            [9.9, 21, 8.6],
            [10.55, 19, 7.8],
        ]),
        -0.4,
        0,
        -15.6,
        p.cap,
    );
    k.block(-0.4, 8.65, -15.6, 21.15, 2.1, 8.8, 0x426f73, 3.15, { window: true });
    k.block(-0.4, 10.3, -15.6, 21.65, 0.34, 9.15, p.gallery, 3.5);
    k.block(-0.4, 10.73, -15.7, 18.2, 0.3, 7.8, p.cap, 3.2);
    for (let x = -9.4; x < 9.7; x += 2.14) k.block(x, 8.65, -11.21, 0.1, 2.29, 0.17, p.brass);
    for (const x of [-6.1, 5]) flowerBed(k, x, 10.87, -12.05, 6.2, 1);
    const disc = new T.CylinderGeometry(1.83, 1.83, 0.13, 32).rotateX(Math.PI / 2);
    k.put(disc, -16.38, 4.88, -5.4, p.recess, { yaw: Math.PI / 2 });
    for (const r of [0.63, 1.21, 1.61])
        k.put(new T.TorusGeometry(r, 0.037, 5, 28).rotateY(Math.PI / 2), -16.29, 4.88, -5.4, p.brass);
    k.put(cyl(0.07, 0.09, 2.38, 8), -12, 1.23, 5, p.gallery);
    k.put(
        shell(oval, [
            [0, 5.7, 4.3],
            [0.19, 6.1, 4.7],
            [0.38, 4.4, 3.35],
        ]),
        -12,
        2.95,
        5,
        p.cap,
    );
    for (const [x, z, w] of [
        [-15.5, -3.2, 2.4],
        [6, 18.5, 4],
        [9, -32, 3.8],
    ])
        flowerBed(k, x, 0, z, w, 1.24);
    front(k, -13, -47.5, 23, 12, 18, p.plaster);
    front(k, 10, -48.5, 18.2, 14, 13.4, 0xdbad98);
    front(k, 27.9, -20.1, 9.3, 20, 21, p.stone);
    for (const x of [-14, 0, 12]) cypress(k, x, -39.5, 5.1);
}
function bathingTerrace(base) {
    const k = localKit(base, tidal);
    // A single structural canopy sweeps up from the plant wall. Recessed lamps follow the soffit.
    const profile = [
        [-0.8, 0],
        [0.16, 0],
        [0.32, 3.4],
        [1, 6.95],
        [2.4, 9.1],
        [4.2, 10.3],
        [7.6, 11.12],
        [13.3, 11.32],
        [15.2, 11.09],
        [15.6, 11.33],
        [14.8, 11.8],
        [11.4, 12.02],
        [7.1, 11.85],
        [3.55, 11.06],
        [1.5, 9.78],
        [-0.02, 7.61],
        [-0.83, 4.38],
    ];
    k.put(section(profile, 3.65), -21.7, 0, 3, p.cap);
    for (const z of [1.17, 4.83])
        k.put(
            section(
                [
                    [3.45, 11],
                    [7.1, 11.85],
                    [11.4, 12.02],
                    [14.8, 11.8],
                    [15.3, 11.53],
                    [13.7, 11.65],
                    [8, 11.68],
                ],
                0.1,
            ),
            -21.7,
            0,
            z,
            p.gallery,
        );
    for (const x of [5.8, 8.5, 11.4, 13.62])
        k.put(cyl(0.45, 0.46, 0.08, 16), x - 21.7, 10.98 + Math.min(0.29, (x - 5) * 0.04), 3, 0xf7cb8b);
    for (let i = 1; i < lidoGalleryPiers.length; i++) {
        const a = lidoGalleryPiers[i - 1], b = lidoGalleryPiers[i];
        k.put(vault(b - a + 0.53, 3.38, 0.72, 1.18), (a + b) / 2, 5.52, -18, p.plaster);
    }
    for (const x of [-14.8, -3.6, 7.5, 18.7]) flowerBed(k, x, 9.44, -20.3, 3.4, 1.02);
    for (const x of [-11, 1, 13.8]) parasol(k, x, 9.44, -17.4, 1.12);
    for (const [x, z] of [
        [-22.4, 8.7],
        [24.3, 22],
        [28.6, -1],
    ])
        flowerBed(k, x, 0, z, 4.1, 1.4);
    for (const [x, y, w] of [
        [-11.1, 23, 3.3],
        [-6.7, 35, 3.4],
        [-2.7, 47, 3.4],
        [3, 59, 3],
        [9, 71, 4.8],
    ])
        flowerBed(k, x, y, -29.15, w, 1.25);
    front(k, 40, -20.7, 13.8, 22.9, 17.2, p.plaster);
    front(k, 41.9, 5.3, 17.9, 19.1, 10.8, 0xd6b9a8);
    for (const [x, z] of [
        [28.5, -26],
        [29.7, -32],
        [-24.1, 20.2],
    ])
        cypress(k, x, z, 4.15);
}
function aerodromeGardens(base) {
    const k = localKit(base, zephyr);
    const lawns = [
        [
            [-28.5, -16],
            [-31, -12],
            [-33, 4],
            [-31, 15],
            [-36, 23],
            [-73, 24],
            [-70, -26],
            [-40, -28],
        ],
        [
            [-19.5, 27],
            [-4, 27.6],
            [6, 27.6],
            [19.5, 27],
            [28, 22],
            [34, 24],
            [36, 30],
            [32, 32],
            [-24, 32],
            [-32, 24],
            [-28, 20],
        ],
    ];
    for (const pts of lawns) k.put(paving(pts), 0, -0.095, 0, 0x8d9e79, floorFinish.planting);
    for (const [x, z, h] of [
        [-32, -9, 7.5],
        [-35, -13, 9],
        [-39, -16, 8.1],
        [-32, 15, 6.5],
        [-40, 18, 9.1],
        [-50, -22, 8.5],
        [-45, 7, 4.8],
        [-29, 24, 6.2],
        [-20, 29.7, 7.4],
        [24.1, 24.4, 6.2],
        [28.7, 22, 6],
    ])
        cypress(k, x, z, h);
    for (const [x, z, w] of [
        [-19.5, -19.2, 4.5],
        [-22.7, 1, 3.9],
        [-17.4, 22.6, 5.2],
        [20.6, 15.1, 4.3],
    ])
        flowerBed(k, x, 0, z, w, 1.41);
    for (const z of [-10.4, 0.5, 10.2]) flowerBed(k, 13.63, 9.44, z, 1.34, 2.1);
    k.block(20.8, 6.6, -0.75, 8.65, 0.29, 10.65, p.cap, 3.17);
    front(k, -53, 3, 12.9, 27.8, 8.4, p.plaster);
    front(k, -59, -18.4, 19.8, 11.2, 14.7, 0xd4b4a0);
    for (const [x, z] of [
        [-28, 4],
        [-29.4, -3.2],
    ])
        palm(k, x, z, 6.1, x);
}
export function quarterFrontages(k) {
    radiogramCourt(k);
    bathingTerrace(k);
    aerodromeGardens(k);
}
