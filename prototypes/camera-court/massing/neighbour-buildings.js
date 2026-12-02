import { paint as p } from "./kit.js";
import { rounded, shell, section, vault } from "./sections.js";
import { tramworks, marketNeighbours } from "./terraces.js";

// The near street wall is visible between the cell and the high-rises. Each
// entry has a use and a public-facing roof profile at the scale of this lot.
const lots = [
    ["tramworks", -73, -55, 31, 10, 13],
    ["market", -46, -55, 17, 10, 17],
    ["flats", -80.5, -78, 17, 23, 21],
    ["flats", 64, -59, 22, 20, 43],
    ["court", -107, -8, 9, 15, 15],
    ["flats", -128, 2, 17, 14, 22],
    [
        "tramworks",
        tramworks.rect[0] + tramworks.rect[2] / 2,
        tramworks.rect[1] + tramworks.rect[3] / 2,
        tramworks.rect[2],
        tramworks.rect[3],
        tramworks.h,
        -1,
    ],
    ["court", -12, 25, 24, 10, 16],
    ["flats", 17, 26, 18, 12, 12],
    ...marketNeighbours,
];

export function streetWall(k) {
    const opaque = { tower: true },
        occupied = { ...opaque, floors: true };
    for (const [use, x, z, w, d, h, front = 1] of lots) {
        const body = (rows, colour) => {
            k.put(shell(rounded, rows), x, 0, z, colour, occupied);
            // Seat the two wings of an arcade separately, preserving its open passage.
            const [base,width,depth,cx=0,cz=0] = rows[0];
            if (base===0) k.seat(x+cx,z+cz,rounded.map(([u,v])=>[u*width/2,v*depth/2]),.14);
        };
        if (use === "tramworks") {
            const n = Math.max(3, Math.round(w / 7)),
                pitch = w / n,
                spring = h * 0.7;
            k.block(x, spring / 2, z, w, spring, d, p.stone, 0, opaque);
            k.seat(x,z,[[-w/2,d/2],[w/2,d/2],[w/2,-d/2],[-w/2,-d/2]],.14);
            for (let i = 0; i < n; i++) {
                const at = x - w / 2 + i * pitch;
                k.put(
                    section(
                        [
                            [0, 0],
                            [pitch * 0.87, h - spring],
                            [pitch, h * 0.03],
                            [pitch, 0],
                        ],
                        d,
                    ),
                    at,
                    spring,
                    z,
                    p.plaster,
                    opaque,
                );
                k.block(
                    at + pitch * 0.48,
                    spring * 0.52,
                    z + front * d * 0.5,
                    pitch * 0.78,
                    spring * 0.72,
                    0.13,
                    p.shade,
                    0,
                    opaque,
                );
            }
        } else if (use === "market") {
            const r = h * 0.44,
                spring = h - r;
            body(
                [
                    [0, w * 0.94, d * 0.86],
                    [spring, w * 0.94, d * 0.86],
                ],
                p.shade,
            );
            k.put(vault(w, r, 0.42, d), x, spring, z, p.stone, opaque);
            for (const t of [-0.49, 0, 0.49])
                k.put(vault(w + 0.06, r + 0.12, 0.32, 0.3), x, spring, z + t * d, p.cap, opaque);
            for (const s of [-1, 1])
                k.block(x + s * (w / 2 - 0.24), spring * 0.5, z, 0.46, spring, d, p.cap, 0, opaque);
        } else if (use === "court") {
            const opening = w * 0.43,
                rise = h * 0.32,
                spring = h * 0.25;
            for (const s of [-1, 1]) {
                const width = (w - opening) / 2;
                body(
                    [
                        [0, width, d, (s * (w - width)) / 2],
                        [h * 0.81, width, d, (s * (w - width)) / 2],
                    ],
                    p.stone,
                );
            }
            // A covered cross-lot passage, with occupied rooms above it.
            for (const side of [-1, 1])
                k.put(vault(opening + 0.28, rise, 0.57, d * 0.17), x, spring, z + side * d * 0.39, p.cap, opaque);
            body(
                [
                    [spring + rise, w * 0.95, d * 0.81],
                    [h * 0.8, w * 0.95, d * 0.81],
                    [h * 0.8, w * 0.71, d * 0.66, -w * 0.09],
                    [h, w * 0.71, d * 0.66, -w * 0.09],
                ],
                p.plaster,
            );
        } else {
            // Apartments face south on successive terraces with a stair at the rear.
            body(
                [
                    [0, w, d],
                    [h * 0.32, w, d],
                    [h * 0.32, w * 0.93, d * 0.79, 0, -d * 0.09],
                    [h * 0.61, w * 0.93, d * 0.79, 0, -d * 0.09],
                    [h * 0.61, w * 0.78, d * 0.59, -w * 0.065, -d * 0.175],
                    [h * 0.88, w * 0.78, d * 0.59, -w * 0.065, -d * 0.175],
                ],
                p.stone,
            );
            k.block(x - w * 0.29, h * 0.5, z - d * 0.23, w * 0.23, h, d * 0.23, p.cap, 0.28, opaque);
            for (const [f, depth, dz] of [
                [0.32, 1, 0],
                [0.61, 0.79, -0.09],
            ])
                k.block(
                    x,
                    h * f,
                    z + d * dz,
                    w * (f === 0.32 ? 1 : 0.93) + 0.3,
                    0.38,
                    d * depth + 0.32,
                    p.cap,
                    0.43,
                    opaque,
                );
        }
    }
}
