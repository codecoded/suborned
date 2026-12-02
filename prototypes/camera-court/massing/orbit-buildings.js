import * as T from "three";
import { paint as p, cyl, hoop } from "./kit.js";
import { shell, rounded, oval, section } from "./sections.js";
import { lettering } from "./garden-forms.js";
import { rehearsalWing } from "./lyric-studios.js";
import { lyricEnvelope } from "./lyric-frontage.js";
import { cinema, post, postCounter, gardenVase, tubeLine } from "./orbit-plan.js";

const coral = 0xcf735a,
    amber = 0xffdc91,
    petrol = 0x315e65;
export function lyricCinema(k) {
    const [left, back, w, d] = cinema.rect,
        x = left + w / 2,
        z = back + d / 2;
    k.section("lyric");
    // The screen sits at the back. The two occupied floors step away from the bright street foyer.
    // The west bay is open at grade. Its bronze doors and the public counter are in the player kit.
    k.block(x+2.36, 3.32, z-1.45, 13.7, 6.64, 8.75, p.stone, .55);
    // Keep the plinth behind the inner flashing under the sloping marquee.
    // The projecting salon sill begins above the highest of the red roof sheets.
    for (const [y, height, width, depth, finish] of [
        [6.91,.76,13.40,7.96,p.stone],
        [7.355,.46,14.75,9.0,p.stone],
        [8.52,1.87,11.74,5.65,0x946e4a],
        [9.65,.39,14.97,9.20,p.cap],
        [10.47,1.26,12.43,7.6,p.stone],
        [11.22,.24,12.66,7.8,p.cap],
    ]) k.block(x+2.60,y,z-1.48,width,height,depth,finish,1.70);
    rehearsalWing(k);
    k.section("lyric");
    k.put(cyl(.28,.38,.60,16),gardenVase.x,1.02,gardenVase.z,p.gallery);
    k.put(cyl(.33,.17,.47,20),gardenVase.x,1.53,gardenVase.z,p.brass);
    k.put(cyl(.25,.25,.02,20),gardenVase.x,1.77,gardenVase.z,p.recess);
    k.section("lyric_fittings");
    // The exact frontage profile is shared with the Godot model and the offline pavement bake.
    lyricEnvelope(k,x,z);
    k.section("");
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
