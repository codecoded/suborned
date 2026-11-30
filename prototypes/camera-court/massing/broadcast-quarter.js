import * as T from "three";
import { paint as p, cyl, hoop, floorFinish } from "./kit.js";
import { shell, bevel, oval, vault } from "./sections.js";
import { localKit, paving, perimeterKerb, ribbon, palm, lamp, shopFront } from "./quarter-kit.js";
import { broadcast, radiogramGalleryPiers } from "./three-districts.js";

function transmitter(k, x, z, h, west) {
    const sign = west ? -1 : 1;
    const tiers = [
        [0, 6, 10],
        [6.4, 6, 10],
        [12, 9.1, 11.6],
        [h * 0.23, 8.7, 11.1],
        [h * 0.57, 4.85, 6.9],
        [h * 0.57, 4.35, 6.8],
        [h * 0.85, 3.8, 5.6],
        [h * 0.85, 2.9, 5.2],
        [h, 1.8, 3.5],
    ];
    k.put(shell(bevel, tiers), x, 0, z, p.cap);
    for (let i = -2; i <= 2; i++) {
        const top = h * (0.96 - Math.abs(i) * 0.143),
            lane = x + i * 0.9;
        k.put(
            shell(bevel, [
                [0, 0.71, 3.5],
                [top * 0.58, 0.64, 2.1],
                [top, 0.36, 0.38],
            ]),
            lane,
            0,
            z + 3.45,
            p.cap,
        );
        k.rod([lane, 0.6, z + 5.19], [lane, top, z + 3.64], 0.075, p.brass);
    }
    for (const side of [-1, 1]) {
        k.put(
            shell(bevel, [
                [0, 0.53, 1.9, side * 2.7],
                [7, 0.85, 2.9, side * 2.9],
                [14, 1.15, 3.2, side * 4.5],
                [h * 0.35, 1, 3, side * 3.6],
                [h * 0.65, 0.77, 2.2, side * 2.1],
                [h * 0.85, 0.48, 1.45, side * 1.3],
            ]),
            x,
            0,
            z + 2.8,
            p.plaster,
        );
    }
    if (!west) {
        const y = h * 0.54;
        k.put(
            shell(oval, [
                [0, 3.5, 4.5],
                [2.1, 8.9, 9.2],
                [2.5, 9.1, 9.5],
                [5.2, 9.1, 9.5],
                [5.55, 9.75, 10.15],
            ]),
            x + 1.65,
            y,
            z,
            p.cap,
        );
        k.put(cyl(4.59, 4.41, 2.42, 28), x + 1.65, y + 3.9, z, p.glazing, { window: true });
        k.put(hoop(4.8, 0.12), x + 1.65, y + 5.46, z, p.brass);
    }
    for (const [y, w, d] of tiers.filter((r, i) => i === 2 || i === 5 || i === 7))
        k.block(x, y + 0.1, z, w + 0.6, 0.38, d + 0.6, p.gallery, 1);
    for (const y of [h * 0.68, h * 0.7, h * 0.72]) k.put(hoop(west ? 3.4 : 4.5, 0.13, 36), x, y, z, p.brass);
    if (west) {
        k.put(cyl(2.1, 2.45, 3.8, 28), x, h - 1, z, p.glazing, { window: true });
        k.put(hoop(4.9, 0.28), x, h + 0.8, z, p.cap);
        k.put(cyl(0.06, 0.37, 12, 12), x, h + 5.2, z, p.brass);
    } else {
        k.put(cyl(3.65, 3.2, 2.8), x, h - 2.4, z, p.glazing, { window: true });
        k.put(
            shell(oval, [
                [0, 7.8, 8],
                [0.6, 9.6, 9.6],
                [1, 7.4, 7.7],
            ]),
            x,
            h - 1,
            z,
            p.cap,
        );
        k.rod([x, h, z], [x + 0.7 * sign, h + 5, z], 0.13, p.brass);
    }
}
function reflector(k) {
    const rad = 12.9,
        center = [0.1, 42, -18.8],
        n = [0, 0.6, 0.8],
        v = [0, 0.8, -0.6],
        strands = 24;
    function on(r, t, advance = 5.1 * (r / rad) ** 2) {
        return [
            center[0] + r * Math.cos(t),
            center[1] + v[1] * r * Math.sin(t) + n[1] * advance,
            center[2] + v[2] * r * Math.sin(t) + n[2] * advance,
        ];
    }
    for (let i = 0; i < strands; i++) {
        const t = (2 * Math.PI * i) / strands,
            tn = t + (2 * Math.PI) / strands;
        for (const [r, rr] of [
            [0.7, 4.5],
            [4.5, 8.9],
            [8.9, rad],
        ])
            k.rod(on(r, t), on(rr, t), i % 3 === 0 ? 0.13 : 0.078, i % 3 === 0 ? p.brass : p.metal);
        for (const r of [4.5, 8.9, rad])
            k.rod(on(r, t), on(r, tn), r === rad ? 0.32 : 0.11, r === rad ? 0x427879 : p.brass);
        if (i % 6 === 0) k.rod(on(rad * 0.66, t), on(0, 0, 8.4), 0.13, p.brass);
    }
    const microphone = on(0, 0, 8.3);
    const [mx, my, mz] = microphone;
    k.put(new T.SphereGeometry(1, 20, 12).scale(1.04, 2.27, 1.04), mx, my + 0.9, mz, p.metal, { alloy: true });
    for (const dy of [-0.76, -0.4, -0.05, 0.3, 0.65, 1.0])
        k.put(hoop(0.99 + 0.07 * Math.sin((dy + 0.9) * 1.8), 0.11, 24), mx, my + dy + 0.9, mz, p.brass);
    k.put(cyl(0.12, 0.29, 2.5, 12), mx, my - 2.1, mz, 0x537674);
    k.put(hoop(1.47, 0.13, 28), mx, my - 1.08, mz, p.brass);
    k.rod([-13, 65, -23], on(rad, Math.PI), 0.39, p.plaster);
    k.rod([12.2, 54, -23], on(rad, 0), 0.39, p.plaster);
    for (const [x, y] of [
        [-13, 84],
        [12.2, 64],
    ])
        k.rod([x, y, -23], on(rad, Math.PI / 2), 0.14, p.brass);
}
export function radiogram(k0) {
    const k = localKit(k0, broadcast);
    k.put(paving(broadcast.outline), 0, 0.034, 0, 0xe4cbb4, { pavers: true });
    perimeterKerb(k,broadcast.outline,.034);
    for (const off of [-1, 1])
        ribbon(
            k,
            [
                [-2 + off * 2.3, 32],
                [-2 + off * 2.3, 18],
                [-1 + off * 2.3, 10],
                [3 + off * 2.3, 3],
                [5 + off * 2.3, -4],
                [5 + off * 2.3, -8],
            ],
            0.15,
            0.055,
            p.gallery,
            floorFinish.stone,
        );
    transmitter(k, -13, -23, 111, true);
    transmitter(k, 12.2, -22.8, 68, false);
    reflector(k);
    k.block(-19, 3.8, -8, 5, 7.6, 10.8, p.plaster, 1.65);
    for (const y of [1.8, 5.3]) k.block(-16.55, y, -8, 0.18, 1.75, 8.9, p.glazing, 0.06, { window: true });
    for (const y of [3.65, 7.65]) k.block(-19, y, -8, 5.7, 0.34, 11.4, p.gallery, 2);
    shopFront(k, 0, -17, 10.2, 5.4);
    k.block(0, 2.7, -19.2, 10.6, 5.4, 4.65, p.plaster, 2);
    k.block(0, 6.1, -18.7, 11.3, 0.54, 6.5, p.cap, 2.8);
    for (const x of radiogramGalleryPiers) {
        k.put(cyl(0.38, 0.6, 8.8, 12), x, 4.4, -10.6, p.cap);
        k.put(hoop(0.55, 0.09, 16), x, 1.05, -10.6, p.brass);
    }
    const [a, b] = radiogramGalleryPiers;
    k.put(vault(b - a + 0.72, 3.04, 0.58, 1.25), (a + b) / 2, 5.86, -10.6, p.cap);
    // The gallery slab is part of the walking mesh. Its visor is high enough for the public balcony.
    k.block(-0.5, 13.15, -9.35, 30.1, 0.36, 4.75, p.gallery, 2.1);
    for (const x of [-14, -7, 0, 7, 13]) k.block(x, 11.33, -11.75, 0.23, 3.65, 0.32, p.brass);
    k.put(cyl(1.2, 1.32, 0.64, 24), -12, 0.32, 5, p.gallery);
    k.put(new T.SphereGeometry(0.83, 16, 10), -12, 1.48, 5, p.brass, { alloy: true });
    for (const r of [1.9, 2.35]) k.put(hoop(r, 0.045), -12, 0.058, 5, p.brass);
    for (const [x, z] of [
        [-15.9, 16],
        [-16, 24],
        [19, 13],
    ])
        palm(k, x, z, 5.2, x);
    for (const [x, z] of [
        [9, 21],
        [-15, 11],
        [-8, -32],
    ])
        lamp(k, x, z);
}
