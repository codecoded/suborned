// Occupied blocks behind the public courts. Their lowest-detail storeys share the skyline atlas.
import { paint as p } from "./kit.js";
import { shell, rounded, oval } from "./sections.js";
import { localKit, paving } from "./quarter-kit.js";
import { broadcast, tidal, zephyr } from "./three-districts.js";
const blocks = [
    [
        broadcast,
        [
            [-43, -68, 23, 19, 36],
            [-15, -83, 23, 21, 54],
            [18, -77, 20, 17, 39],
            [49, -65, 22, 25, 49],
            [74, -50, 18, 24, 29],
            [-69, -94, 27, 24, 50],
        ],
    ],
    [
        tidal,
        [
            [68, -31, 21, 18, 33],
            [69, 2, 27, 20, 26],
            [43, -64, 21, 15, 33],
            [-47, 9, 15, 19, 27],
        ],
    ],
    [
        zephyr,
        [
            [-81, 1, 17, 28, 31],
            [-88, -27, 23, 19, 45],
            [-100, 20, 23, 19, 35],
            [-127, -7, 28, 26, 66],
            [-151, -33, 31, 23, 54],
        ],
    ],
];
export function quarterEdges(base) {
    for (const [d, lots] of blocks) {
        const k = localKit(base, d);
        for (const [i, [x, z, w, depth, h]] of lots.entries()) {
            const trim = i % 3 === 1 ? p.upper : p.gallery,
                shape = i % 3 === 0 ? oval : rounded;
            k.put(
                paving([
                    [-w * 0.67, -depth * 0.69],
                    [w * 0.64, -depth * 0.69],
                    [w * 0.69, depth * 0.48],
                    [w * 0.53, depth * 0.69],
                    [-w * 0.67, depth * 0.69],
                ]),
                x,
                -0.05,
                z,
                0xb7b6a3,
                { pavers: true },
            );
            const rows = [
                [0, w, depth],
                [h * 0.29, w, depth],
                [h * 0.29, w * 0.8, depth * 0.78],
                [h * 0.67, w * 0.8, depth * 0.78],
                [h * 0.67, w * 0.57, depth * 0.6, -w * 0.045],
                [h, w * 0.57, depth * 0.6, -w * 0.045],
            ];
            k.put(shell(shape, rows), x, 0, z, p.plaster, { tower: true, floors: true });
            for (const [y, ww, dd, dx = 0] of rows.filter((_, j) => j % 2))
                k.put(
                    shell(shape, [
                        [0, ww + 0.55, dd + 0.55],
                        [0.35, ww + 0.8, dd + 0.8],
                    ]),
                    x + dx,
                    y - 0.12,
                    z,
                    trim,
                    { tower: true },
                );
            if (i % 3 === 1)
                k.put(
                    shell(oval, [
                        [0, 4.5, 4.8],
                        [2.5, 3.5, 3.5],
                        [5.9, 1.2, 1.2],
                        [7, 0.37, 0.37],
                    ]),
                    x - w * 0.045,
                    h,
                    z,
                    p.cap,
                    { tower: true },
                );
        }
    }
}
