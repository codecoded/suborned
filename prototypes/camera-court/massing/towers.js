import * as T from "three";
import { cyl, paint as p } from "./kit.js";

import { bevel, rectangle, chamfer, rounded, oval, shell } from "./sections.js";
import { precinctTower, precinctKinds } from "./precinct-towers.js";

function taperedFin(k, site, side, profile, color, opt) {
    const s = new T.Shape();
    const { x, z, w, d, h } = site;
    profile.forEach(([px, py], i) => s[i ? "lineTo" : "moveTo"](side * px * w, py * h));
    s.closePath();
    const depth = d * 0.29;
    const g = new T.ExtrudeGeometry(s, { depth, bevelEnabled: false }).translate(0, 0, -depth / 2);
    k.put(g, x, 0, z, color, opt);
}
export function tower(k, s, near = false) {
    const opt = near ? { tower: true } : { distant: true },
        cladding = { ...opt, floors: true };
    if (precinctKinds.has(s.kind)) return precinctTower(k, s, opt);
    const { x, z, w, d, h } = s,
        base = s.base || 0;
    const y = (f) => base + (h - base) * f;
    function body(outline, profile, col = p.plaster, dx = 0, dz = 0) {
        const rows = profile.map(([f, width, depth = width]) => [y(f), w * width, d * depth]);
        k.put(shell(outline, rows), x + dx, 0, z + dz, col, cladding);
    }
    // The long flutes follow each setback all the way down to its street base.
    // Their faces project beyond the occupied shell and catch light at squad height.
    function pilasters(profile, axis, lanes) {
        const thickness = Math.max(0.58, Math.min(w, d) * 0.039);
        for (const sign of [-1, 1])
            for (const lane of lanes) {
                const rows = profile.map(([f, width]) => {
                    const outside = sign * (width * 0.5 * (axis === "z" ? d : w) + thickness * 0.33);
                    const tangent = lane * width * (axis === "z" ? w : d);
                    return axis === "z"
                        ? [y(f), thickness * 1.47, thickness, tangent, outside]
                        : [y(f), thickness, thickness * 1.47, outside, tangent];
                });
                k.put(shell(rectangle, rows), x, 0, z, p.cap, opt);
            }
    }
    function band(f, width, depth, thickness, outline) {
        const current = y(f),
            r = [
                [current - thickness, w * width, d * depth],
                [current, w * width, d * depth],
            ];
        k.put(shell(outline, r), x, 0, z, p.cap, opt);
    }
    const hero = Boolean(s.name);
    if (s.kind === "terrace") {
        const outline = hero ? rounded : chamfer;
        const profile = [
            [0, 1],
            [0.15, 1],
            [0.15, 0.85],
            [0.35, 0.85],
            [0.35, 0.74],
            [0.59, 0.74],
            [0.59, 0.63],
            [0.8, 0.63],
            [0.8, 0.49],
            [0.94, 0.49],
            [0.94, 0.36],
            [1, 0.36],
        ];
        body(outline, profile, p.stone);
        for (const [f, width] of [
            [0.15, 1.05],
            [0.35, 0.91],
            [0.59, 0.794],
            [0.8, 0.67],
        ])
            band(f, width, width, Math.max(0.58, w * 0.033), outline);
        if (hero) {
            pilasters(profile, "z", [-0.19, 0.19]);
            pilasters(profile, "x", [0]);
            // Rounded balcony nosings with daylight underneath at each fourth storey.
            for (const f of [0.076, 0.253, 0.474, 0.698]) {
                const width = profile.find((row) => row[0] >= f)[1] + 0.088;
                band(f, width, width, Math.max(0.52, w * 0.018), outline);
            }
        }
    } else if (s.kind === "spire") {
        const outline = hero ? bevel : chamfer;
        const profile = [
            [0, 1],
            [0.18, 1],
            [0.18, 0.84],
            [0.42, 0.84],
            [0.42, 0.66],
            [0.66, 0.66],
            [0.66, 0.47],
            [0.84, 0.47],
            [0.84, 0.31],
            [0.94, 0.31],
            [0.94, 0.16],
            [1, 0.095],
        ];
        body(outline, profile, p.plaster);
        for (const [f, width] of [
            [0.18, 1.03],
            [0.42, 0.875],
            [0.66, 0.69],
            [0.84, 0.5],
        ])
            band(f, width, width, Math.max(0.5, w * 0.026), outline);
        if (hero) {
            pilasters(profile, "z", [-0.28, 0, 0.28]);
            pilasters(profile, "x", [-0.24, 0.24]);
        }
    } else if (s.kind === "disc") {
        body(
            oval,
            [
                [0, 0.98],
                [0.12, 0.98],
                [0.12, 0.79],
                [0.35, 0.79],
                [0.35, 0.61],
                [0.54, 0.61],
                [0.54, 0.4],
                [0.77, 0.35],
                [0.8, 0.49],
                [0.814, 1.11],
                [0.835, 1.1],
                [0.84, 0.98],
                [0.882, 0.95],
                [0.893, 1.055],
                [0.908, 1.02],
                [0.942, 0.58],
                [0.955, 0.37],
                [0.972, 0.32],
            ],
            p.stone,
        );
        for (const [from, to, lower, upper, c] of [
            [0.79, 0.814, 0.48, 1.13, p.shade],
            [0.814, 0.823, 1.13, 1.14, p.cap],
            [0.884, 0.897, 1.03, 1.08, p.cap],
            [0.971, 1, 0.1, 0.043, p.brass],
        ])
            k.put(cyl((w * upper) / 2, (w * lower) / 2, y(to) - y(from), 32), x, (y(to) + y(from)) / 2, z, c, opt);
    } else if (s.kind === "tidal") {
        body(
            bevel,
            [
                [0, 1],
                [0.13, 1],
                [0.13, 0.82],
                [0.28, 0.78],
                [0.28, 0.58],
                [0.35, 0.54],
            ],
            p.stone,
        );
        for (const side of [-1, 1]) {
            taperedFin(
                k,
                s,
                side,
                [
                    [0.065, 0.28],
                    [0.143, 0.46],
                    [0.185, 0.67],
                    [0.189, 0.79],
                    [0.176, 0.9],
                    [0.18, 0.962],
                    [0.215, 1],
                    [0.25, 0.85],
                    [0.264, 0.68],
                    [0.325, 0.38],
                    [0.434, 0.12],
                ],
                p.plaster,
                opt,
            );
            // Narrow occupied shafts follow the outer slopes below the split.
            body(
                bevel,
                [
                    [0.1, 0.16, 0.53],
                    [0.33, 0.135, 0.46],
                    [0.33, 0.104, 0.38],
                    [0.55, 0.104, 0.38],
                    [0.64, 0.074, 0.25],
                ],
                p.shade,
                side * w * 0.297,
            );
        }
        const radius = w * 0.178,
            cy = h * 0.703;
        k.put(new T.TorusGeometry(radius, w * 0.0095, 7, 48), x, cy, z, p.metal, opt);
        k.put(new T.SphereGeometry(radius * 0.53, 22, 12), x, cy, z, p.brass, opt);
        k.rod([x - w * 0.195, cy, z], [x + w * 0.195, cy, z], w * 0.007, p.stone, opt);
    } else if (s.kind === "arch") {
        body(
            bevel,
            [
                [0, 1],
                [0.17, 1],
                [0.17, 0.8],
                [0.24, 0.76],
            ],
            p.stone,
        );
        for (const side of [-1, 1]) {
            body(
                bevel,
                [
                    [0.17, 0.26, 0.7],
                    [0.54, 0.24, 0.67],
                    [0.74, 0.2, 0.54],
                    [0.92, 0.18, 0.45],
                ],
                p.plaster,
                side * w * 0.31,
            );
        }
        const sArch = new T.Shape();
        sArch.moveTo(-w * 0.41, h * 0.7);
        sArch.lineTo(-w * 0.41, h * 0.86);
        sArch.bezierCurveTo(-w * 0.4, h * 1.045, w * 0.4, h * 1.045, w * 0.41, h * 0.86);
        sArch.lineTo(w * 0.41, h * 0.7);
        sArch.lineTo(w * 0.218, h * 0.7);
        sArch.bezierCurveTo(w * 0.22, h * 0.92, -w * 0.22, h * 0.92, -w * 0.218, h * 0.7);
        sArch.closePath();
        k.put(
            new T.ExtrudeGeometry(sArch, { depth: d * 0.43, curveSegments: 8, bevelEnabled: false }).translate(
                0,
                0,
                -d * 0.215,
            ),
            x,
            0,
            z,
            p.cap,
            opt,
        );
    }
}
