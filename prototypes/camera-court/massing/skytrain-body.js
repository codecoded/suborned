// The window belt and cars are built around their accessible platform datum.
// Both driving ends use the same positive-Z nose, rotated at the tail.
import * as T from "three";
import { palette as p, coat as f, mix, patch, pigment, contour, slab, roundLoop } from "./railway-loft.js";
export const half = 3.48;
const shape = [
    [-0.92, 0.77, 0.82],
    [-0.85, 1.11, 1.24],
    [-0.73, 1.31, 1.54],
    [-0.58, 1.416, 1.78],
    [-0.42, 1.493, 1.91],
    [-0.16, 1.54, 1.995],
    [0.22, 1.562, 2.04],
    [0.55, 1.553, 2.025],
    [0.94, 1.526, 1.926],
    [1.16, 1.509, 1.816],
    [1.75, 1.449, 1.465],
    [2.1, 1.385, 1.201],
    [2.27, 1.345, 1.045],
    [2.43, 1.288, 0.867],
    [2.54, 1.215, 0.735],
    [2.65, 1.083, 0.61],
    [2.74, 0.877, 0.49],
    [2.8, 0.571, 0.375],
    [2.829, 0.26, 0.23],
    [2.838, 0, 0],
];
export const section = (y) => contour(y, shape);
const levels = (a, b, mid) => [
    a,
    ...shape.filter(([y], i) => y > a && y < b && (!mid || i % 2 === 0)).map((row) => row[0]),
    b,
];
function sidePoint(side, z, y, out = 0) {
    return [side * (section(y)[0] + out), y, z];
}
function bowPoint(phi, y, out = 0) {
    const [w, d] = section(y);
    return [Math.sin(phi) * (w + out), y, half + Math.cos(phi) * (d + out)];
}
function surface(list, side, a, b, low, high, color, grade, offset = 0, mid = false, steps = 1, panel = -1) {
    const ys = levels(low, high, mid);
    pigment(
        list,
        patch(
            steps,
            ys.length - 1,
            (u, v) => {
                const y = ys[Math.round((ys.length - 1) * v)],
                    t = mix(a, b, u);
                return side ? sidePoint(side, t, y, offset) : bowPoint(t, y, offset);
            },
            side > 0,
            (u, v) => {
                if (panel < 0) return [mix(a, b, u) * (side ? 1.3 : 2.2), mix(low, high, v) * 1.3];
                const y = ys[Math.round((ys.length - 1) * v)];
                return [
                    0.002 + 0.996 * (side > 0 ? 1 - u : u),
                    (panel + 0.004 + (0.992 * (high - y)) / (high - low)) * 0.25,
                ];
            },
        ),
        color,
        grade,
    );
}
const wide = [
    [-half, -0.79],
    [0.79, half],
];
const pi = Math.PI;
function flutes(list, side, a, b, mid) {
    // A continuous rolled metal skin. The curved crest and recessed trough survive at grazing angles.
    const count = 6,
        nx = side ? 1 : mid ? 10 : 24,
        subdivisions = mid ? 2 : 4;
    const y0 = -0.51,
        pitch = 0.115;
    for (let i = 0; i < count; i++) {
        const g = patch(
            nx,
            subdivisions,
            (u, v) => {
                const y = y0 + (i + v) * pitch,
                    t = mix(a, b, u);
                const off = 0.008 + 0.029 * Math.sin(pi * v) ** 1.15;
                return side ? sidePoint(side, t, y, off) : bowPoint(t, y, off);
            },
            side > 0,
            (u, v) => [mix(a, b, u) * (side ? 1 : 2), v * 0.18],
        );
        pigment(list, g, i === 0 ? p.sill : p.chrome, f.nickel);
    }
}
function belt(list, side, a, b, mid) {
    surface(list, side, a, b, -0.92, -0.56, 0x504b48, f.nickel, 0, mid, side ? 1 : mid ? 10 : 24);
    surface(list, side, a, b, -0.56, -0.5, p.sill, f.nickel, 0, mid, side ? 1 : mid ? 10 : 24);
    surface(list, side, a, b, -0.51, 0.19, p.sill, f.nickel, 0, mid, side ? 1 : mid ? 10 : 24);
    flutes(list, side, a, b, mid);
    for (const [lo, hi, color, grade, out] of [
        [0.18, 0.215, p.chrome, f.nickel, 0.017],
        [0.215, 0.932, p.ivory, f.enamel, 0],
        [0.932, 0.958, p.bronze, f.nickel, 0.015],
        [0.958, 1.005, p.chrome, f.nickel, 0.023],
        [1.005, 1.037, p.gasket, f.soft, 0.008],
    ]) {
        const coachwork = lo === 0.215;
        const row = side === 0 ? 2 : side * (a + b) > 0 ? 0 : 1;
        surface(
            list,
            side,
            a,
            b,
            lo,
            hi,
            color,
            coachwork ? f.crest : grade,
            out,
            mid,
            side ? 1 : mid ? 10 : 24,
            coachwork ? row : -1,
        );
    }
}
function edgeLoop(list, side, z, y, w, h, r, mid) {
    const loops = [
        [w, h, r, 0.01],
        [w - 0.034, h - 0.034, r - 0.016, 0.031],
        [w - 0.073, h - 0.073, r - 0.029, 0.024],
        [w - 0.097, h - 0.097, r - 0.037, 0.01],
    ];
    for (let i = 0; i < loops.length - 1; i++) {
        const paths = loops.slice(i, i + 2).map(([w, h, r]) => roundLoop(w, h, r, mid ? 2 : 4));
        const n = paths[0].length;
        pigment(
            list,
            patch(
                n,
                1,
                (u, v) => {
                    const k = Math.round(u * n) % n,
                        [dz, dy] = paths[v][k];
                    return sidePoint(side, z + dz, y + dy, loops[i + v][3]);
                },
                side > 0,
            ),
            i === 1 ? p.bronze : p.gasket,
            i === 1 ? f.nickel : f.soft,
        );
    }
}
function carRoof(list, mid) {
    for (const side of [-1, 1]) {
        surface(list, side, -half, half, 2.4, 2.46, p.chrome, f.nickel, 0.009, mid);
        surface(list, side, -half, half, 2.46, 2.838, 0xe1d4bc, f.nickel, 0, mid);
    }
    // A low spun intake with continuous rolled ends, above the arched main pressing.
    const g = new T.SphereGeometry(1, mid ? 12 : 24, mid ? 6 : 12);
    pigment(list, g.scale(0.55, 0.135, 2.73).translate(0, 2.808, 0), p.nickel, f.nickel);
}
export function coachHull(s, mid) {
    carRoof(s.car, mid);
    for (const side of [-1, 1]) {
        surface(s.car, side, -half, half, -0.92, 0.02, 0x5a554e, f.nickel, -0.054, mid);
        for (const [a, b] of wide) {
            belt(s.car, side, a, b, mid);
            const glazing = mid ? s.car : s.windows;
            surface(glazing, side, a, b, 1.03, 2.42, 0x364456, f.smoked, -0.009, mid);
            for (let j = 0; j < 2; j++) {
                const z = mix(a, b, (j + 0.5) / 2);
                if (!mid) edgeLoop(s.car, side, z, 1.71, (b - a) / 2, 1.39, 0.14, false);
            }
            for (const z of [a + 0.028, (a + b) / 2, b - 0.028]) {
                surface(s.car, side, z - 0.037, z + 0.037, 1.016, 2.425, p.gasket, f.soft, 0.012, mid);
                surface(s.car, side, z - 0.015, z + 0.015, 1.035, 2.408, p.nickel, f.nickel, 0.028, mid);
            }
            surface(s.car, side, a, b, 2.07, 2.112, p.bronze, f.nickel, 0.018, mid);
            for (const z of [a + 0.07, b - 0.07])
                surface(s.car, side, z - 0.009, z + 0.009, 2.108, 2.4, p.nickel, f.nickel, 0.016, mid);
        }
        surface(s.car, side, -0.792, 0.792, 2.171, 2.42, 0x393e43, f.smoked, -0.011, mid);
        surface(s.car, side, -0.82, 0.82, 2.16, 2.224, p.nickel, f.nickel, 0.019, mid);
        // Fired destination tile in the cant rail, above the sliding vestibule.
        surface(s.car, side, -0.701, 0.701, 2.237, 2.445, p.bronze, f.nickel, 0.03, mid);
        surface(s.car, side, -0.681, 0.681, 2.251, 2.427, p.cobalt, f.crest, 0.035, mid, 1, 3);
        for (const z of [-0.807, 0.807]) {
            surface(s.car, side, z - 0.041, z + 0.041, 0.045, 2.17, p.gasket, f.soft, 0.012, mid);
            surface(s.car, side, z - 0.021, z + 0.021, 0.045, 2.19, p.nickel, f.nickel, 0.022, mid);
        }
        surface(s.car, side, -0.79, 0.79, -0.55, 0.045, p.sill, f.nickel, -0.024, mid);
    }
    slab(s.car, 0, -0.845, 0, 1.72, 0.1, half * 2, p.rubber, f.soft);
}

function wing(list, side, mid) {
    // The eyebrow is a pressed casting. Its recessed valance cradles the lamp and
    // sweeps all the way from the centre prow into the continuous windscreen sill.
    const curve = [
        [0, 0.015, 0.31, 0.4, 0.12],
        [0.1, 0.13, 0.47, 0.61, 0.14],
        [0.24, 0.35, 0.64, 0.78, 0.13],
        [0.4, 0.59, 0.71, 0.83, 0.13],
        [0.54, 0.83, 0.74, 0.87, 0.12],
        [0.69, 1.015, 0.72, 0.91, 0.082],
        [0.83, 1.15, 0.78, 0.954, 0.062],
        [1, 1.37, 0.966, 0.989, 0.02],
    ];
    const rows = [
        [0, 0],
        [0.11, 0.55],
        [0.34, 1],
        [0.65, 1.04],
        [0.88, 0.63],
        [1, 0],
    ];
    pigment(
        list,
        patch(
            mid ? 8 : 22,
            rows.length - 1,
            (u, v) => {
                const [x, lo, hi, proud] = contour(u, curve),
                    [t, r] = rows[Math.round(v * (rows.length - 1))];
                const y = mix(lo, hi, t),
                    [w, d] = section(y);
                return [side * x, y, half + d * Math.sqrt(Math.max(0, 1 - (x / w) ** 2)) + 0.024 + proud * r];
            },
            side < 0,
        ),
        p.chrome,
        f.nickel,
    );
}
function shroud(list, side, mid) {
    const centre = section(0.545)[0] * Math.sin(0.5);
    pigment(
        list,
        patch(
            mid ? 14 : 30,
            4,
            (u, v) => {
                const a = 2 * pi * u,
                    c = Math.cos(a),
                    t = Math.max(c, 0) ** 3;
                const x = centre + mix(0.285 * c + 0.335 * t, 0.205 * c, v),
                    y = 0.545 + mix(0.264 * Math.sin(a) + 0.284 * t, 0.205 * Math.sin(a), v);
                const [w, d] = section(y),
                    z = half + d * Math.sqrt(Math.max(0.0001, 1 - (x / w) ** 2));
                return [x * side, y, z + 0.025 + 0.06 * Math.sin(pi * v) + 0.045 * v];
            },
            side < 0,
        ),
        p.chrome,
        f.nickel,
    );
}
function lamp(list, side, mid) {
    const phi = side * 0.5,
        y = 0.545,
        [x, , z] = bowPoint(phi, y, 0.039),
        nx = Math.sin(phi) * 0.86,
        nz = Math.sqrt(1 - nx * nx);
    const optic = [
        [0.268, -0.065, p.bronze, f.nickel],
        [0.258, 0.016, p.sill, f.nickel],
        [0.233, 0.091, p.chrome, f.nickel],
        [0.208, 0.108, p.brass, f.nickel],
        [0.189, 0.094, 0x38291b, f.soft],
        [0.168, 0.102, p.brass, f.nickel],
        [0.161, 0.119, p.lamp, f.lens],
        [0.11, 0.149, p.lamp, f.lens],
        [0.001, 0.168, p.lamp, f.lens],
    ];
    for (let i = 1; i < optic.length; i++) {
        const [r0, h0] = optic[i - 1],
            [r1, h1, c, kind] = optic[i];
        function local(u, v) {
            const a = 2 * pi * u,
                r = mix(r0, r1, v);
            return [r * Math.cos(a), r * Math.sin(a), mix(h0, h1, v)];
        }
        pigment(
            list,
            patch(
                mid ? 12 : 32,
                1,
                (u, v) => {
                    const [a, b, d] = local(u, v);
                    return [x + nz * a + nx * d, y + b, z - nx * a + nz * d];
                },
                false,
                (u, v) => {
                    const [a, b] = local(u, v);
                    return [0.5 + a / 0.326, 0.5 - b / 0.326];
                },
            ),
            c,
            kind,
        );
    }
}
export function coachBow(s, mid) {
    const steps = mid ? 10 : 24,
        a = -pi / 2,
        b = pi / 2;
    belt(s.nose, 0, a, b, mid);
    surface(mid ? s.nose : s.windshield, 0, a, b, 1.03, 2.2, 0x344153, f.smoked, -0.009, mid, steps);
    for (const [lo, hi, c, kind, out] of [
        [2.18, 2.21, p.gasket, f.soft, 0.005],
        [2.21, 2.258, p.chrome, f.nickel, 0.025],
        [2.258, 2.51, p.cobalt, f.enamel, 0.009],
        [2.51, 2.535, p.bronze, f.nickel, 0.003],
        [2.535, 2.838, 0xe1d4bc, f.nickel, 0],
    ])
        surface(s.nose, 0, a, b, lo, hi, c, kind, out, mid, steps);
    // Glazed cant-rail wedges turn into the cab's blue visor at the first interior pillar.
    for (const side of [-1, 1]) {
        pigment(
            s.nose,
            patch(
                6,
                1,
                (u, v) => {
                    const t = side * mix(0.94, pi / 2, u),
                        y = mix(2.175, 2.18 + 0.331 * u, v);
                    return bowPoint(t, y, 0.016);
                },
                side < 0,
            ),
            0x253445,
            f.smoked,
        );
        wing(s.nose, side, mid);
        shroud(s.nose, side, mid);
        lamp(s.nose, side, mid);
    }
    for (const phi of [-1.28, -0.62, 0, 0.62, 1.28]) {
        for (const [width, out, color] of [
            [0.019, 0.005, p.gasket],
            [0.008, 0.018, p.nickel],
        ])
            surface(s.nose, 0, phi - width, phi + width, 1.008, 2.233, color, f.nickel, out, mid);
    }
    pigment(
        s.nose,
        patch(
            steps,
            1,
            (u, v) => {
                const [x, y, z] = bowPoint(mix(a, b, u), -0.92);
                return [x * v, y, half + (z - half) * v];
            },
            false,
        ),
        p.rubber,
        f.soft,
    );
    if (!mid) {
        // A curved sill, binnacle and shaded lamp fill the visible cab recess.
        pigment(
            s.nose,
            patch(
                24,
                1,
                (u, v) => {
                    const phi = mix(-pi / 2, pi / 2, u),
                        x = 1.43 * Math.sin(phi),
                        depth = 1.74 * Math.cos(phi);
                    return [x * (0.77 + 0.23 * v), 0.864 + 0.108 * v, half + depth * (0.67 + 0.33 * v)];
                },
                true,
            ),
            0x704c35,
            f.soft,
        );
        pigment(
            s.nose,
            new T.SphereGeometry(1, 12, 6).scale(0.365, 0.106, 0.195).translate(0, 0.961, 4.29),
            p.bronze,
            f.nickel,
        );
        pigment(
            s.nose,
            patch(18, 1, (u, v) => {
                const t = mix(-pi / 2, pi / 2, u);
                return [Math.sin(t) * 1.28 * v, 2.3 + 0.17 * (1 - v), half + Math.cos(t) * 0.89 * v];
            }),
            0xb19d7d,
            f.enamel,
        );
        pigment(
            s.nose,
            new T.SphereGeometry(1, 14, 7).scale(0.19, 0.061, 0.19).translate(0, 2.274, 3.89),
            0xffcb87,
            f.lens,
        );
        for (const x of [-0.93, 0.93]) {
            slab(s.nose, x, 0.995, 3.54, 0.19, 0.059, 0.19, p.bronze, f.nickel);
            slab(s.nose, x, 1.103, 3.54, 0.032, 0.202, 0.032, p.brass, f.nickel);
            pigment(
                s.nose,
                new T.SphereGeometry(1, 12, 6).scale(0.094, 0.066, 0.094).translate(x, 1.22, 3.54),
                0xffc990,
                f.lens,
            );
        }
    }
}
