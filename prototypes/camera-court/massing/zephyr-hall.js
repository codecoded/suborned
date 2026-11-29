import * as T from "three";
import { paint as p, cyl, hoop } from "./kit.js";
import { shell, rounded, section, vault } from "./sections.js";
import { paving, localKit, ribbon, cypress, lamp, shopFront } from "./quarter-kit.js";
import { zephyr } from "./three-districts.js";

const silver = { alloy: true },
    coral = 0xcd7059;
const hull = [
    [-21.7, 0.06],
    [-21.1, 1.75],
    [-19.7, 3.1],
    [-17.3, 4.4],
    [-13.7, 5.2],
    [-8, 5.62],
    [-1, 5.67],
    [5.4, 5.3],
    [11.6, 4.37],
    [15.8, 3.13],
    [18.7, 1.92],
    [21, 0.82],
    [22, 0.055],
];
function mooredShip(k) {
    const cy = 19.65;
    const hullGeo = new T.LatheGeometry(
        hull.map(([z, r]) => new T.Vector2(r, z)),
        40,
    )
        .rotateX(Math.PI / 2)
        .scale(1, 0.84, 1);
    k.put(hullGeo, 0, cy, 0, 0xdce4de, silver);
    for (const [z, r] of hull.slice(2, -2)) {
        k.put(new T.TorusGeometry(r + 0.012, 0.045, 5, 40).scale(1, 0.84, 1), 0, cy, z, 0x8faba8, silver);
    }
    for (const angle of [0, Math.PI, 0.66 * Math.PI, 1.34 * Math.PI]) {
        for (let i = 2; i < hull.length - 2; i++) {
            const xyz = ([z, r]) => [(r + 0.015) * Math.cos(angle), cy + (r + 0.015) * 0.84 * Math.sin(angle), z];
            k.rod(xyz(hull[i - 1]), xyz(hull[i]), 0.055, p.brass);
        }
    }
    // Each fin is a swept foil in the YZ plane, rolled about the ship's spine.
    for (const angle of [-0.59, 0.59, Math.PI - 0.67, Math.PI + 0.67]) {
        const fin = (pts, d) =>
            section(pts, d)
                .rotateY(-Math.PI / 2)
                .rotateZ(angle);
        k.put(
            fin(
                [
                    [9.7, 2],
                    [15.4, 5.3],
                    [21, 8.0],
                    [22.4, 7.6],
                    [20.2, 1.0],
                    [16, 0.7],
                ],
                0.32,
            ),
            0,
            cy,
            0,
            coral,
        );
        k.put(
            fin(
                [
                    [14.6, 4.94],
                    [16.1, 5.65],
                    [21.26, 2.09],
                    [20.86, 1.25],
                ],
                0.35,
            ),
            0,
            cy,
            0,
            p.cap,
        );
    }
    k.put(
        shell(rounded, [
            [0, 2.7, 9.3],
            [0.54, 4.2, 13.2],
            [1.12, 4.6, 15.3],
            [2.45, 4.6, 15.1],
            [3.23, 3.8, 12.8],
        ]),
        0,
        10.9,
        -2.8,
        p.gallery,
    );
    k.block(0, 13, -2.8, 4.7, 1.23, 14.8, p.glazing, 2, { window: true });
    for (const side of [-1, 1])
        for (let j = 0; j < 6; j++) k.block(side * 2.34, 13, -7.7 + j * 1.83, 0.11, 1.31, 0.095, p.brass);
    k.block(0, 13.7, -2.8, 4.96, 0.18, 15.2, p.cap, 2.05);
    for (const z of [-6.65, 1.65])
        for (const side of [-1, 1]) k.rod([side * 1.6, 13.7, z], [side * 2.9, 15.76, z + 0.5], 0.12, p.metal);
    for (const side of [-1, 1]) {
        k.rod([side * 1.8, 12.2, -3.5], [side * 4.55, 12.4, -3.35], 0.27, p.gallery);
        k.put(new T.SphereGeometry(1, 16, 8).scale(0.56, 0.56, 1.82), side * 4.55, 12.4, -3.55, p.metal, silver);
    }
    k.rod([-1.7, 15.65, -16], [-11.8, 0.65, -11.3], 0.042, p.recess);
    k.rod([1.6, 16.95, 17], [12.5, 0.65, 11.3], 0.042, p.recess);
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
        k.put(paving(border), 0, 0.06, 0, 0x81977a);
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
    for (const z of [-11.3, 0, 11.3]) {
        k.put(vault(27.45, 32, 1.4, 1.35), 0, 0, z, p.cap);
        k.put(vault(26.6, 31.52, 0.25, 1.42), 0, 0, z, p.gallery);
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
    for (const side of [-1, 1])
        for (const [x, y] of [
            [8.4, 25.2],
            [11.05, 17.25],
        ]) {
            k.rod([side * x, y, -11.6], [side * x, y, 11.6], 0.23, p.gallery);
        }
    mooredShip(k);
    k.block(20.8, 3.55, -0.75, 7.25, 7.1, 9.1, p.plaster, 2.65);
    k.block(20.8, 3.6, -0.75, 7.42, 2.8, 9.25, p.glazing, 2.68, { window: true });
    k.block(20.8, 5.27, -0.75, 8.5, 0.38, 10.3, p.gallery, 3.05);
    k.block(20.8, 7.12, -0.75, 7.55, 0.34, 9.45, p.cap, 2.8);
    k.block(-24.2, 2.52, -7.8, 5.2, 5.05, 9.8, p.stone, 1.8);
    shopFront(k, -24.2, -2.95, 4.1, 4.2);
}
