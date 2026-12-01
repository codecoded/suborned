// Opaque, sector-batched fittings. The central walking strip and both stair landings
// stay clear; all ground-level pieces use existing cabana or tree footprints.
import * as T from "three";
import { cyl, paint as p } from "./kit.js";

import { lidoChairs, lidoPlanting } from "./three-districts.js";
import { canvasIvory, citrusLeafTints, finish } from "./architectural-finishes.js";

const leaf = 0x427239,
    canvas = 0xed752e,
    hem = 0xffad60;
function fabric(k, x, z, width, depth, high, low) {
    // A tensioned saddle has opposite high corners and inward-curving hems.
    // Each face has a reverse side so the same sails work from the upper walk and below.
    const cuts = [0, 0.025, 0.25, 0.5, 0.75, 0.975, 1];
    function sample(u, v) {
        const bowX = 0.055 * Math.sin(v * Math.PI) * (1 - 2 * u);
        const bowZ = 0.055 * Math.sin(u * Math.PI) * (1 - 2 * v);
        return [
            (u + bowX) * width,
            low + (high - low) * (u * v + (1 - u) * (1 - v)) - 0.27 * Math.sin(u * Math.PI) * Math.sin(v * Math.PI),
            (v + bowZ) * depth,
        ];
    }
    // Lay out the woven yardage in surface metres along each row and column.
    // The shared coordinates carry continuously over the saddle to the reverse side.
    const knots = cuts.map(u => cuts.map(v => ({ p:sample(u,v), uv:[0,0] })));
    const distance = (a,b) => Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2]);
    for (let i=0;i<cuts.length;i++) for (let j=0;j<cuts.length;j++) {
        const knot=knots[i][j];
        if(i) knot.uv[0]=knots[i-1][j].uv[0]+distance(knot.p,knots[i-1][j].p);
        if(j) knot.uv[1]=knots[i][j-1].uv[1]+distance(knot.p,knots[i][j-1].p);
    }
    const groups = [[], []], patterns=[[],[]];
    for (let i = 1; i < cuts.length; i++)
        for (let j = 1; j < cuts.length; j++) {
            const a=knots[i-1][j-1], b=knots[i][j-1];
            const c=knots[i][j], d=knots[i-1][j];
            const border = i === 1 || j === 1 || i === cuts.length - 1 || j === cuts.length - 1;
            for(const knot of [a,d,b,b,d,c,a,b,d,b,c,d]) {
                groups[Number(border)].push(...knot.p);
                patterns[Number(border)].push(...knot.uv);
            }
        }
    groups.forEach((vertices, i) => {
        const mesh = new T.BufferGeometry();
        mesh.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
        mesh.setAttribute("uv", new T.Float32BufferAttribute(patterns[i], 2));
        mesh.computeVertexNormals();
        k.put(mesh, x, 0, z, i ? hem : canvas, { surface: finish.canvas, surfaceUV:true });
    });
}

export function sunDeck(k) {
    const posts = [-17, -7, 3, 13, 23];
    for (const [i, x] of posts.entries()) {
        for (const [side, z] of [-20.4, -16.5].entries()) {
            const high = (i + side) % 2 === 0,
                top = high ? 15.05 : 12.65;
            k.put(cyl(0.085, 0.115, top - 9.43, 10), x, (top + 9.43) / 2, z, p.metal);
            k.put(cyl(0.14, 0.14, 0.12, 10), x, top, z, p.brass);
        }
        if (i < posts.length - 1)
            fabric(k, x, -20.4, 10, 3.9, i % 2 === 0 ? 15.05 : 12.65, i % 2 === 0 ? 12.65 : 15.05);
    }
    k.block(4.0, 9.06, -16.08, 42.4, 0.55, 0.28, leaf, 0.12);
    k.block(4.0, 9.36, -16.04, 42.5, 0.09, 0.36, p.brass, 0.13);
}

export function cabana(k, z) {
    // Striped slung canvas and its frame sit on the cabin's built-in bathing bench.
    k.block(-19.59, 0.49, z, 1.15, 0.16, 1.88, p.cap, 0.12);
    for (let i = 0; i < 7; i++) {
        k.block(-19.54, 0.6, z + (i - 3) * 0.24, 1.12, 0.055, 0.242, i % 2 ? canvas : canvasIvory, 0.02, {surface:finish.canvas});
        k.block(-19.94, 0.94, z + (i - 3) * 0.24, 0.12, 0.72, 0.242, i % 2 ? canvas : canvasIvory, 0.02, { roll: 0.22, surface:finish.canvas });
    }
    k.block(-20.96, 2.45, z, 4.32, 0.13, 3.43, leaf, 0.52);
    for (let i = 0; i < 9; i++)
        k.block(-19.03, 2.49, z + (i - 4) * 0.34, 0.78, 0.09, 0.34, i % 2 ? canvasIvory : canvas, 0.025, { roll: -0.1, surface:finish.canvas });
}

function citrus(k, x, z, phase) {
    k.rod([x, 0, z], [x + 0.16, 3.05, z], 0.14, 0x76604b);
    const greens = citrusLeafTints;
    for (let i = 0; i < 9; i++) {
        const a = phase + i * 2.4,
            reach = i > 5 ? 0.78 : 1.52;
        const bx = x + Math.cos(a) * reach,
            bz = z + Math.sin(a) * reach,
            by = 3.1 + (i % 3) * 0.41 + (i > 5 ? 0.48 : 0);
        k.rod([x + 0.1, 2.15 + 0.13 * (i % 4), z], [bx, by + 0.18, bz], 0.065, 0x86704f);
        const cluster = new T.IcosahedronGeometry(1, 1);
        const points = cluster.attributes.position;
        for (let v = 0; v < points.count; v++) {
            const px = points.getX(v),
                py = points.getY(v),
                pz = points.getZ(v);
            const r = 1 + 0.17 * Math.sin(4.7 * px + 2 * py + a) * Math.cos(3.9 * pz - py);
            points.setXYZ(v, px * r, py * r, pz * r);
        }
        cluster.scale(1.42, 0.87, 1.05).rotateY(a);
        k.put(cluster, bx, by + 0.51, bz, greens[i % 5], {surface:finish.foliage});
        // Folded blades break up the crown's outline without alpha cards or overdraw.
        const vertices = [];
        for (let f = 0; f < 16; f++) {
            const t = a + f * 2.399,
                dx = Math.cos(t),
                dz = Math.sin(t),
                y = 0.46 + 0.22 * Math.sin(f * 1.77);
            const ox = dx * 0.89,
                oz = dz * 0.74;
            const base = [ox, y, oz],
                tip = [ox + 0.49 * dx, y - 0.14, oz + 0.49 * dz];
            const mid = [ox + 0.24 * dx, y + 0.08, oz + 0.24 * dz];
            const l = [mid[0] - 0.13 * dz, y, mid[2] + 0.13 * dx],
                r = [mid[0] + 0.13 * dz, y, mid[2] - 0.13 * dx];
            vertices.push(...base, ...mid, ...l, ...l, ...mid, ...tip, ...base, ...r, ...mid, ...mid, ...r, ...tip);
            if (f % 5 === 0) k.put(new T.IcosahedronGeometry(0.115, 0), bx + ox, by + 0.13, bz + oz, 0xf19128);
        }
        const leaves = new T.BufferGeometry();
        leaves.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
        leaves.computeVertexNormals();
        k.put(leaves, bx, by, bz, greens[(i + 2) % 5], {surface:finish.foliage});
    }
}
export function citrusCourt(k) {
    citrus(k, -22, 24, 0.25);
    citrus(k, 21, 24, 2.4);
    citrus(k, 30, -20, 1.1);
}

function arcade(k, left, right) {
    const span = right - left,
        y = 9.04;
    const face = new T.Shape();
    face.moveTo(0, y);
    face.lineTo(span, y);
    face.lineTo(span, 4.7);
    face.bezierCurveTo(span - 0.42, 8.1, span - 3.3, 8.3, span / 2, 8.3);
    face.bezierCurveTo(3.3, 8.3, 0.42, 8.1, 0, 4.7);
    face.closePath();
    const arch = new T.ExtrudeGeometry(face, { depth: 1, bevelEnabled: false, curveSegments: 12 });
    k.put(arch, left, 0, -18.55, p.cap);
    // A green ceramic lining turns continuously across the underside of the two bays.
    const strip = new T.Shape();
    strip.moveTo(0, 4.58);
    strip.bezierCurveTo(0.44, 8.0, 3.3, 8.18, span / 2, 8.18);
    strip.bezierCurveTo(span - 3.3, 8.18, span - 0.44, 8.0, span, 4.58);
    strip.lineTo(span, 4.73);
    strip.bezierCurveTo(span - 0.41, 8.15, span - 3.3, 8.34, span / 2, 8.34);
    strip.bezierCurveTo(3.3, 8.34, 0.41, 8.15, 0, 4.73);
    strip.closePath();
    k.put(new T.ExtrudeGeometry(strip, { depth: 1.07, bevelEnabled: false, curveSegments: 12 }), left, 0, -18.59, leaf);
}
function chair(k, x, z, sign) {
    for (const side of [-0.34, 0.34]) {
        k.rod([x - 0.84, 0.12, z + side], [x + 0.65, 0.12, z + side], 0.045, p.metal);
        k.rod([x - 0.73, 0.12, z + side], [x - 0.59, 0.53, z + side], 0.042, p.metal);
        k.rod([x + 0.58, 0.12, z + side], [x + 0.47, 0.53, z + side], 0.042, p.metal);
    }
    for (let i = -2; i <= 2; i++) {
        const col = i % 2 === 0 ? canvas : p.cap,
            off = z + i * 0.15;
        k.block(x + sign * 0.23, 0.55, off, 1.28, 0.085, 0.15, col, 0.025);
        k.block(x - sign * 0.64, 0.82, off, 0.81, 0.09, 0.15, col, 0.025, { roll: -sign * 0.74 });
    }
}
export function bathGarden(k) {
    arcade(k, -17, 3);
    arcade(k, 3, 24);
    for (const [x, z] of lidoChairs) chair(k, x, z, x < 0 ? 1 : -1);
    for (const x of lidoPlanting.gallery) {
        k.block(x, 9.79, -20.58, 4.5, 0.69, 0.95, p.cap, 0.4);
        k.block(x, 10.1, -20.58, 4.3, 0.08, 0.83, 0x634e36, 0.38);
    }
    for (const [x, w] of lidoPlanting.cascade) {
        k.block(x, 9.75, -16.48, w, 0.62, 0.82, p.cap, 0.34);
        k.block(x, 10.06, -16.48, w - 0.16, 0.06, 0.66, 0x674e37, 0.26);
    }
    for (const [x, z, r] of lidoPlanting.court) {
        k.put(cyl(r, r * 0.91, 0.57, 24), x, 0.32, z, p.cap);
        k.put(cyl(r * 1.02, r * 1.02, 0.11, 24), x, 0.64, z, 0xc7835e);
        k.put(cyl(r * 0.93, r * 0.93, 0.06, 24), x, 0.68, z, 0x634e36);
    }
}
