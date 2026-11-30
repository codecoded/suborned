import * as T from "three";
import precinct from "../../airmail/game/roadkit/precinct.json";
import { paint as p, floorFinish } from "./kit.js";
import { section } from "./sections.js";
import { ferryBerth as berth } from "./three-districts.js";

const floor = precinct.datum.deck;
const ivory = 0xffe4c2,
    coral = 0xeb7050,
    petrol = 0x396c70,
    nickel = 0xe3e2d0;
const alloy = { alloy: true };
const forwardJamb = berth.doorZ - berth.doorHalf,
    aftJamb = berth.doorZ + berth.doorHalf;
// Longitudinal stations give the coach a low pointed bow, an upright saloon and a boat tail.
// Each contains nose-to-tail position, half beam, profile height scale and sill rise.
const stations = [
    [-20.4, 0.025, 0.035, 0.75],
    [-19.5, 0.97, 0.17, 0.72],
    [-17.6, 2.02, 0.4, 0.57],
    [-15.2, 2.91, 0.67, 0.33],
    [-12.5, 3.5, 0.88, 0.1],
    [-9.7, 3.82, 0.98, 0],
    [-7.6, 3.95, 1, 0],
    [forwardJamb, 4, 1, 0],
    [aftJamb, 4, 1, 0],
    [5.8, 3.9, 1, 0],
    [8.9, 3.69, 0.94, 0.04],
    [11.6, 3.09, 0.78, 0.19],
    [14.6, 2.27, 0.61, 0.33],
    [16.65, 1.2, 0.37, 0.47],
    [17.74, 0.035, 0.07, 0.52],
];
// The sill is exactly on the gallery datum. The door opening cuts through
// the shell and glazing together, so a standing agent can cross the threshold.
const profile = [
    [0, -2.05],
    [0.55, -1.91],
    [0.84, -1.47],
    [0.965, -0.94],
    [0.994, -0.61],
    [1, 0],
    [1, 0.68],
    [0.989, 0.88],
    [0.956, 2.26],
    [0.88, 2.72],
    [0.73, 3.12],
    [0.42, 3.44],
    [0, 3.53],
];
function skinPoint(z, j, side) {
    const i = Math.min(stations.length - 2, Math.max(0, stations.findIndex((s) => s[0] >= z) - 1));
    const a = stations[i],
        b = stations[i + 1],
        t = T.MathUtils.clamp((z - a[0]) / (b[0] - a[0]), 0, 1);
    const [beam, up] = profile[j];
    return new T.Vector3(
        berth.x + side * beam * T.MathUtils.lerp(a[1], b[1], t),
        floor + T.MathUtils.lerp(a[3], b[3], t) + up * T.MathUtils.lerp(a[2], b[2], t),
        z,
    );
}
function body(k) {
    // Each finish shares continuous fitted normals across its neighbours at the seams.
    const finishes = {
        cream: [ivory],
        red: [coral],
        keel: [petrol],
        trim: [nickel, alloy],
        glass: [0xa4d3ce, { glass: "smoked" }],
        windscreen: [0x33616c, { window: true }],
    };
    const groups = Object.fromEntries(Object.keys(finishes).map((key) => [key, { vertices: [], normals: [] }]));
    for (const side of [-1, 1]) {
        const rings = stations.map(([z]) => profile.map((_, j) => skinPoint(z, j, side)));
        const normals = rings.map((ring, i) =>
            ring.map((_, j) => {
                const tangent = ring[Math.min(profile.length - 1, j + 1)].clone().sub(ring[Math.max(0, j - 1)]);
                const length = rings[Math.min(rings.length - 1, i + 1)][j].clone().sub(rings[Math.max(0, i - 1)][j]);
                const n = tangent.cross(length).normalize().multiplyScalar(side);
                if (j === 0 || j === ring.length - 1) {
                    n.x = 0;
                    n.normalize();
                }
                return n;
            }),
        );
        for (let i = 0; i < rings.length - 1; i++) {
            const z = stations[i][0];
            for (let j = 0; j < profile.length - 1; j++) {
                if (side === 1 && z === forwardJamb && j >= 5 && j <= 8) continue;
                const drawingGlass = (z >= -17.6 && z < -9.7 && j >= 7) || (z >= -9.7 && z < 8.9 && j >= 7 && j <= 9);
                let finish = "cream";
                if (drawingGlass) finish = z < -9.7 && (j >= 9 || z < -15.2) ? "windscreen" : "glass";
                else if (j === 0) finish = "keel";
                else if (j === 2 || j === 6) finish = "trim";
                else if (j === 3) finish = "red";
                const g = groups[finish];
                const face = [
                    [i, j],
                    [i, j + 1],
                    [i + 1, j + 1],
                    [i, j],
                    [i + 1, j + 1],
                    [i + 1, j],
                ];
                if (side < 0) face.reverse();
                for (const [iz, iy] of face) {
                    g.vertices.push(...rings[iz][iy].toArray());
                    g.normals.push(...normals[iz][iy].toArray());
                }
            }
        }
    }
    for (const [id, g] of Object.entries(groups)) {
        const mesh = new T.BufferGeometry();
        mesh.setAttribute("position", new T.Float32BufferAttribute(g.vertices, 3));
        mesh.setAttribute("normal", new T.Float32BufferAttribute(g.normals, 3));
        k.put(mesh, 0, 0, 0, ...finishes[id]);
    }
    // Broad, raked windshield across the bow and individual passenger windows aft.
    for (const side of [-1, 1]) {
        for (const z of [-17.6, -12.5, -9.7, -7.4, -5.3, forwardJamb, aftJamb, 2.05, 3.95, 5.85, 7.55, 8.9]) {
            const door = side === 1 && (z === forwardJamb || z === aftJamb);
            const first = door ? 5 : 7,
                last = z <= -9.7 ? 12 : 10;
            for (let j = first; j < last; j++)
                k.rod(
                    skinPoint(z, j, side).toArray(),
                    skinPoint(z, j + 1, side).toArray(),
                    door || z === -9.7 ? 0.085 : 0.049,
                    nickel,
                    alloy,
                );
        }
        for (let i = 2; i < 10; i++) {
            if (side === 1 && stations[i][0] === forwardJamb) continue;
            const a = stations[i][0],
                b = stations[i + 1][0];
            k.rod(skinPoint(a, 10, side).toArray(), skinPoint(b, 10, side).toArray(), 0.055, nickel, alloy);
        }
        // Enamel orbital badge fitted to the forward cheek.
        const z = -10.6,
            at = skinPoint(z, 6, side);
        for (const roll of [-0.49, 0.49])
            k.put(
                new T.TorusGeometry(1, 0.068, 4, 22)
                    .scale(0.91, 0.26, 0.35)
                    .rotateZ(roll)
                    .rotateY((side * Math.PI) / 2),
                at.x + side * 0.03,
                at.y - 0.47,
                z,
                p.brass,
                alloy,
            );
        k.put(new T.SphereGeometry(0.135, 10, 6), at.x + side * 0.04, at.y - 0.47, z, coral);
    }
    k.rod(skinPoint(forwardJamb, 9, 1).toArray(), skinPoint(aftJamb, 9, 1).toArray(), 0.085, p.brass, alloy);
}
const wingSections = [
    [2.0, 3.5, 13.25, -0.08, 0.66],
    [4.5, 5.8, 13.85, 0.05, 0.57],
    [7.05, 10.7, 15.25, 0.55, 0.38],
    [8.55, 14.05, 16.03, 1.22, 0.2],
    [8.72, 15.49, 15.92, 1.45, 0.09],
];
function tail(k) {
    for (const side of [-1, 1]) {
        // A cambered wing section rolls upwards into each tip.
        const rows = wingSections.map(([dx, front, back, y, thick]) =>
            [
                [front, 0],
                [T.MathUtils.lerp(front, back, 0.3), thick],
                [back, 0],
                [T.MathUtils.lerp(front, back, 0.32), -thick * 0.58],
            ].map(([z, h]) => [berth.x + dx * side, floor + y + h, z]),
        );
        const vertices = [];
        for (let i = 1; i < rows.length; i++) {
            for (let j = 0; j < 4; j++) {
                const l = (j + 1) % 4,
                    pts = [rows[i - 1][j], rows[i - 1][l], rows[i][l], rows[i - 1][j], rows[i][l], rows[i][j]];
                if (side < 0) pts.reverse();
                vertices.push(...pts.flat());
            }
            k.rod(rows[i - 1][0], rows[i][0], 0.09, nickel, alloy);
        }
        const wing = new T.BufferGeometry();
        wing.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
        wing.computeVertexNormals();
        k.put(wing, 0, 0, 0, ivory);
        // Two blue-glass rocket bells sit aft of the cabin. Cold at the gate.
        const x = berth.x + side * 2.87,
            y = floor + 0.96;
        const bell = (points, col, opt) =>
            k.put(
                new T.LatheGeometry(
                    points.map(([z, r]) => new T.Vector2(r, z)),
                    24,
                ).rotateX(Math.PI / 2),
                x,
                y,
                0,
                col,
                opt,
            );
        bell(
            [
                [10.4, 0.01],
                [11.2, 0.66],
                [12.7, 1.14],
                [15.2, 1.31],
                [17.05, 1.23],
                [18.2, 1.12],
            ],
            nickel,
            alloy,
        );
        bell(
            [
                [15.37, 1.32],
                [16.12, 1.3],
            ],
            coral,
        );
        bell(
            [
                [18.2, 1.12],
                [18.34, 1.06],
                [18.34, 0.87],
                [17.62, 0.67],
                [17.31, 0.19],
                [17.31, 0],
            ],
            0x305466,
        );
        k.put(new T.TorusGeometry(0.99, 0.09, 6, 24), x, y, 18.32, nickel, alloy);
        k.put(new T.TorusGeometry(0.62, 0.068, 6, 24), x, y, 17.69, 0x84d1d2);
    }
    const foil = (shape, depth, color, opt) =>
        k.put(section(shape, depth).rotateY(-Math.PI / 2), berth.x, floor, 0, color, opt);
    foil(
        [
            [6.9, 2],
            [9.6, 3.1],
            [14.9, 7.26],
            [16.8, 7.52],
            [17.22, 7.35],
            [15.8, 5.45],
            [15.28, 1.1],
        ],
        0.36,
        nickel,
        alloy,
    );
    foil(
        [
            [8.8, 2.64],
            [10.37, 3.24],
            [15.08, 6.93],
            [16.49, 7.14],
            [15.46, 5.55],
            [14.98, 1.86],
        ],
        0.39,
        coral,
    );
}
// The map uses the same beam and wing stations as the model.
export const ferryOutline = (() => {
    const edge = stations.filter(([z]) => z <= -7.6).map(([z, r]) => [r, z]);
    edge.push(
        [4, 0],
        [3.9, 5.3],
        ...wingSections.slice(1).map(([dx, front]) => [dx, front]),
        [8.72, 15.92],
        [7.05, 15.25],
        [4.18, 14.65],
        [4.0, 18.32],
        [1.77, 18.32],
        [1.62, 15.72],
        [0, 17.74],
    );
    return [
        ...edge,
        ...edge
            .slice(1, -1)
            .reverse()
            .map(([x, z]) => [-x, z]),
    ].map(([x, z]) => [berth.x + x, z]);
})();
export const saloonLamps = [];
for (const z of [-7.2, -5.05, -2.9, 0.3, 2.45, 4.6, 6.75]) {
    for (const side of [-1, 1]) saloonLamps.push([berth.x + side * 3.2, floor + 2.64, z]);
}
export function atomicFerry(k) {
    body(k);
    tail(k);
    // The cabin floor meets the boarding bridge flush at the door sill.
    const cabin = berth.cabinFloor;
    k.block(berth.x, floor - 0.085, cabin.z, cabin.width, 0.17, cabin.depth, 0xbb906b, cabin.radius, floorFinish.linoleum);
    // At either end of the saloon, enamel bulkheads screen the cockpit and rear machinery.
    for (const z of [-8.88, 8.65]) {
        k.put(
            section(
                [
                    [-3.52, 0],
                    [3.52, 0],
                    [3.51, 2.1],
                    [3.05, 2.67],
                    [2.24, 3.02],
                    [-2.24, 3.02],
                    [-3.05, 2.67],
                    [-3.51, 2.1],
                ],
                0.14,
            ),
            berth.x,
            floor,
            z,
            petrol,
        );
        k.block(berth.x, floor + 1.17, z, 1.46, 2.34, 0.19, p.brass, 0.07);
        k.block(berth.x, floor + 1.15, z, 1.31, 2.2, 0.22, p.gallery, 0.08);
        k.block(berth.x, floor + 1.62, z, 0.83, 0.65, 0.25, p.glazing, 0.08, { window: true });
    }
    // The flight deck sits under the wraparound bow windscreen.
    k.block(berth.x, floor + 0.31, -12.45, 5.35, 0.26, 6.4, petrol, 1.75, floorFinish.linoleum);
    k.block(berth.x, floor + 0.92, -14.25, 4.25, 0.58, 1.08, petrol, 0.42);
    for (const side of [-1, 1]) {
        k.block(berth.x + side * 1.03, floor + 1.14, -11.75, 0.89, 1.14, 0.35, 0xa9533e, 0.16, { pitch: -0.15 });
        for (const z of [-7.7, -5.5, -3.3, -1.1, 1.1, 3.3, 5.5, 7.7]) {
            if (side === 1 && z > -4 && z < 0.2) continue;
            const x = berth.x + side * 2.6;
            k.block(x, floor + 0.27, z, 1.05, 0.54, 0.55, p.brass, 0.12);
            k.block(x, floor + 0.58, z, 1.23, 0.24, 0.91, petrol, 0.18);
            k.block(x, floor + 0.97, z + 0.38, 1.22, 0.94, 0.21, 0xb95e47, 0.085, { pitch: -0.1 });
            k.block(x, floor + 1.38, z + 0.45, 0.83, 0.14, 0.22, p.cap, 0.055);
        }
    }
    for (const z of [-6, 5.55]) {
        // Splayed landing feet sit on the port-side edge, clear of the public nave.
        k.block(-8.95, 0.3, z, 1.6, 0.54, 2.05, p.stone, 0.48);
        k.rod([-8.95, 0.54, z], [-8.95, 4.36, z], 0.43, petrol);
        k.rod([-8.95, 4.36, z], [-6.35, 8.68, z], 0.32, p.metal, alloy);
    }
}
