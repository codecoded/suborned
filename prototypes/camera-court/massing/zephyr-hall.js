import * as T from "three";
import { paint as p, cyl, hoop, floorFinish } from "./kit.js";
import { shell, rounded, vault } from "./sections.js";
import { paving, localKit, perimeterKerb, ribbon, cypress, lamp, shopFront } from "./quarter-kit.js";
import { atomicFerry } from "./atomic-ferry.js";
import { zephyr, zephyrPortals } from "./three-districts.js";

const coral = 0xcd7059;

// Cast bronze relief of the former passenger airship on the old mast's east face.
function memorial(k, x, z) {
    const bronze = { alloy: true };
    k.block(x, 2.38, z, 0.22, 2.56, 4.24, p.brass, 0.05);
    k.block(x + 0.12, 2.38, z, 0.07, 2.41, 4.08, 0x3f6660);
    k.put(new T.SphereGeometry(1, 20, 10).scale(0.085, 0.38, 1.48), x + 0.18, 2.84, z - 0.13, 0xddae70, bronze);
    for (const dz of [-0.83, -0.34, 0.18, 0.69]) {
        const radius = Math.sqrt(1 - (dz / 1.48) ** 2);
        k.put(
            new T.TorusGeometry(1, 0.044, 4, 16).scale(0.092 * radius, 0.386 * radius, 0.38),
            x + 0.18,
            2.84,
            z - 0.13 + dz,
            0xa27545,
            bronze,
        );
    }
    k.block(x + 0.18, 2.32, z - 0.4, 0.11, 0.18, 0.76, p.brass, 0.04);
    k.rod([x + 0.19, 2.46, z - 0.68], [x + 0.19, 2.58, z - 0.75], 0.031, p.brass);
    k.rod([x + 0.19, 2.46, z - 0.18], [x + 0.19, 2.57, z - 0.14], 0.031, p.brass);
    for (const side of [-1, 1])
        k.rod([x + 0.18, 2.84 + side * 0.12, z + 0.87], [x + 0.18, 2.84 + side * 0.41, z + 1.47], 0.064, p.brass);
}
function mast(k) {
    const x = -19.85,
        z = 13;
    k.put(
        shell(rounded, [
            [0, 6.2, 8],
            [7, 6.2, 8],
            [12, 4.7, 5.7],
            [50, 3.6, 4.3],
            [71, 2.2, 2.9],
            [78, 1.4, 1.7],
        ]),
        x,
        0,
        z,
        p.cap,
        { tower: true, floors: true },
    );
    for (const side of [-1, 1]) {
        k.rod([x + side * 2.8, 5, z + 2.95], [x + side * 0.58, 75, z + 0.8], 0.31, p.cap);
        k.rod([x + side * 2.9, 4, z - 2.85], [x + side * 0.5, 73, z - 0.65], 0.21, p.gallery);
    }
    k.put(cyl(3.65, 2.2, 2.6), x, 64, z, p.glazing, { window: true });
    k.put(hoop(3.6, 0.23), x, 65.4, z, p.brass);
    k.put(cyl(0.14, 0.69, 10.8, 14), x, 82.65, z, p.brass);
}
function park(k) {
    const tongue = zephyr.outline.map(([x, z]) => [x, Math.max(-27.1, z)]);
    k.put(paving(tongue), 0, 0.032, 0, 0xd7c8ad, { pavers: true });
    perimeterKerb(k,tongue,.032);
    for (const x of [-14, 10]) {
        for (const side of [-1, 1])
            for (let z = -44.4; z < -27.2; z += 2.2) k.put(cyl(0.13, 0.14, 0.034, 8), x + side * 2.1, -0.119, z, p.cap);
    }
    for (const side of [-1, 1]) {
        const border =
            side === -1
                ? [
                      [-25, -17],
                      [-21, -23],
                      [-15, -24],
                      [-15.4, -21.2],
                      [-21, -16],
                      [-23.6, -10],
                  ]
                : [
                      [19, 18],
                      [24, 12],
                      [25.3, 15],
                      [23.3, 20],
                      [19.5, 23],
                      [16.3, 23],
                  ];
        k.put(paving(border), 0, 0.06, 0, 0x81977a, floorFinish.planting);
    }
    for (const x of [-7.3, 7.3])
        ribbon(
            k,
            [
                [x, -25],
                [x, -17],
                [x, 14],
                [x, 21],
            ],
            0.16,
            0.055,
            p.brass,
        );
    for (const [x, z, h] of [
        [-23, -18, 4.8],
        [-20, -21, 5.4],
        [-25, 21, 5.8],
        [23, 17, 6],
        [22, 19, 3.8],
    ])
        cypress(k, x, z, h);
    for (const [x, z] of [
        [-10, -25],
        [8, 22],
        [-19, -16],
        [21, 10],
    ])
        lamp(k, x, z);
    k.put(cyl(0.055, 0.13, 6.4, 8), -23, 3.2, -7, p.brass);
    for (let j = 0; j < 5; j++) {
        const g = cyl(0.47 - j * 0.065, 0.54 - j * 0.065, 0.69, 12).rotateZ(-Math.PI / 2 + 0.13);
        k.put(g, -22.71 + j * 0.68, 6.32 - j * 0.09, -7, j % 2 ? p.cap : coral);
    }
}
export function zephyrArchitecture(k0) {
    const k = localKit(k0, zephyr);
    park(k);
    mast(k);
    for (const z of zephyrPortals) {
        k.put(vault(27.45, 24, 1.4, 1.35), 0, 0, z, p.cap);
        k.put(vault(26.6, 23.52, 0.25, 1.42), 0, 0, z, p.gallery);
        for (const x of [-12.9, 12.9]) {
            k.put(
                shell(rounded, [
                    [0, 2.35, 2.55],
                    [1.3, 2.1, 2.2],
                    [3.45, 1.44, 1.5],
                ]),
                x,
                0,
                z,
                p.stone,
            );
            k.block(x, 1.44, z, 2.05, 0.19, 2.19, p.brass, 0.32);
        }
    }
    // The middle roof rib bears on two high beams between the end portals,
    // leaving the lateral crossing under the passenger gallery open.
    for (const side of [-1, 1])
        k.block(side * 8.15, 18.15, 0, 0.74, 0.85, zephyrPortals[1] - zephyrPortals[0] + 0.9, p.cap, 0.16);
    k.put(vault(17.05, 5.63, 0.85, 0.96), 0, 18.37, 0, p.cap);
    k.put(vault(16.61, 5.35, 0.2, 0.99), 0, 18.37, 0, p.gallery);
    atomicFerry(k);
    memorial(k, -16.68, 13);
    k.block(20.8, 3.55, -0.75, 7.25, 7.1, 9.1, p.plaster, 2.65);
    k.block(20.8, 3.6, -0.75, 7.42, 2.8, 9.25, p.glazing, 2.68, { window: true });
    k.block(20.8, 5.27, -0.75, 8.5, 0.38, 10.3, p.gallery, 3.05);
    k.block(20.8, 7.12, -0.75, 7.55, 0.34, 9.45, p.cap, 2.8);
    k.block(-24.2, 2.52, -7.8, 5.2, 5.05, 9.8, p.stone, 1.8);
    shopFront(k, -24.2, -2.95, 4.1, 4.2);
}
