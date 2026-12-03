import * as T from "three";
import { paint as p, cyl, hoop, sleeve, floorFinish } from "./kit.js";
import { shell, rounded, section } from "./sections.js";
import { paving, localKit, scaled, band, perimeterKerb, palm, lamp, shopFront } from "./quarter-kit.js";
import { tidal, pools, lidoGalleryPiers } from "./three-districts.js";

import { sunDeck, cabana, citrusCourt, bathGarden } from "./lido-fittings.js";

function coping(k, ring, cx, cz, wave = false) {
    k.put(band(ring, cx, cz, 1.093, 0.984), 0, 0.16, 0, p.cap, { ...floorFinish.coping, course: true });
    const border = band(ring, cx, cz, wave ? 1.216 : 1.14, 1.093);
    const uv = border.attributes.uv, pos = border.attributes.position;
    // Face the district entry across the pool deck. Keep the arclength seam on the east end.
    const distanceToEntry = i => Math.hypot(pos.getX(i)+tidal.origin[0]-tidal.entry.x,
        pos.getZ(i)+tidal.origin[1]-tidal.entry.z);
    let exit = 0;
    for (let i = 1; i < pos.count; i++) if (distanceToEntry(i) < distanceToEntry(exit)) exit = i;
    const origin = wave ? uv.getX(exit) : -240;
    for (let i = 0; i < uv.count; i++) uv.setXY(i, (uv.getX(i)-origin)*.76, 1-uv.getY(i));
    k.put(border, 0, 0.065, 0, 0x354e76, floorFinish.poolBorder);
    const p0 = scaled(ring, cx, cz, 0.985),
        wall = [];
    for (let i = 0; i < ring.length; i++) {
        const [a, b] = p0[i],
            [c, d] = p0[(i + 1) % ring.length];
        wall.push(a, 0.16, b, c, 0.16, d, a, -0.39, b, c, 0.16, d, c, -0.39, d, a, -0.39, b);
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(wall, 3));
    g.computeVertexNormals();
    k.put(g, 0, 0, 0, 0x315c8b, floorFinish.mosaic);
}
function hotel(k) {
    const rows = [
        [0, 38, 12],
        [10, 38, 12],
        [10, 34, 11.6],
        [23, 34, 11.6],
        [23, 28.4, 10.9, 1],
        [35, 28.4, 10.9, 1],
        [35, 23, 9.8, 3],
        [47, 23, 9.8, 3],
        [47, 16, 9.2, 5],
        [59, 16, 9.2, 5],
        [59, 10.4, 8, 6.2],
        [71, 10.4, 8, 6.2],
    ];
    k.put(shell(rounded, rows), 3, 0, -31.5, p.plaster, { tower: true, floors: true });
    for (const [y, w, d, dx = 0] of rows.filter((r, i) => i % 2)) {
        k.block(3 + dx, y - 0.52, -31.5, w + 1.05, 0.68, d + 1.05, p.cap, 2.9);
        k.block(3 + dx, y - 0.89, -31.5, w + 0.7, 0.17, d + 0.7, p.gallery, 2.8);
    }
    for (const [x, h] of [
        [8, 78.8],
        [10.5, 82],
        [13, 75.8],
    ]) {
        k.put(
            shell(rounded, [
                [0, 1.25, 3],
                [h * 0.73, 1.25, 2.65],
                [h, 1.1, 1.1],
            ]),
            x,
            0,
            -27.5,
            p.cap,
        );
        k.block(x, h * 0.49, -26.07, 0.28, h * 0.92, 0.16, p.brass);
    }
    shopFront(k, -2, -26.7, 24, 4.4, p.upper);
}
function diving(k) {
    // Two cast-concrete diving blades spring out of one plant-room wall. The tips hang over water.
    for (const [z, h, len] of [
        [-2, 6.4, 12.5],
        [3, 3.9, 9.6],
    ]) {
        const x = z < 0 ? -20.3 : -21.5;
        const blade = [
            [0, 0],
            [-0.84, 0.4],
            [-0.82, h * 0.47],
            [-0.3, h * 0.78],
            [1.0, h - 0.04],
            [3.2, h + 0.44],
            [len, h + 0.52],
            [len + 0.3, h + 0.28],
            [3.3, h + 0.01],
            [1.55, h - 0.45],
            [0.68, h * 0.65],
            [0.62, 0],
        ];
        k.put(section(blade, 1.45), x, 0, z, p.cap);
        k.block(x + len - 1.35, h + 0.54, z, 2.9, 0.075, 1.45, p.upper, 0.06);
        for (const y of [1.2, 2.1, 3.0]) k.block(x - 0.88, y, z, 0.16, 0.12, 1.04, p.brass);
    }
    k.block(-22, 2.7, -8, 3.9, 5.4, 6.8, p.stone, 1);
    k.block(-22, 4.2, -8, 4.08, .9, 6.94, 0x427239, 1);
    for(const z of [-9.6,-8,-6.4]) {
        k.put(cyl(.45,.45,.13,20).rotateZ(Math.PI/2),-19.97,2.65,z,p.brass);
        k.put(cyl(.36,.36,.14,20).rotateZ(Math.PI/2),-19.89,2.65,z,p.glazing,{window:true});
    }
    for (const x of lidoGalleryPiers)
        k.put(cyl(0.27, 0.52, 9.15, 12), x, 4.57, -18, p.cap);
    sunDeck(k);
    const hood=cyl(1, .96, .28, 36).scale(4.7,1,2.75);
    k.put(hood,-17.7,6.92,-2,p.cap);
    k.put(cyl(1, .98, .18,36).scale(4.55,1,2.64),-17.7,6.70,-2,0x427239);
    for (const x of [-19.8,-17.6,-15.4]) k.put(cyl(.23,.23,.06,14),x,6.59,-2,0xffdfa3,{opal:true});
}
function rotunda(k) {
    const x = 18,
        z = -9;
    k.put(sleeve(4.86, 3.65, 0.55, Math.PI * 2 - 1.1), x, 2.18, z, p.glazing, { glass: true });
    for (let i = 1; i <= 11; i++) {
        const a = 0.55 + ((i - 1) * (Math.PI * 2 - 1.1)) / 10;
        k.put(cyl(0.105, 0.14, 4.2, 8), x + 4.87 * Math.sin(a), 2.1, z + 4.87 * Math.cos(a), p.brass);
    }
    for (const y of [0.42, 4.05]) k.put(sleeve(4.9, 0.45, 0.55, Math.PI * 2 - 1.1), x, y, z, 0x427239);
    k.put(cyl(5.6, 5.15, 0.38, 36), x, 4.38, z, p.cap);
    k.put(cyl(4.25, 4.85, 0.57, 32), x, 4.83, z, 0x427239);
    k.put(cyl(2.95, 3.6, 0.52, 28), x, 5.34, z, p.glazing, { window: true });
    k.put(hoop(3.42, 0.1), x, 5.44, z, p.brass);
    // A real towel counter is visible through the curved glass from either landing.
    k.block(x, .58, z-2.35,5.65,1.12,1.05,0x976440,.35);
    k.block(x,1.17,z-2.35,5.83,.13,1.22,p.cap,.43);
    k.block(x,2.40,z-3.53,5.72,2.92,.23,0x754e35,.12);
    for(const y of [1.67,2.31,2.95]) {
        k.block(x,y,z-3.32,5.65,.10,.51,p.brass,.055);
        for(const col of [-2,-1,0,1,2])
            k.block(x+col*.98,y+.17,z-3.27,.78,.21,.36,col%2===0?p.cap:0xed752e,.07);
    }
}
export function lidoArchitecture(k0) {
    const k = localKit(k0, tidal);
    k.put(paving(tidal.outline, pools), 0, 0.035, 0, 0xe7d3b9, { pavers: true });
    perimeterKerb(k,tidal.outline,.035);
    coping(k, pools[0], -5, -1);
    coping(k, pools[1], 8, 15.2, true);
    hotel(k);
    diving(k);
    rotunda(k);
    for (const z of [13, 17, 21]) {
        k.block(-21.45, 1.15, z, 3.05, 2.3, 2.75, 0xde9b7c, 0.39);
        k.block(-19.94, 1.02, z, 0.11, 1.76, 1.65, p.recess);
        k.block(-21.15, 2.36, z, 4.15, 0.25, 3.38, p.cap, 0.65);
        cabana(k,z);
    }
    citrusCourt(k);
    bathGarden(k);
    for (const [x, z, h] of [
        [28, 14, 7.2],
        [28, -3, 6],
        [-23, -15, 6.4],
    ])
        palm(k, x, z, h, x);
    for (const [x, z] of [
        [-13, 28],
        [17, 24],
        [27, 6],
        [-18, 10],
    ])
        lamp(k, x, z, 3.4);
}
