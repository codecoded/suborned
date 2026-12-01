// Transverse sections share a datum with the boarding doors and the guideway.
// Glass is a separate near-only skin. Seats, frames and the cab sit behind it.
import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";

export const railPaint = {
    ivory: 0xe2cfab,
    cobalt: 0x203c80,
    nickel: 0xc7bfae,
    brass: 0xbf945a,
    oxblood: 0x98463a,
    rubber: 0x302d32,
    leather: 0xac6143,
    lamp: 0xffdd91,
    amber: 0xedb269,
};
const p = railPaint;
const enamel = 1,
    metal = 2,
    fabric = 3,
    light = 4,
    print = 5,
    livery = 7;
const half = 3.48;
const profile = [
    // height, half width, cab projection ahead of the coach end
    [-0.34, 1.08, 0.94],
    [-0.26, 1.28, 1.21],
    [-0.06, 1.435, 1.44],
    [0.12, 1.49, 1.57],
    [0.36, 1.525, 1.65],
    [0.88, 1.525, 1.56],
    [1.015, 1.515, 1.47],
    [2.03, 1.435, 1.02],
    [2.18, 1.398, 0.92],
    [2.4, 1.32, 0.76],
    [2.53, 1.18, 0.68],
    [2.65, 0.88, 0.59],
    [2.71, 0.48, 0.5],
    [2.735, 0.015, 0.43],
];
function dimensions(y) {
    for (let i = 1; i < profile.length; i++) {
        const a = profile[i - 1],
            b = profile[i];
        if (y <= b[0]) {
            const t = (y - a[0]) / (b[0] - a[0]);
            return [T.MathUtils.lerp(a[1], b[1], t), T.MathUtils.lerp(a[2], b[2], t)];
        }
    }
    return profile.at(-1).slice(1);
}
function grid(columns, rows, sample, flip = false) {
    const pos = [],
        uv = [],
        ids = [];
    for (let j = 0; j <= rows; j++)
        for (let i = 0; i <= columns; i++) {
            const u = i / columns,
                v = j / rows;
            pos.push(...sample(u, v));
            uv.push(u, v);
            if (i < columns && j < rows) {
                const a = j * (columns + 1) + i,
                    b = a + 1,
                    c = a + columns + 1,
                    d = c + 1;
                ids.push(...(flip ? [a, c, b, b, c, d] : [a, b, c, b, d, c]));
            }
        }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
    g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2));
    g.setIndex(ids);
    g.computeVertexNormals();
    return g;
}
function skin(list, g, pigment, kind) {
    const n = g.attributes.position.count,
        c = new T.Color(pigment);
    if (!g.index) g.setIndex(Array.from({ length: n }, (_, i) => i));
    const rgb = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) c.toArray(rgb, i * 3);
    g.setAttribute("color", new T.BufferAttribute(rgb, 3));
    g.setAttribute("finish", new T.Float32BufferAttribute(new Float32Array(n).fill(kind), 1));
    list.push(g);
}
function box(list, x, y, z, w, h, d, c, grade) {
    skin(list, new T.BoxGeometry(w, h, d).translate(x, y, z), c, grade);
}
function bulb(list, x, y, z, w, h, d, c, grade, segments = 12) {
    skin(list, new T.SphereGeometry(1, segments, 8).scale(w, h, d).translate(x, y, z), c, grade);
}
function rail(list, a, b, r, tint, kind) {
    const start = new T.Vector3(...a),
        end = new T.Vector3(...b);
    const axis = end.clone().sub(start),
        mid = start.add(end).multiplyScalar(0.5);
    const tube = new T.CylinderGeometry(r, r, axis.length(), 8).applyQuaternion(
        new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), axis.normalize()),
    );
    skin(list, tube.translate(mid.x, mid.y, mid.z), tint, kind);
}
function sideBand(list, side, z0, z1, y0, y1, c, kind, proud = 0) {
    skin(
        list,
        grid(
            1,
            1,
            (u, v) => {
                const y = T.MathUtils.lerp(y0, y1, v);
                return [side * (dimensions(y)[0] + proud), y, T.MathUtils.lerp(z0, z1, u)];
            },
            side > 0,
        ),
        c,
        kind,
    );
}
function bowBand(list, y0, y1, c, kind, proud = 0, steps = 20) {
    skin(
        list,
        grid(steps, 1, (u, v) => {
            const ang = (u - 0.5) * Math.PI,
                y = T.MathUtils.lerp(y0, y1, v),
                [w, d] = dimensions(y);
            return [Math.sin(ang) * (w + proud), y, half + Math.cos(ang) * (d + proud)];
        }),
        c,
        kind,
    );
}
const strips = [
    [-0.34, -0.26, p.rubber, fabric],
    [-0.26, -0.06, p.nickel, metal],
    [-0.06, 0.12, p.nickel, metal],
    [0.12, 0.36, p.nickel, metal],
    [0.36, 0.88, p.ivory, enamel],
    [0.88, 1.015, p.nickel, metal],
    [2.03, 2.18, p.cobalt, enamel],
    [2.18, 2.4, p.cobalt, enamel],
    [2.4, 2.53, p.cobalt, enamel],
    [2.53, 2.65, p.ivory, enamel],
    [2.65, 2.71, p.ivory, enamel],
    [2.71, 2.735, p.ivory, enamel],
];
function underfairing(list) {
    // The skirt rolls down around the beam. The narrow channel between its cheeks
    // stays open for the running surfaces on curves as well as on the tangents.
    const stations = [
        [-3.45, 0.47],
        [-3.18, 0.75],
        [-2.77, 0.97],
        [-2.25, 1],
        [2.25, 1],
        [2.77, 0.97],
        [3.18, 0.75],
        [3.45, 0.47],
    ];
    const section = [
        [-0.275, 1.24],
        [-0.405, 1.26],
        [-0.61, 1.18],
        [-0.81, 1.055],
        [-0.875, 0.985],
    ];
    for (const side of [-1, 1])
        for (let i = 1; i < section.length; i++) {
            const [bottom, bw] = section[i],
                [top, tw] = section[i - 1];
            skin(
                list,
                grid(
                    stations.length - 1,
                    1,
                    (u, v) => {
                        const [z, depth] = stations[Math.round(u * (stations.length - 1))];
                        const y = T.MathUtils.lerp(bottom, top, v),
                            width = T.MathUtils.lerp(bw, tw, v);
                        return [side * width, -0.26 + (y + 0.26) * depth, z];
                    },
                    side > 0,
                ),
                i === 1 ? p.nickel : i === 4 ? 0x594f45 : 0x9a9084,
                metal,
            );
        }
}
function seat(list, side, z) {
    const x = side * 0.95;
    const outline = [
        [0.235, 0.475],
        [0.272, 0.526],
        [0.218, 0.6],
        [-0.143, 0.605],
        [-0.233, 1.094],
        [-0.286, 1.165],
        [-0.357, 1.171],
        [-0.393, 1.108],
        [-0.31, 0.505],
        [-0.24, 0.466],
    ];
    const edge = [
        [-0.395, 0.88],
        [-0.34, 1],
        [0.34, 1],
        [0.395, 0.88],
    ];
    const cush = grid(
        outline.length,
        3,
        (u, v) => {
            const [dz, y] = outline[Math.round(u * outline.length) % outline.length];
            const [dx, scale] = edge[Math.round(v * 3)];
            return [x + dx, 0.51 + (y - 0.51) * scale, z + dz * scale];
        },
        true,
    );
    skin(list, cush, p.oxblood, fabric);
    for (const side of [-1, 1]) {
        const shape = new T.Shape();
        outline.forEach(([dz, y], i) => shape[i ? "lineTo" : "moveTo"](dz * 0.88, (y - 0.51) * 0.88));
        shape.closePath();
        const cap = new T.ShapeGeometry(shape);
        const vertices = cap.attributes.position;
        for (let i = 0; i < vertices.count; i++) {
            const dz = vertices.getX(i),
                dy = vertices.getY(i);
            vertices.setXYZ(i, x + side * 0.395, 0.51 + dy, z + dz);
        }
        if (side > 0) {
            const ix = cap.index.array;
            for (let i = 0; i < ix.length; i += 3) [ix[i + 1], ix[i + 2]] = [ix[i + 2], ix[i + 1]];
        }
        cap.computeVertexNormals();
        skin(list, cap, p.oxblood, fabric);
    }
    skin(
        list,
        new T.SphereGeometry(1, 8, 4).scale(0.25, 0.047, 0.055).translate(x, 1.135, z - 0.317),
        0xcbad86,
        fabric,
    );
}
function buildCoach(s) {
    for (const side of [-1, 1]) {
        for (const [low, high, c, kind] of strips) {
            const spans =
                high <= 0.12 || low >= 2.18
                    ? [[-half, half]]
                    : [
                          [-half, -0.79],
                          [0.79, half],
                      ];
            for (const [a, b] of spans) sideBand(s.car, side, a, b, low, high, c, kind);
        }
        for (const sign of [-1, 1]) {
            const a = sign < 0 ? -half : 0.79,
                b = sign < 0 ? -0.79 : half;
            sideBand(s.windows, side, a, b, 1.015, 2.035, 0x354758, enamel);
            for (const z of [a + 0.035, (a + b) / 2, b - 0.035]) {
                const k = 0.039;
                sideBand(s.car, side, z - k, z + k, 1.006, 2.055, p.rubber, fabric, 0.011);
                sideBand(s.car, side, z - 0.016, z + 0.016, 1.01, 2.05, p.nickel, metal, 0.022);
            }
            for (const y of [-0.025, 0.067, 0.162, 0.258]) {
                sideBand(s.car, side, a, b, y, y + 0.032, p.nickel, metal, 0.019);
                sideBand(s.car, side, a, b, y + 0.032, y + 0.046, 0x7c746d, metal, 0.014);
            }
            skin(
                s.stripe,
                grid(
                    1,
                    1,
                    (u, v) => {
                        const t = sign > 0 ? 1 - u : u,
                            y = 0.678 + (v - 0.5) * (0.035 + 0.085 * t);
                        return [side * 1.535, y, T.MathUtils.lerp(a, b, u)];
                    },
                    side > 0,
                ),
                0xffffff,
                livery,
            );
            sideBand(s.car, side, a, b, 2.394, 2.426, p.nickel, metal, 0.012);
        }
        for (const z of [-0.815, 0.815]) box(s.car, side * 1.48, 1.13, z, 0.11, 2.06, 0.062, p.nickel, metal);
        sideBand(s.car, side, -0.79, 0.79, 2.033, 2.18, p.cobalt, enamel);
    }
    box(s.car, 0, 0.06, 0, 2.89, 0.12, 6.97, 0x5b4d49, fabric);
    box(s.car, 0, 2.315, 0, 2.64, 0.12, 6.89, 0xd7c29b, enamel);
    for (const x of [-0.62, 0.62]) box(s.car, x, 2.237, 0, 0.075, 0.042, 6.45, p.lamp, light);
    for (const z of [-2.92, -1.68, 1.68, 2.92])
        for (const side of [-1, 1]) {
            // Paired oxblood transverse seats are visible through the open boarding bay and the windows.
            seat(s.car, side, z);
        }
    underfairing(s.car);
    for (const z of [-2.03, 2.03]) {
        // The jaws reach below the running faces, leaving the centre of the straddle beam clear.
        box(s.car, 0, -0.405, z, 2.37, 0.17, 0.99, 0x534e4b, fabric);
        for (const side of [-1, 1]) {
            box(s.car, side * 0.969, -0.665, z, 0.29, 0.57, 0.94, 0x4b4747, fabric);
            box(s.car, side * 0.995, -0.91, z, 0.27, 0.2, 0.69, p.nickel, metal);
        }
    }
    bulb(s.car, 0, 2.72, 0, 0.45, 0.115, 2.78, p.nickel, metal, 16);
    for (const side of [-1, 1]) {
        const g = grid(1, 1, (u, v) => [side * 1.532, 0.437 + v * 0.161, side * (2.25 - 1.22 * u)], false);
        // Read the winged railway crest from either platform.
        skin(s.car, g, p.ivory, print);
    }
}
function buildBow(s) {
    for (const [y0, y1, c, kind] of strips) bowBand(s.nose, y0, y1, c, kind);
    bowBand(s.windshield, 1.015, 2.035, 0x354758, enamel);
    bowBand(s.nose, 0.92, 1.008, p.nickel, metal, 0.015);
    bowBand(s.nose, 2.388, 2.416, p.nickel, metal, 0.009);
    for (const y of [-0.025, 0.067, 0.162, 0.258]) {
        bowBand(s.nose, y, y + 0.032, p.nickel, metal, 0.025);
        bowBand(s.nose, y + 0.032, y + 0.046, 0x7c746d, metal, 0.014);
    }
    for (const deg of [-63, -30, 0, 30, 63]) {
        const a = (deg * Math.PI) / 180;
        skin(
            s.nose,
            grid(1, 1, (u, v) => {
                const y = 1.004 + 1.047 * v,
                    [w, d] = dimensions(y),
                    phi = a + (u - 0.5) * 0.022;
                return [Math.sin(phi) * (w + 0.013), y, half + Math.cos(phi) * (d + 0.013)];
            }),
            p.nickel,
            metal,
        );
    }
    for (const side of [-1, 1]) {
        const x = side * 0.78;
        const lampRings = [
            [0.252, 4.785],
            [0.246, 4.857],
            [0.213, 4.94],
            [0.177, 4.975],
            [0.154, 4.964],
            [0.131, 5.002],
            [0.067, 5.035],
            [0.001, 5.046],
        ];
        for (let j = 1; j < lampRings.length; j++) {
            const [r0, z0] = lampRings[j - 1],
                [r1, z1] = lampRings[j];
            skin(
                s.nose,
                grid(14, 1, (u, v) => {
                    const a = u * Math.PI * 2,
                        r = T.MathUtils.lerp(r0, r1, v);
                    return [x + r * Math.cos(a), 0.67 + r * Math.sin(a), T.MathUtils.lerp(z0, z1, v)];
                }),
                j < 3 ? p.nickel : j < 5 ? p.brass : p.lamp,
                j < 5 ? metal : light,
            );
        }
        rail(s.nose, [side * 0.035, 0.64, 5.127], [side * 0.58, 0.88, 4.99], 0.039, p.nickel, metal);
    }
    box(s.nose, 0, 0.92, 3.81, 1.85, 0.21, 0.54, 0x483d37, fabric);
    box(s.nose, 0, 1.12, 3.58, 0.61, 0.69, 0.17, p.oxblood, fabric);
    skin(
        s.nose,
        grid(
            14,
            1,
            (u, v) => {
                const a = (u - 0.5) * Math.PI;
                return [Math.sin(a) * 1.08 * v, -0.34, half + Math.cos(a) * 0.94 * v];
            },
            true,
        ),
        p.rubber,
        fabric,
    );
}
function buildDoorsAndBellows(s) {
    function rounded(path, left, bottom, right, top, r) {
        path.moveTo(left + r, bottom);
        path.lineTo(right - r, bottom);
        path.quadraticCurveTo(right, bottom, right, bottom + r);
        path.lineTo(right, top - r);
        path.quadraticCurveTo(right, top, right - r, top);
        path.lineTo(left + r, top);
        path.quadraticCurveTo(left, top, left, top - r);
        path.lineTo(left, bottom + r);
        path.quadraticCurveTo(left, bottom, left + r, bottom);
        path.closePath();
        return path;
    }
    const panel = rounded(new T.Shape(), -0.385, 0.095, 0.385, 2.125, 0.064);
    panel.holes.push(rounded(new T.Path(), -0.279, 1.025, 0.279, 1.915, 0.089));
    const leaf = new T.ExtrudeGeometry(panel, { depth: 0.038, bevelEnabled: false, curveSegments: 3 });
    const pos = leaf.attributes.position;
    for (let i = 0; i < pos.count; i++) {
        const z = pos.getX(i),
            y = pos.getY(i),
            out = pos.getZ(i);
        pos.setXYZ(i, 1.54 - dimensions(y)[0] - 0.018 - out, y, z);
    }
    leaf.computeVertexNormals();
    skin(s.door, leaf, p.nickel, metal);
    for (const y of [0.22, 0.3, 0.38]) box(s.door, -0.017, y, 0, 0.018, 0.018, 0.64, 0x75695a, metal);
    box(s.door, -0.039, 0.68, 0.259, 0.018, 0.14, 0.046, p.rubber, fabric);
    // A rounded rectangular bellows follows the section of the passenger compartment.
    skin(
        s.joint,
        grid(16, 10, (u, v) => {
            const a = 2 * Math.PI * u,
                rib = Math.cos(v * 10 * Math.PI) * 0.046;
            const pow = (a) => Math.sign(a) * Math.pow(Math.abs(a), 0.53);
            return [pow(Math.cos(a)) * (1.26 + rib), 1.13 + pow(Math.sin(a)) * (1.23 + rib), 0.92 * (v - 0.5)];
        }),
        p.rubber,
        fabric,
    );
}
function buildDistanceSet(s) {
    for (const [lo, hi, c, grade] of [
        [-0.31, 0.2, p.nickel, metal],
        [0.2, 0.88, p.ivory, enamel],
        [0.88, 2.03, 0x324151, fabric],
        [2.03, 2.42, p.cobalt, enamel],
        [2.42, 2.64, p.ivory, enamel],
        [2.64, 2.735, p.ivory, enamel],
    ]) {
        for (const side of [-1, 1]) sideBand(s.farCar, side, -3.72, 3.72, lo, hi, c, grade);
        bowBand(s.farNose, lo, hi, c, grade, 0, 8);
    }
    for (const side of [-1, 1]) sideBand(s.farCar, side, -3.43, 3.43, 0.64, 0.72, 0xffffff, livery, 0.009);
    box(s.farCar, 0, -0.29, 0, 2.12, 0.15, 6.96, p.rubber, fabric);
}
export function rollingStock() {
    const parts = Object.fromEntries(
        ["stripe", "car", "nose", "door", "joint", "farCar", "farNose", "windows", "windshield"].map((name) => [
            name,
            [],
        ]),
    );
    buildCoach(parts);
    buildBow(parts);
    buildDoorsAndBellows(parts);
    buildDistanceSet(parts);
    // Fixed offside doors close the opposite vestibule without another moving draw.
    const fixedDoor = mergeGeometries(parts.door);
    for (const offset of [-0.4, 0.4]) parts.car.push(fixedDoor.clone().rotateY(Math.PI).translate(1.54, 0, offset));
    fixedDoor.dispose();
    for (const end of [-1, 1]) {
        for (const side of [-1, 1]) box(parts.car, side * 0.97, 1.12, end * 3.3, 0.65, 1.93, 0.095, 0x725c4a, 3);
        box(parts.car, 0, 2.1, end * 3.3, 2.51, 0.19, 0.095, p.brass, 2);
    }
    return Object.fromEntries(
        Object.entries(parts).map(([id, items]) => {
            const result = mergeGeometries(items);
            result.name = id;
            for (const item of items) item.dispose();
            return [id, result];
        }),
    );
}
