// The feet use the surveyed pier sites. The two bearing saddles are evaluated on
// the track itself, so crowns follow the curve even where a foot is offset.
import * as T from "three";
import { cyl, paint as p } from "./kit.js";
import { railPaint as r } from "./skytrain-stock.js";

function rings(rows, close = true) {
    const n = rows[0].length,
        pos = rows.flat(2),
        indices = [];
    for (let i = 0; i < rows.length - 1; i++)
        for (let j = 0; j < (close ? n : n - 1); j++) {
            const a = i * n + j,
                b = i * n + ((j + 1) % n);
            indices.push(a, b, b + n, a, b + n, a + n);
        }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
    g.setIndex(indices);
    g.computeVertexNormals();
    return g;
}
export { guideway } from "./skytrain-guideway.js";
export function forkedPier(k, line, s, opt) {
    const h = line.height,
        shoulder = h - (h > 30 ? 11.0 : 8.65),
        yaw = Math.atan2(s.dx, s.dz);
    const base = h > 30 ? 1.03 : 0.87,
        foot = (g, y, c) => k.put(g, s.x, y, s.z, c, { ...opt, yaw });
    foot(cyl(base * 1.1, base * 1.16, 0.19, 22), 0.095, p.stone);
    foot(cyl(base * 0.91, base * 1.07, 1.52, 24), 0.935, r.cobalt);
    foot(cyl(base * 0.94, base * 0.99, 0.22, 24), 1.775, r.brass);
    const flute = [];
    for (const [y, rad] of [
        [1.88, base * 0.91],
        [2.32, base * 0.86],
        [shoulder - 0.55, base * 0.67],
        [shoulder + 0.3, base * 0.7],
    ]) {
        const row = [];
        for (let j = 0; j < 36; j++) {
            const a = (-2 * Math.PI * j) / 36,
                radius = rad * (j % 3 === 0 ? 0.93 : 1);
            row.push([radius * Math.cos(a), y, radius * Math.sin(a)]);
        }
        flute.push(row);
    }
    foot(rings(flute), 0, p.plaster);
    k.block(s.x + s.dz * base, 0.93, s.z - s.dx * base, 0.065, 1.12, 0.52, r.nickel, 0.026, { ...opt, yaw });
    k.block(s.x + s.dz * (base + 0.032), 0.92, s.z - s.dx * (base + 0.032), 0.025, 0.98, 0.4, r.cobalt, 0, {
        ...opt,
        yaw,
    });
    // Jaws have continuous convex and concave edges; the eye between them stays open.
    const span = h > 30 ? 4.65 : 3.65,
        headY = h - 2.78;
    for (const side of [-1, 1]) {
        const rows = [];
        for (let i = 0; i <= 9; i++) {
            const t = i / 9,
                u = 1 - t;
            const along = side * (0.17 + span * t * t);
            const y = shoulder - 0.32 + (headY - shoulder + 0.32) * (1 - u * u * u);
            const dAlong = side * (0.04 + 2 * span * t),
                dY = (headY - shoulder + 0.32) * 3 * u * u;
            const norm = Math.hypot(dAlong, dY),
                horiz = -dY / norm,
                vert = dAlong / norm;
            const tx = (s.headX - s.x) * t * t * (3 - 2 * t),
                tz = (s.headZ - s.z) * t * t * (3 - 2 * t);
            const width = base * (0.7 - 0.16 * t),
                depth = 0.48 + 0.45 * Math.sin(Math.PI * t);
            const row = [];
            for (let j = 0; j < 10; j++) {
                const a = (2 * Math.PI * j) / 10,
                    across = Math.cos(a) * width,
                    thick = Math.sin(a) * depth;
                row.push([
                    s.dx * (along + horiz * thick) + s.dz * across + tx,
                    y + vert * thick,
                    s.dz * (along + horiz * thick) - s.dx * across + tz,
                ]);
            }
            rows.push(row);
        }
        // At entry orientation, (radial tangent × longitudinal tangent) points out.
        k.put(rings(rows), s.x, 0, s.z, p.plaster, opt);
        const x = s.headX + s.dx * side * (span + 0.17),
            z = s.headZ + s.dz * side * (span + 0.17);
        k.block(x, h - 2.61, z, 1.47, 0.3, 1.19, r.brass, 0.12, { ...opt, yaw });
        k.block(x, h - 2.46, z, 1.4, 0.1, 1.1, r.rubber, 0.07, { ...opt, yaw });
    }
}

function outline(path, w, d, rad) {
    const a = w * 0.5,
        b = d * 0.5,
        r = Math.min(rad, b - 0.035);
    path.moveTo(-a + r, -b);
    path.lineTo(a - r, -b);
    path.quadraticCurveTo(a, -b, a, -b + r);
    path.lineTo(a, b - r);
    path.quadraticCurveTo(a, b, a - r, b);
    path.lineTo(-a + r, b);
    path.quadraticCurveTo(-a, b, -a, b - r);
    path.lineTo(-a, -b + r);
    path.quadraticCurveTo(-a, -b, -a + r, -b);
    path.closePath();
    return path;
}
export function stationWing(k, x, y, z, w, d) {
    const span = w * 0.73,
        halfGlass = d * 0.195,
        rise = 0.78,
        rim = outline(new T.Shape(), w, d, 1.96);
    const hole = outline(new T.Path(), span, halfGlass * 2, 0.15);
    rim.holes.push(hole);
    const roof = new T.ExtrudeGeometry(rim, {
        depth: 0.35,
        bevelEnabled: true,
        bevelSegments: 1,
        bevelThickness: 0.065,
        bevelSize: 0.065,
        curveSegments: 5,
    });
    k.put(roof.rotateX(-Math.PI / 2), x, y, z, p.cap);
    const plan = rim.getPoints(5).slice(0, -1);
    const band = (a, b, scale, color) =>
        k.put(rings([a, b].map((h) => plan.map((q) => [q.x * scale, h, -q.y * scale]))), x, y, z, color);
    band(0.04, 0.26, 1.026, r.cobalt);
    band(0.015, 0.067, 1.029, r.nickel);
    band(0.24, 0.275, 1.029, r.brass);
    const glassRows = [-1, 1].map((sign) =>
        Array.from({ length: 13 }, (_, i) => {
            const a = Math.PI * (1 - i / 12);
            return [sign * span * 0.5, 0.38 + rise * Math.sin(a), halfGlass * Math.cos(a)];
        }),
    );
    // Along X, these outward normals point into the sky. The glazing transmits views of the roof ribs.
    k.put(rings(glassRows, false), x, y, z, r.amber, { amberglass: true });
    for (let i = 0; i <= 6; i++) {
        const at = x + span * (i / 6 - 0.5);
        const rows = [-0.045, 0.045].map((dx) =>
            Array.from({ length: 13 }, (_, j) => {
                const a = (1 - j / 12) * Math.PI;
                return [dx, 0.38 + (rise + 0.048) * Math.sin(a), (halfGlass + 0.042) * Math.cos(a)];
            }),
        );
        k.put(rings(rows, false), at, y, z, r.brass);
    }
    for (const side of [-1, 1]) {
        k.block(x, y + 0.41, z + side * halfGlass, span, 0.085, 0.105, r.brass, 0.035);
        for (const frac of [-0.32, 0, 0.32]) {
            k.put(cyl(0.21, 0.21, 0.066, 14), x + w * frac, y - 0.067, z + side * d * 0.32, r.brass);
            k.put(cyl(0.152, 0.152, 0.048, 14), x + w * frac, y - 0.115, z + side * d * 0.32, r.lamp);
        }
    }
}

export function waitingBay(k, x, h, z, inward) {
    // Bolt the windbreak to the rear platform edge. End returns shelter the seats,
    // leaving the boarding face and the lift-to-platform path open.
    const frame = [
        [-2.63, -0.62],
        [-2.59, -0.3],
        [-2.45, -0.085],
        [-2.18, 0],
        [2.18, 0],
        [2.45, -0.085],
        [2.59, -0.3],
        [2.63, -0.62],
    ];
    const rows = [0.31, 2.12].map((y) => frame.map(([dx, dz]) => [dx, y, inward * dz]));
    k.put(rings(rows, false), x, h, z, 0xe4c49b, { amberglass: true });
    for (const level of [0.29, 1.0, 2.14]) {
        const radius = level === 1.0 ? 0.029 : 0.048;
        for (let i = 1; i < frame.length; i++) {
            const a = frame[i - 1],
                b = frame[i];
            k.rod([x + a[0], h + level, z + inward * a[1]], [x + b[0], h + level, z + inward * b[1]], radius, r.brass);
        }
    }
    for (const [dx, dz] of [frame[0], [-1.44, 0], [1.44, 0], frame.at(-1)]) {
        k.put(cyl(0.043, 0.055, 2.14, 8), x + dx, h + 1.07, z + inward * dz, r.nickel);
        k.put(cyl(0.091, 0.11, 0.105, 8), x + dx, h + 0.053, z + inward * dz, r.brass);
    }
    for (const dx of [-0.99, 0, 0.99]) {
        const seatZ = z - inward * 0.52;
        k.block(x + dx, h + 0.49, seatZ, 0.96, 0.18, 0.64, r.oxblood, 0.12);
        k.block(x + dx, h + 0.816, z - inward * 0.238, 0.95, 0.58, 0.135, r.oxblood, 0.057, { pitch: inward * 0.11 });
        k.block(x + dx, h + 1.105, z - inward * 0.208, 0.88, 0.061, 0.115, r.brass, 0.04);
    }
    for (const dx of [-1.12, 1.12]) {
        k.put(cyl(0.063, 0.087, 0.43, 12), x + dx, h + 0.215, z - inward * 0.52, r.nickel);
        k.put(cyl(0.15, 0.215, 0.07, 12), x + dx, h + 0.045, z - inward * 0.52, r.brass);
    }
}
