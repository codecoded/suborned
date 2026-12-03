import { fitting } from "./public-lights.js";
import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { oval, rounded, shell } from "./sections.js";
// The curved frontage embraces the forecourt on its south side. Above it,
// travellers can see both viaducts converge, with the Crown Avenue arch beyond.
export const crownArcOrigin = [-269,-175];
export function crownSquare(k) {
    const [cx,cz] = crownArcOrigin;
    const angle = (i) => ((i * 8 - 8) * Math.PI) / 180;
    const point = (r, a, y) => [cx + r * Math.cos(a), y, cz + r * Math.sin(a)];
    const a0 = angle(1),
        a1 = angle(23);
    function band(inner, outer, low, high, color, finish = { viaduct: true }) {
        const pos = [],
            emit = (...points) => {
                for (const [x, y, z] of points) pos.push(x - cx, y, z - cz);
            };
        for (let j = 0; j < 28; j++) {
            const a = a0 + ((a1 - a0) * j) / 28,
                b = a0 + ((a1 - a0) * (j + 1)) / 28;
            for (const [r, y, t, v] of [
                [inner, low, inner, high],
                [inner, high, outer, high],
                [outer, high, outer, low],
                [outer, low, inner, low],
            ]) {
                const A = point(r, a, y),
                    B = point(r, b, y),
                    C = point(t, b, v),
                    D = point(t, a, v);
                emit(A, B, C);
                emit(A, C, D);
            }
        }
        const g = new T.BufferGeometry();
        g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
        g.computeVertexNormals();
        k.put(g, cx, 0, cz, color, finish);
    }
    band(27.1, 42, -0.32, 0.02, p.paving, { pavers: true });
    band(31.4, 40.6, 4.6, 5.5, p.cap);
    band(31.15, 40.85, 5.12, 5.39, p.gallery);
    band(33.2, 40.1, 5.5, 8.95, p.glazing, { arcade: true });
    band(32.6, 40.6, 8.77, 9.17, p.cap);
    band(33.05, 40.3, 9.17, 9.49, p.upper);
    for (let i = 1; i <= 23; i++) {
        const a = angle(i),
            [x, , z] = point(32.6, a, 0);
        k.put(cyl(0.25, 0.49, 4.65, 10), x, 2.325, z, p.plaster);
        k.put(cyl(0.64, 0.29, 0.54, 10), x, 4.48, z, p.stone);
        const [u, , v] = point(33.2, a, 0);
        k.block(u, 7.18, v, 0.33, 3.35, 0.33, p.cap);
        if (i % 3 === 1) {
            const [u, , v] = point(28.7, a, 0);
            k.put(cyl(0.08, 0.17, 2.25, 8), u, 1.12, v, p.gallery);
            fitting(k, "street", u, 2.25, v, .39);
        }
    }
    // Clock drum and fluted fins make the public timepiece readable from the high platform.
    const x = -282,
        z = -153;
    k.put(cyl(2.85, 3.45, 0.55, 32), x, 0.275, z, p.cap);
    k.put(cyl(0.76, 1.62, 11.4, 16), x, 6.22, z, p.plaster);
    for (const a of [0, Math.PI * 0.5, Math.PI, Math.PI * 1.5])
        k.block(x + Math.sin(a) * 0.86, 6.2, z + Math.cos(a) * 0.86, 0.31, 10.6, 0.65, p.gallery, 0.12, { yaw: a });
    k.put(
        shell(oval, [
            [0, 3.1, 2.3],
            [0.37, 4.5, 3.4],
            [3.7, 4.5, 3.4],
            [4.02, 3.8, 2.75],
        ]),
        x,
        11.5,
        z,
        p.stone,
    );
    for (const side of [-1, 1]) {
        const face = z + side * 1.68;
        k.put(cyl(1.35, 1.35, 0.15, 28), x, 13.55, face, p.brass, { pitch: Math.PI / 2 });
        k.put(cyl(1.18, 1.18, 0.16, 28), x, 13.55, face + side * 0.1, p.cap, { pitch: Math.PI / 2 });
        k.rod([x, 13.55, face + side * 0.22], [x + 0.69, 13.88, face + side * 0.22], 0.069, p.recess);
        k.rod([x, 13.55, face + side * 0.22], [x - 0.24, 14.42, face + side * 0.22], 0.065, p.recess);
    }
    k.put(cyl(0.075, 0.22, 3.7, 12), x, 17.21, z, p.brass);
    // Two flanking corner buildings close the sightline before the wider city takes over.
    for (const [x, z, w, d, h] of [
        [-263, -222, 33, 17, 18],
        [-321, -134, 25, 20, 16],
    ]) {
        k.put(
            shell(rounded, [
                [0, w, d],
                [3.7, w, d],
                [4.3, w - 1, d - 0.6],
                [h, w - 2, d - 1],
            ]),
            x,
            0,
            z,
            p.plaster,
            { tower: true, floors: true },
        );
        for (const y of [4.05, h - 0.45, h + 0.22])
            k.block(x, y, z, w + 0.48, 0.34, d + 0.64, y > h ? p.gallery : p.cap, 4);
        k.put(
            shell(oval, [
                [0, w * 0.65, d * 0.59],
                [1.75, w * 0.61, d * 0.54],
                [2.3, w * 0.48, d * 0.43],
            ]),
            x,
            h + 0.25,
            z,
            p.glazing,
        );
    }
}
