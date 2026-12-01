// A straddle-beam cassette. Distance is measured on the railway survey, so the
// running faces, reveals, joints and underside all follow the same curves.
import * as T from "three";
import { patch, pigment, mergeParts, coat as f, palette as p, roundLoop, mix } from "./railway-loft.js";

const casing = [
    [0, -1.48],
    [0.4, -1.48],
    [0.47, -1.456],
    [0.52, -1.39],
    [0.55, -1.28],
    [0.69, -1.17],
    [0.79, -1.05],
    [0.852, -0.93],
    [0.882, -0.855],
    [0.892, -0.81],
    [0.905, -0.74],
    [0.917, -0.665],
    [0.924, -0.6],
    [0.933, -0.46],
    [0.937, -0.3],
    [0.93, -0.215],
    [0.907, -0.131],
    [0.876, -0.083],
    [0.831, -0.043],
    [0.784, -0.023],
];
const rightPlate = [
    [0.784, -0.023],
    [0.778, 0.01],
    [0.762, 0.04],
    [0.735, 0.055],
    [0.5, 0.073],
    [0.237, 0.08],
    [0.04, 0.078],
    [0.025, 0.065],
    [0.025, 0.026],
];
const rightHalf = [...casing, ...rightPlate.slice(1), [0, 0.026]];
const outside = [
    ...rightHalf,
    ...rightHalf
        .slice(1, -1)
        .reverse()
        .map(([x, y]) => [-x, y]),
];
function sampleLine(line, a, b, tolerance = 0.016) {
    const qs = [line.pose(a)],
        meters = [a];
    function span(start, end, first, last) {
        const vx = last.x - first.x,
            vz = last.z - first.z,
            length2 = vx * vx + vz * vz;
        const middle = line.pose((start + end) / 2);
        const excess = [line.pose(mix(start, end, 0.25)), middle, line.pose(mix(start, end, 0.75))].some((q) => {
            const t = length2 ? T.MathUtils.clamp(((q.x - first.x) * vx + (q.z - first.z) * vz) / length2, 0, 1) : 0;
            return Math.hypot(q.x - first.x - t * vx, q.z - first.z - t * vz) > tolerance;
        });
        if (excess && end - start > 0.32) {
            span(start, (start + end) / 2, first, middle);
            span((start + end) / 2, end, middle, last);
        } else {
            qs.push(last);
            meters.push(end);
        }
    }
    span(a, b, qs[0], line.pose(b));
    return { qs, meters };
}
function point(q, x, y, o) {
    return [q.x - o.x + q.dz * x, y, q.z - o.z - q.dx * x];
}
function run(panel, poses, profile, c, kind, o, flip = false) {
    const { qs, meters } = poses,
        n = qs.length - 1,
        m = profile.length - 1;
    const lengths = [0];
    for (let i = 1; i <= m; i++)
        lengths.push(lengths.at(-1) + Math.hypot(profile[i][0] - profile[i - 1][0], profile[i][1] - profile[i - 1][1]));
    pigment(
        panel,
        patch(
            n,
            m,
            (u, v) => {
                const q = qs[Math.round(u * n)],
                    [x, y] = profile[Math.round(v * m)];
                return point(q, x, y, o);
            },
            !flip,
            (u, v) => [meters[Math.round(u * n)], lengths[Math.round(v * m)]],
        ),
        c,
        kind,
    );
}
function terminal(parts, line, d, o, detail) {
    // In service the core is sealed. Only the exterior cover and its rolled edge
    // are modelled, even when the nearest platform uses the highest detail.
    const q = line.pose(d),
        begin = d === 0,
        facing = begin ? -1 : 1;
    const shell =
        detail === 2
            ? outside.filter((_, i) => i % 3 === 0)
            : detail === 1
              ? outside.filter((_, i) => i % 2 === 0)
              : outside;
    const shape = new T.Shape();
    shell.forEach(([x, y], i) => shape[i ? "lineTo" : "moveTo"](x, y));
    shape.closePath();
    const cap = new T.ShapeGeometry(shape);
    const pos = cap.attributes.position,
        uv = cap.attributes.uv;
    for (let i = 0; i < pos.count; i++) {
        const x = pos.getX(i),
            y = pos.getY(i),
            [wx, wy, wz] = point(q, x, y, o);
        pos.setXYZ(i, wx + q.dx * 0.009 * facing, wy, wz + q.dz * 0.009 * facing);
        uv.setXY(i, (x + 0.94) / 1.88, (0.08 - y) / 1.56);
    }
    if (begin)
        for (let i = 0; i < cap.index.count; i += 3) {
            const a = cap.index.array;
            [a[i + 1], a[i + 2]] = [a[i + 2], a[i + 1]];
        }
    cap.computeVertexNormals();
    pigment(parts, cap, 0xa99982, f.endcap);
    if (detail === 2) return;
    for (const side of [-1, 1]) {
        const rim = detail === 1 ? [casing[2], casing[6], casing[10], casing[16], casing[19]] : casing.slice(2);
        pigment(
            parts,
            patch(
                rim.length - 1,
                2,
                (u, v) => {
                    const [x, y] = rim[Math.round(u * (rim.length - 1))];
                    const edge = point(q, side * (x - 0.045 * v), y + (-0.7 - y) * 0.058 * v, o);
                    const lip = facing * (0.01 + 0.007 * Math.sin(v * Math.PI));
                    return [edge[0] + q.dx * lip, edge[1], edge[2] + q.dz * lip];
                },
                side > 0 === begin,
            ),
            p.nickel,
            f.nickel,
        );
    }
}
function build(line, i, num, detail) {
    const a = (line.length * i) / num,
        b = (line.length * (i + 1)) / num,
        o = line.pose((a + b) / 2),
        parts = [];
    const whole = sampleLine(line, a, b, [0.029, 0.067, 0.225][detail]),
        mid = detail === 1,
        far = detail === 2;
    function section(prof, color, grade, side = 1, poses = whole) {
        const mirrored = prof.map(([x, y]) => [side * x, y]);
        run(parts, poses, mirrored, color, grade, o, side < 0);
    }
    for (const s of [-1, 1]) {
        // Hard boundaries at the gasket and enamel groove, continuous bend normals within each sheet.
        section(far ? [casing[0], casing[2], casing[6], casing[9]] : casing.slice(0, 10), p.ivory, f.enamel, s);
        section(
            far ? [casing[9], [0.903, -0.697]] : [casing[9], [0.886, -0.798], [0.893, -0.718], [0.903, -0.697]],
            0x25386b,
            f.enamel,
            s,
        );
        section(
            far ? [[0.903, -0.697], casing[15], casing[19]] : [[0.903, -0.697], [0.913, -0.69], ...casing.slice(11)],
            0xe6d3b6,
            f.enamel,
            s,
        );
        const plate = far
            ? [rightPlate[0], rightPlate[3], [0, 0.078]]
            : mid
              ? [rightPlate[0], rightPlate[2], rightPlate[3], rightPlate[5], rightPlate[6], rightPlate[8]]
              : rightPlate;
        section(plate, 0xc6bfb2, f.nickel, s);
        if (!far)
            section(
                [
                    [0.025, 0.026],
                    [0, 0.026],
                ],
                p.gasket,
                f.soft,
                s,
            );
    }
    const interval = line.length / Math.max(1, Math.round(line.length / 4.9));
    for (let n = Math.ceil(a / interval - 0.5); (n + 0.5) * interval < b; n++) {
        const d = (n + 0.5) * interval;
        if (far || (mid && n % 2)) continue;
        const poses = sampleLine(line, d - 0.018, d + 0.018);
        for (const side of [-1, 1]) {
            const seam = mid ? [casing[1], casing[6], casing[10], casing[14], casing[19]] : casing.slice(1);
            section(
                seam.map(([x, y]) => [x + 0.0025, y]),
                0x847767,
                f.nickel,
                side,
                poses,
            );
            if (n % 2 || mid) continue;
            // Bronzed socket and a prismatic diffuser, recessed flush to the service panel.
            const q = line.pose(d + 0.62),
                loop = (w, h, r) => roundLoop(w, h, r, 2);
            const loops = [
                [loop(0.289, 0.112, 0.025), 0.935],
                [loop(0.274, 0.1, 0.021), 0.948],
                [loop(0.236, 0.065, 0.014), 0.949],
                [loop(0.229, 0.06, 0.013), 0.941],
            ];
            for (let k = 0; k < 3; k++) {
                const m = loops[k][0].length;
                pigment(
                    parts,
                    patch(
                        m,
                        1,
                        (u, v) => {
                            const [ring, x] = loops[k + v],
                                [z, y] = ring[Math.round(u * m) % m],
                                v3 = point(q, side * x, y - 0.492, o);
                            return [v3[0] + q.dx * z, v3[1], v3[2] + q.dz * z];
                        },
                        side > 0,
                    ),
                    k === 2 ? p.bronze : p.brass,
                    f.nickel,
                );
            }
            const m = loops[3][0].length;
            pigment(
                parts,
                patch(
                    m,
                    1,
                    (u, v) => {
                        const [z, y] = loops[3][0][Math.round(u * m) % m],
                            v3 = point(q, side * 0.9415, y * (1 - v) - 0.492, o);
                        return [v3[0] + q.dx * z * (1 - v), v3[1], v3[2] + q.dz * z * (1 - v)];
                    },
                    side > 0,
                    (u, v) => {
                        const [z, y] = loops[3][0][Math.round(u * m) % m];
                        return [0.5 + (z * (1 - v)) / 0.233, 0.5 - (y * (1 - v)) / 0.067];
                    },
                ),
                0xffad44,
                f.lens,
            );
        }
    }
    if (!line.closed && line.id !== "civic")
        for (const d of [0, line.length])
            if (d === 0 ? i === 0 : i === num - 1) {
                terminal(parts, line, d, o, detail);
                const e = d === 0 ? 1 : -1;
                const sleeve = sampleLine(line, Math.min(d, d + 0.06 * e), Math.max(d, d + 0.06 * e));
                for (const s of [-1, 1])
                    section(
                        casing.slice(1).map(([x, y]) => [x + 0.006, y]),
                        p.nickel,
                        f.nickel,
                        s,
                        sleeve,
                    );
            }
    return mergeParts(parts);
}
export function guideway(k, line) {
    const chunks = Math.ceil(line.length / 38);
    for (let i = 0; i < chunks; i++) {
        const o = line.pose((line.length * (i + 0.5)) / chunks);
        for (const detail of k.nativeRailLods ? [0, 1, 2] : [1])
            k.railwaySection(build(line, i, chunks, detail), o.x, line.height - 1, o.z, line.id + "_" + i, detail);
    }
}
