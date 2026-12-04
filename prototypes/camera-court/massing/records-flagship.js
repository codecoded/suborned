import { fitting } from "./public-lights.js";
// The portal and roof share a lapis archivolt and three index fins. The portal
// is raised with the existing podium; everything spanning the door is overhead.
import * as T from "three";
import { cyl, paint as p } from "./kit.js";
import { oval, shell } from "./sections.js";
import { finish } from "./architectural-finishes.js";

const lapis = 0x213e66;
function archivolt(outside, inside, depth) {
    const face = new T.Shape();
    face.moveTo(outside, 0);
    face.absarc(0, 0, outside, 0, Math.PI, false);
    face.lineTo(-inside, 0);
    face.absarc(0, 0, inside, Math.PI, 0, true);
    face.closePath();
    return new T.ExtrudeGeometry(face, { depth, curveSegments: 20, bevelEnabled: false }).translate(0, 0, -depth / 2);
}
function frontDisc(k, x, y, z, r, thickness, colour) {
    k.put(cyl(r, r, thickness, 36).rotateX(Math.PI / 2), x, y, z, colour);
}

// Each shaft is a stack of turned limestone drums. The unwrap closes against
// the wall. Two metres of U per shaft identify its quarry cut. The exporter
// maps the 16 m V offset to -18, outside the pier and footing UV ranges.
function limestoneShaft(height, cut) {
    const top = .21, foot = .23;
    const mesh = cyl(top, foot, height, 12).rotateY(Math.PI);
    const {position, normal, uv} = mesh.attributes;
    for (let i=0; i<uv.count; i++) {
        if (Math.abs(normal.getY(i)) > .7) continue;
        const v = uv.getY(i);
        const radius = foot + (top-foot)*v;
        uv.setXY(i, cut*2 + uv.getX(i)*2*Math.PI*radius, 16 + position.getY(i)+height/2);
    }
    return mesh;
}

export function recordsPortal(k, x, front, w) {
    const spring = 7.9,
        face = front + 0.16;
    for (const [outer, inner, depth, offset, colour] of [
        [4.76, 4.48, 0.57, 0, p.cap],
        [4.47, 3.9, 0.47, 0.02, lapis],
        [3.89, 3.76, 0.38, 0.09, p.brass],
    ]) {
        k.put(archivolt(outer, inner, depth), x, spring, face + offset, colour);
        for (const sign of [-1, 1])
            k.block(x + (sign * (outer + inner)) / 2, 5.65, face + offset, outer - inner, 4.5, depth, colour);
    }
    // Brass-framed sidelight bays give the recessed door depth at street level.
    for (const sign of [-1, 1]) {
        k.block(x + sign * 1.94, 1.44, front - 3.14, 1.23, 2.86, 0.13, p.brass, 0.05);
        k.block(x + sign * 1.94, 1.67, front - 3.04, 1.07, 2.18, 0.08, 0x866748, 0, { window: true });
        k.block(x + sign * 0.94, 1.48, front - 3.01, 1.7, 2.94, 0.13, 0x88613e, 0.045);
        k.block(x + sign * 0.94, 1.7, front - 2.91, 1.47, 2.08, 0.075, 0x936e49, 0, { window: true });
        k.block(x + sign * 0.22, 1.22, front - 2.82, 0.065, 0.59, 0.1, p.brass, 0.025);
    }
    k.block(x, 3.18, front - 3.03, 5.32, 0.28, 0.33, 0xffd29c, 0.08, { opal: true });
    // Transom above the working doorway, with mullions stepping up inside the arch.
    for (let i = -4; i <= 4; i++) {
        const dx = i * 0.77,
            top = spring + Math.sqrt(3.74 ** 2 - dx ** 2);
        k.block(x + dx, (4.3 + top) / 2, front - 0.35, 0.085, top - 4.3, 0.15, p.brass);
        const height = top - 4.42;
        k.block(x + dx, (4.3 + top - 0.12) / 2, front - 0.54, 0.74, height, 0.1, 0x536c77, 0, { window: true });
    }
    k.block(x, 4.14, front + 1.12, 11.8, 0.42, 4.5, p.metal, 1.85);
    k.block(x, 3.87, front + 1.12, 11.53, 0.16, 4.28, p.brass, 1.79);
    k.block(x, 4.37, front + 1.06, 11.49, 0.1, 4.22, lapis, 1.73);
    for (const dx of [-4.2, -2.1, 0, 2.1, 4.2])
        fitting(k, "ceiling", x + dx, 3.79, front + 2.25, .226);
    for (const sign of [-1, 1]) {
        for (let i = 0; i < 3; i++) {
            const px = x + sign * (w * 0.342 + i * 0.37);
            const height = 12.7 - i*.45;
            const cut = sign < 0 ? i : i+3;
            k.put(limestoneShaft(height,cut), px, height/2, front+.06, 0xfff4e0,
                {surface:finish.limestone, surfaceUV:true});
        }
    }
    frontDisc(k, x, 13.55, face + 0.08, 1.37, 0.36, p.brass);
    frontDisc(k, x, 13.55, face + 0.31, 1.15, 0.13, lapis);
    const meridian = new T.TorusGeometry(0.75, 0.075, 6, 32).scale(1, 0.56, 1).rotateZ(0.48);
    k.put(meridian, x, 13.55, face + 0.47, p.brass);
    k.put(new T.SphereGeometry(0.28, 12, 8), x, 13.55, face + 0.44, p.brass);
    for (const dx of [-0.67, 0, 0.67]) k.block(x + dx, 15.2, face, 0.22, dx === 0 ? 1.3 : 1.0, 0.35, p.metal, 0.08);
}

export function archiveLantern(k, site) {
    const { x, z, h, base } = site;
    const bottom = base + 1.5,
        spring = h - 11.1,
        lanternTop = base + (h - base) * 0.79;
    // Recede with the occupied stacks; the upper reading lantern stands free
    // between the limestone fins and remains visible around the block.
    const profiles = [
        [bottom, 6.5, 4.6, 0, 7.9],
        [base + 19, 6.5, 4.6, 0, 7.9],
        [base + 24, 5.5, 4.4, 0, 5.5],
        [base + 34, 5.1, 4.3, 0, 4.8],
        [base + 38, 4.85, 4.15, 0, 3.8],
        [lanternTop, 4.85, 4.15, 0, 3.8],
    ];
    k.put(shell(oval, profiles), x, 0, z, 0x516e85, { window: true });
    for (let y = bottom + 3.7; y < lanternTop; y += 5.3) {
        let i = 1;
        while (i < profiles.length - 1 && y > profiles[i][0]) i++;
        const a = profiles[i - 1],
            b = profiles[i],
            t = (y - a[0]) / (b[0] - a[0]);
        const lerp = (n) => a[n] + t * (b[n] - a[n]);
        k.put(cyl(1, 1, 0.24, 24).scale(lerp(1) / 2 + 0.14, 1, lerp(2) / 2 + 0.14), x, y, z + lerp(4), p.brass);
    }
    const face = z + 3.8;
    k.put(archivolt(4.0, 2.6, 2.1), x, spring, face, lapis);
    k.put(archivolt(4.16, 3.88, 2.24), x, spring, face, p.cap);
    k.put(archivolt(2.7, 2.52, 2.24), x, spring, face, p.brass);
    for (const sign of [-1, 1]) k.block(x + sign * 3.39, spring - 3.5, face, 1.35, 7, 2.1, lapis, 0.2);
    for (const dx of [-1.07, 0, 1.07]) {
        const top = h - Math.abs(dx) * 1.85;
        k.block(x + dx, (top + spring + 3.1) / 2, face, 0.44, top - spring - 3.1, 1.02, p.metal, 0.2);
    }
}
