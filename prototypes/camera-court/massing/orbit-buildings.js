import * as T from "three";
import { paint as p, cyl, hoop } from "./kit.js";
import { shell, rounded, oval, section } from "./sections.js";
import { sheet, lettering } from "./garden-forms.js";
import { cinema, post, postCounter, ticketBooth, gardenVase, tubeLine } from "./orbit-plan.js";

const coral = 0xcf735a,
    amber = 0xffdc91,
    petrol = 0x315e65;
function wing(k, side) {
    const x = 41.5,
        z = -26.3;
    const point = (t, v) => {
        const breadth = 0.35 + 3.17 * Math.sin(Math.PI * t) ** 0.64;
        return [
            side * (0.15 + 10.8 * t),
            1.62 + 7.48 * Math.sqrt(t) + 1.2 * t * (1 - v * v),
            -0.42 + (side > 0 ? 7.35 : 1.1) * t + v * breadth,
        ];
    };
    const face = (u, v) => point(u, v * 2 - 1);
    const top = (u, v) => {
        const q = face(u, v);
        q[1] += 0.42;
        return q;
    };
    k.put(sheet(22, 6, top, side > 0), x, 0, z, p.cap);
    k.put(sheet(22, 6, face, side < 0), x, 0, z, coral);
    for (const end of [0, 1]) {
        k.put(
            sheet(
                1,
                1,
                (u, v) => {
                    const q = point(end, u * 2 - 1);
                    q[1] += 0.42 * v;
                    return q;
                },
                side > 0 === Boolean(end),
            ),
            x,
            0,
            z,
            p.plaster,
        );
    }
    for (const border of [-1, 1]) {
        let previous = point(0, border);
        for (let i = 1; i <= 22; i++) {
            const q = point(i / 22, border);
            k.rod(
                [x + previous[0], previous[1] + 0.18, z + previous[2]],
                [x + q[0], q[1] + 0.18, z + q[2]],
                0.235,
                p.plaster,
            );
            previous = q;
        }
    }
    for (const t of [0.38, 0.66, 0.87]) {
        const q = point(t, 0);
        k.put(cyl(0.26, 0.23, 0.1, 16), x + q[0], q[1] - 0.02, z + q[2], amber);
    }
}
export function lyricCinema(k) {
    const [left, back, w, d] = cinema.rect,
        x = left + w / 2,
        z = back + d / 2;
    // The auditorium is deep at the screen end; the wrap of foyer glass is only one storey.
    k.put(
        shell(rounded, [
            [0, w, d],
            [4.25, w, d],
            [4.5, w - 0.65, d - 0.35],
            [10.7, w - 0.65, d - 0.35],
            [12.1, w - 2.4, d - 1.9],
        ]),
        x,
        0,
        z,
        p.stone,
    );
    for (const [y, width, depth, colour] of [
        [3.7, w + 0.18, d + 0.1, p.gallery],
        [4.25, w + 0.55, d + 0.65, p.cap],
        [10.6, w, d, p.gallery],
        [12.0, w - 1.7, d - 1.1, p.cap],
    ])
        k.block(x, y, z, width, 0.33, depth, colour, 2.5);
    for (const side of [-1, 1]) {
        k.block(x + side * 6.15, 2.75, -30.12, 5.45, 2.7, 0.25, p.glazing, 0.1, { window: true });
        for (const off of [-1.74, 0, 1.74]) k.block(x + side * 6.15 + off, 2.8, -29.95, 0.12, 2.75, 0.15, p.brass);
    }
    for (let i = 0; i < 3; i++) {
        const px = 45.75 + i * 1.22;
        k.block(px, 2.49, -30.05, 1.13, 3.43, 0.34, p.recess, 0.08);
        k.block(px, 2.84, -29.85, 0.93, 2.05, 0.12, p.glazing, 0.02, { window: true });
        k.block(px - 0.16, 2.03, -29.76, 0.075, 0.54, 0.07, p.brass);
    }
    const [a, b, bw, bd] = ticketBooth.rect,
        bx = a + bw / 2,
        bz = b + bd / 2;
    k.block(bx, 1.41, bz, bw, 1.36, bd, petrol, 0.5);
    k.block(bx, 2.63, bz, bw - 0.23, 1.1, bd - 0.23, p.glazing, 0.36, { window: true });
    k.block(bx, 2.04, bz, bw + 0.24, 0.14, bd + 0.32, p.brass, 0.55);
    k.block(bx, 3.39, bz, bw + 0.44, 0.27, bd + 0.38, p.cap, 0.55);
    // A backlit double-sided blade rises through the roof, visible from the railway.
    k.block(36.1, 15.8, -30.2, 1.48, 30.8, 3.72, p.cap, 0.55);
    k.put(
        section(
            [
                [-0.74, 0],
                [0.74, 0],
                [0.7, 2.4],
                [0.35, 3.0],
                [-0.3, 2.8],
                [-0.7, 2.1],
            ],
            3.45,
        ),
        36.1,
        30.05,
        -30.2,
        p.cap,
    );
    for (const side of [-1, 1]) {
        k.block(36.1 + side * 0.75, 19.4, -30.2, 0.16, 22.35, 2.67, petrol, 0.05);
        lettering(k, "LYRIC", 36.1 + side * 0.84, 26.2, -30.2, 2.26, amber, (side * Math.PI) / 2, true);
    }
    k.block(36.1, 18.5, -28.33, 0.3, 27.5, 0.15, amber, 0.08);
    k.put(cyl(0.23, 0.59, 2.42, 16), 41.5, 1.92, -26.3, p.cap);
    wing(k, -1);
    wing(k, 1);
    k.put(cyl(0.28, 0.38, 0.6, 16), gardenVase.x, 1.02, gardenVase.z, p.gallery);
    k.put(cyl(0.33, 0.17, 0.47, 20), gardenVase.x, 1.53, gardenVase.z, p.brass);
    k.put(cyl(0.25, 0.25, 0.02, 20), gardenVase.x, 1.77, gardenVase.z, p.recess);
    // Two enamel programme cases sit against the auditorium wall, off the stairs.
    for (const px of [32.55, 42.55]) {
        k.block(px, 2.68, -30.02, 1.56, 2.54, 0.28, p.brass, 0.095);
        k.block(px, 2.68, -29.85, 1.37, 2.34, 0.085, petrol, 0.05);
        k.put(new T.TorusGeometry(0.47, 0.051, 5, 24), px, 2.75, -29.78, amber, { roll: -0.45 });
        k.put(cyl(0.24, 0.24, 0.055, 20).rotateX(Math.PI / 2), px + 0.14, 2.95, -29.76, coral);
    }
}

export function pneumaticPost(k) {
    const [l, b, w, d] = post.rect,
        x = l + w / 2,
        z = b + d / 2;
    k.put(
        shell(rounded, [
            [0, w, d],
            [4.8, w, d],
            [5, w + 0.6, d + 0.65],
            [7.15, w + 0.45, d + 0.5],
            [7.6, w - 0.7, d - 0.36],
        ]),
        x,
        0,
        z,
        p.plaster,
    );
    k.block(x, 5.65, z, w + 0.12, 1.45, d + 0.3, p.glazing, 1.8, { window: true });
    k.block(x, 6.65, z, w + 0.6, 0.37, d + 0.65, p.gallery, 1.8);
    k.block(x, 7.56, z, w, 0.23, d, p.cap, 1.75);
    const pipes = [
        [34.0, 1.1, 43, 1.4],
        [36.1, 2.42, 69, 1.84],
        [38.6, 1.55, 56.8, 1.58],
        [40.48, 2.63, 36, 1.05],
        [32.74, 2.52, 31.4, 1.0],
    ];
    for (const [px, pz, h, r] of pipes) {
        k.put(cyl(r, r * 1.1, h, 24), px, h / 2, pz, p.cap);
        k.put(cyl(r * 0.69, r * 0.77, h * 0.84, 20), px, h * 0.46, pz - r * 0.5, petrol, { window: true });
        k.put(cyl(r * 1.14, r * 1.08, 0.51, 24), px, h - 0.02, pz, p.brass);
        k.put(cyl(r * 0.92, r * 1.11, 0.54, 24), px, h + 0.43, pz, p.cap);
        for (const y of [h * 0.23, h * 0.61]) k.put(hoop(r * (1.1 - (0.1 * y) / h), 0.085, 24), px, y, pz, p.brass);
    }
    k.put(cyl(0.1, 0.3, 2.45, 16), 36.1, 70.55, 2.42, p.brass);
    k.put(new T.SphereGeometry(0.68, 18, 12), 36.1, 71.95, 2.42, p.metal);
    const [cl, cb, cw, cd] = postCounter.rect,
        cx = cl + cw / 2,
        cz = cb + cd / 2;
    k.block(cx, 0.54, cz, cw, 1.04, cd, petrol, 0.3);
    k.block(cx, 1.1, cz, cw + 0.17, 0.17, cd + 0.18, p.brass, 0.3);
    for (const end of [cl + 0.12, cl + cw - 0.12]) {
        k.block(end, 0.52, -2.33, 0.24, 1.04, 2.22, petrol, 0.09);
        k.block(end, 1.08, -2.33, 0.32, 0.12, 2.24, p.brass, 0.09);
    }
    k.block(cx, 2.93, -1.52, cw + 0.5, 3.23, 0.2, p.recess, 0.17);
    for (let i = 0; i < 9; i++)
        for (let j = 0; j < 3; j++)
            k.block(cx - 3.93 + i * 0.98, 1.9 + j * 0.64, -1.65, 0.82, 0.46, 0.13, j === 1 ? p.dining : p.stone, 0.055);
    for (const side of [-1, 1]) {
        k.put(cyl(0.21, 0.3, 4.75, 16), cx + side * 5.07, 2.38, -4.05, p.plaster);
        k.block(cx + side * 5.07, 4.45, -3.18, 0.85, 0.36, 2.2, p.cap, 0.22);
    }
    k.block(cx, 4.99, -2.82, 11.65, 0.55, 4.54, p.cap, 1.25);
    k.block(cx, 5.3, -2.62, 11.43, 0.19, 4.5, p.gallery, 1.2);
    lettering(k, "POST", cx, 4.81, -5.1, 0.34, petrol, Math.PI);
    for (let i = 0; i < 5; i++) {
        const xx = 45.2 + i * 1.85;
        k.block(xx, 0.63, -3.79, 1.48, 0.64, 0.09, 0x447770, 0.095);
        k.block(xx, 1.21, -3.46, 1.22, 0.07, 0.31, p.cap, 0.035);
        k.block(xx, 3.05, -1.78, 0.64, 0.065, 0.14, p.brass);
    }
    for (const px of [44.45, 48.95, 53.52]) {
        k.put(cyl(0.44, 0.52, 0.18, 18), px, 4.6, -3.45, p.brass);
        k.put(cyl(0.4, 0.34, 0.12, 18), px, 4.48, -3.45, amber);
    }
    // The bridge enters a sorting gallery carried by the ribs of the public counter below.
    for (const xx of [41.45, 54.8])
        for (const zz of [-0.18, 3.7]) {
            k.put(cyl(0.29, 0.52, 16.0, 14), xx, 15.52, zz, p.plaster);
            k.rod([xx, 20.0, zz], [xx + (xx < 45 ? 1.65 : -1.65), 23.5, zz], 0.24, p.cap);
            k.put(cyl(0.16, 0.22, 3.45, 12), xx, 25.7, zz, p.plaster);
        }
    k.put(
        shell(oval, [
            [0, 14.5, 4.9],
            [0.21, 15.1, 5.2],
            [0.56, 14.95, 5.12],
            [0.83, 13.55, 4.1],
        ]),
        48.05,
        27.44,
        1.84,
        p.cap,
    );
    k.block(48.05, 27.86, 1.84, 14.5, 0.18, 5.04, p.gallery, 2.0);
    k.block(48.0, 24.88, 3.27, 8.75, 1.72, 0.75, petrol, 0.19);
    for (const xx of [44.7, 46.35, 48.0, 49.65, 51.3]) {
        k.block(xx, 25.08, 2.86, 1.18, 0.59, 0.12, p.brass, 0.12);
        k.block(xx, 25.15, 2.78, 0.73, 0.13, 0.08, p.recess);
    }
    // Glass inspection runs wrap the visible capsule from one counter hatch to the other.
    for (let i = 1; i < tubeLine.length; i++) {
        const a = tubeLine[i - 1],
            b = tubeLine[i];
        const from = new T.Vector3(...a),
            axis = new T.Vector3(...b).sub(from),
            length = axis.length();
        const glass = cyl(0.246, 0.246, length, 14);
        glass.applyQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), axis.normalize()));
        const centre = from.lerp(new T.Vector3(...b), 0.5);
        k.put(glass, centre.x, centre.y, centre.z, p.water, { glass: true });
        for (const dz of [-0.2, 0.2]) k.rod([a[0], a[1], a[2] + dz], [b[0], b[1], b[2] + dz], 0.058, p.metal);
        for (const t of [0.12, 0.5, 0.88]) {
            const mid = a.map((n, j) => n + (b[j] - n) * t);
            const g = hoop(0.226, 0.045, 16);
            g.applyQuaternion(
                new T.Quaternion().setFromUnitVectors(
                    new T.Vector3(0, 1, 0),
                    new T.Vector3(...b).sub(new T.Vector3(...a)).normalize(),
                ),
            );
            k.put(g, ...mid, p.brass);
        }
    }
}
