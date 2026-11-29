import * as T from "three";
import { roundBlock, paint as p } from "./kit.js";
import { carriagePitch, railPose, platformHeight as floor } from "./skytrain-route.js";

// A cab takes its shape from transverse sections, with a raked windscreen and a low headlamp nose.
function cabLoft(rings) {
    const vertices = [],
        indices = [];
    for (const [z, w, low, high] of rings) {
        const h = high - low;
        for (const [x, t] of [
            [-0.8, 0],
            [0.8, 0],
            [1, 0.23],
            [0.94, 0.73],
            [0.72, 1],
            [-0.72, 1],
            [-0.94, 0.73],
            [-1, 0.23],
        ])
            vertices.push(x * w, low + h * t, z);
    }
    for (let j = 0; j < rings.length - 1; j++)
        for (let i = 0; i < 8; i++) {
            const a = 8 * j + i,
                b = j * 8 + ((i + 1) % 8);
            indices.push(a, b, b + 8, a, b + 8, a + 8);
        }
    const end = (rings.length - 1) * 8;
    for (let i = 1; i < 7; i++) indices.push(0, i + 1, i, end, end + i, end + i + 1);
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
    g.setIndex(indices);
    g.computeVertexNormals();
    return g;
}
function doorParts(x, z) {
    return [
        [roundBlock(0.14, 2.05, 0.78, 0.04), x, 1.21, z, p.cap],
        [roundBlock(0.16, 0.99, 0.64, 0.045), x, 1.62, z, 0x365d68],
        [roundBlock(0.17, 0.2, 0.76, 0.025), x, 0.49, z, 0xe39478],
    ];
}
export function skytrainCars(trains, { pool, place, mat, coloured }) {
    const body = [
        [roundBlock(2.86, 0.42, 7.15, 0.43), 0, -0.09, 0, p.metal],
        [roundBlock(3.04, 0.32, 7.12, 0.45), 0, 0.15, 0, 0xe39478],
        [roundBlock(2.86, 0.25, 7.05, 0.4), 0, 2.24, 0, p.cap],
        [
            cabLoft([
                [-3.49, 1.28, 2.21, 2.42],
                [-3.01, 1.48, 2.2, 2.62],
                [-2.63, 1.5, 2.2, 2.72],
                [2.63, 1.5, 2.2, 2.72],
                [3.01, 1.48, 2.2, 2.62],
                [3.49, 1.28, 2.21, 2.42],
            ]),
            0,
            0,
            0,
            p.metal,
        ],
        [roundBlock(0.54, 0.09, 4.88, 0.22), 0, 2.74, -0.08, p.cap],
        [roundBlock(2.25, 1.82, 0.16, 0.06), 0, 1.19, -3.41, p.recess],
        [roundBlock(2.25, 1.82, 0.16, 0.06), 0, 1.19, 3.41, p.recess],
    ];
    for (const side of [-1, 1]) {
        for (const z of [-2.12, 2.12]) {
            body.push(
                [roundBlock(0.22, 0.68, 2.67, 0.08), side * 1.41, 0.65, z, p.cap],
                [roundBlock(0.2, 0.22, 2.67, 0.05), side * 1.48, 0.47, z, 0xe39478],
                [roundBlock(0.11, 1.17, 2.61, 0.04), side * 1.42, 1.57, z, 0x365d68],
                [roundBlock(0.14, 0.068, 2.66, 0.03), side * 1.48, 1.01, z, p.brass],
                ...[-0.52, 0.52].map((off) => [roundBlock(0.12, 1.21, 0.065), side * 1.49, 1.58, z + off, p.metal]),
            );
        }
        if (side === 1) for (const offset of [-0.4, 0.4]) body.push(...doorParts(1.46, offset));
    }
    const car = pool(coloured(body), mat, trains.length * 3);
    const nose = pool(
        coloured([
            [
                cabLoft([
                    [3.32, 1.42, -0.12, 1.35],
                    [3.92, 1.31, 0.04, 1.23],
                    [4.62, 0.86, 0.18, 0.97],
                    [4.85, 0.49, 0.35, 0.82],
                ]),
                0,
                0,
                0,
                p.cap,
            ],
            [
                cabLoft([
                    [3.34, 1.45, 0.18, 0.54],
                    [4.03, 1.32, 0.24, 0.57],
                    [4.64, 0.87, 0.39, 0.58],
                    [4.85, 0.48, 0.46, 0.57],
                ]),
                0,
                0,
                0,
                0xe39478,
            ],
            [
                cabLoft([
                    [3.32, 1.32, 1.03, 2.41],
                    [3.7, 1.25, 1.04, 2.29],
                    [4.27, 0.92, 1.0, 1.48],
                    [4.46, 0.62, 0.97, 1.08],
                ]),
                0,
                0,
                0,
                0x365d68,
            ],
            [
                cabLoft([
                    [3.31, 1.32, 2.31, 2.51],
                    [3.62, 1.2, 2.26, 2.43],
                    [3.84, 1.08, 2.08, 2.19],
                ]),
                0,
                0,
                0,
                p.metal,
            ],
            ...[-1, 1].map((s) => [
                new T.SphereGeometry(0.16, 10, 6).scale(1, 0.85, 0.62),
                s * 0.35,
                0.67,
                4.86,
                0xffe7a4,
            ]),
        ]),
        mat,
        trains.length * 2,
    );
    const door = pool(coloured(doorParts(0, 0)), mat, trains.length * 6);
    const joint = pool(
        coloured([
            [roundBlock(2.08, 1.91, 1.19, 0.27), 0, 1.14, 0, p.recess],
            [roundBlock(2.15, 1.99, 0.14, 0.05), 0, 1.14, 0, p.metal],
        ]),
        mat,
        trains.length * 2,
    );
    const poses = [{}, {}, {}];
    return function update() {
        trains.forEach((t, i) => {
            for (let j = 0; j < 3; j++) {
                const q = railPose(t.distance + (1 - j) * carriagePitch, poses[j]);
                place(car, i * 3 + j, q.x, floor, q.z, q.heading);
                for (const [n, s] of [-1, 1].entries()) {
                    const along = s * (0.4 + t.door * 0.81);
                    place(
                        door,
                        (i * 3 + j) * 2 + n,
                        q.x + q.dx * along - q.dz * 1.54,
                        floor,
                        q.z + q.dz * along + q.dx * 1.54,
                        q.heading,
                    );
                }
                if (j !== 1)
                    place(nose, i * 2 + (j === 2 ? 1 : 0), q.x, floor, q.z, q.heading + (j === 2 ? Math.PI : 0));
                if (j) {
                    const a = poses[j - 1];
                    place(
                        joint,
                        i * 2 + j - 1,
                        (a.x + q.x) / 2,
                        floor,
                        (a.z + q.z) / 2,
                        Math.atan2(a.x - q.x, a.z - q.z),
                    );
                }
            }
        });
        for (const m of [car, door, nose, joint]) m.instanceMatrix.needsUpdate = true;
    };
}
