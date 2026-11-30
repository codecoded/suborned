import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { shell, oval } from "./sections.js";
export function localKit(k, d) {
    const [ox, oz] = d.origin;
    return {
        put: (g, x, y, z, ...v) => k.put(g, ox + x, y, oz + z, ...v),
        block: (x, y, z, ...v) => k.block(ox + x, y, oz + z, ...v),
        rod: ([x, y, z], [u, v, w], ...rest) => k.rod([ox + x, y, oz + z], [ox + u, v, oz + w], ...rest),
    };
}
function path(points) {
    const s = new T.Shape();
    s.moveTo(points[0][0], -points[0][1]);
    for (const [x, z] of points.slice(1)) s.lineTo(x, -z);
    s.closePath();
    return s;
}
export function paving(outline, holes = []) {
    const s = path(outline);
    s.holes = holes.map(path);
    return new T.ShapeGeometry(s).rotateX(-Math.PI / 2);
}
export function scaled(points, cx, cz, f) {
    return points.map(([x, z]) => [cx + (x - cx) * f, cz + (z - cz) * f]);
}
export function band(outline, cx, cz, scale, other = 1) {
    return paving(scaled(outline, cx, cz, scale), [scaled(outline, cx, cz, other)]);
}
export function ribbon(k, pts, width, y, color) {
    const v = [],
        indices = [];
    for (let i = 0; i < pts.length; i++) {
        const a = pts[Math.max(0, i - 1)],
            b = pts[Math.min(i + 1, pts.length - 1)],
            len = Math.hypot(b[0] - a[0], b[1] - a[1]);
        const nx = ((b[1] - a[1]) * width) / (2 * len),
            nz = ((a[0] - b[0]) * width) / (2 * len);
        v.push(pts[i][0] + nx, y, pts[i][1] + nz, pts[i][0] - nx, y, pts[i][1] - nz);
        if (i) {
            const j = 2 * i;
            indices.push(j - 2, j - 1, j, j - 1, j + 1, j);
        }
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(v, 3));
    g.setIndex(indices);
    g.computeVertexNormals();
    k.put(g, 0, 0, 0, color);
}
export function lamp(k, x, z, h = 3.5) {
    k.put(cyl(0.08, 0.17, h, 8), x, h / 2, z, p.gallery);
    k.put(cyl(0.28, 0.15, 0.22, 10), x, h, z, p.brass);
    k.put(new T.SphereGeometry(0.29, 10, 6), x, h + 0.19, z, 0xffdfab, { opal: true });
}
export function cypress(k, x, z, h = 4) {
    k.put(cyl(0.11, 0.16, h * 0.46, 7), x, h * 0.23, z, 0x95816b);
    k.put(
        shell(
            oval.filter((_, i) => i % 3 === 0),
            [
                [0, 0.54, 0.58],
                [h * 0.23, 1.1, 1.03],
                [h * 0.52, 0.75, 0.7],
                [h * 0.78, 0.07, 0.08],
            ],
        ),
        x,
        h * 0.26,
        z,
        0x537f68,
    );
}
export function palm(k, x, z, h = 6, turn = 0) {
    k.rod([x, 0, z], [x + 0.32, h, z], h * 0.032, 0xa19473);
    for (let j = 0; j < 8; j++) {
        const a = turn + j * Math.PI * 0.25,
            l = h * (0.48 + (j % 3) * 0.045),
            dir = [Math.cos(a), Math.sin(a)],
            half = h * 0.067;
        const pos = [];
        for (let i = 0; i < 7; i++) {
            const t = i / 6,
                spread = Math.sin(t * Math.PI) * half;
            const vx = dir[0] * l * t,
                vz = dir[1] * l * t,
                vy = h * (0.25 * Math.sin(t * Math.PI) - 0.17 * t * t);
            pos.push(
                vx + dir[1] * spread,
                vy - 0.22 * spread,
                vz - dir[0] * spread,
                vx,
                vy + 0.26 * spread,
                vz,
                vx - dir[1] * spread,
                vy - 0.22 * spread,
                vz + dir[0] * spread,
            );
        }
        const idx = [];
        for (let i = 0; i < 6; i++)
            for (let j = 0; j < 2; j++) {
                const a = i * 3 + j;
                idx.push(a, a + 1, a + 3, a + 1, a + 4, a + 3);
            }
        const g = new T.BufferGeometry();
        g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
        g.setIndex(idx);
        const leaf = g.toNonIndexed();
        g.dispose();
        const rev = leaf.clone();
        const pts = rev.attributes.position;
        for (let t = 0; t < pts.count; t += 3) {
            const tmp = new T.Vector3().fromBufferAttribute(pts, t);
            pts.setXYZ(t, pts.getX(t + 1), pts.getY(t + 1), pts.getZ(t + 1));
            pts.setXYZ(t + 1, tmp.x, tmp.y, tmp.z);
        }
        rev.computeVertexNormals();
        leaf.computeVertexNormals();
        k.put(rev, x + 0.32, h, z, 0x507960);
        k.put(leaf, x + 0.32, h, z, j % 2 ? 0x467d68 : 0x6c9372);
    }
}
export function shopFront(k, x, z, w, h, color = p.gallery) {
    k.block(x, h * 0.5, z, w, h, 1.65, p.recess, 0.44);
    k.block(x, h * 0.51, z + 0.84, w - 0.7, h * 0.65, 0.12, p.glazing, 0.04, { window: true });
    for (let u = 1; u < w - 0.7; u += 2.42) k.block(x - w / 2 + u, h * 0.53, z + 0.95, 0.095, h * 0.76, 0.13, p.metal);
    k.block(x, h - 0.14, z + 0.62, w + 0.8, 0.38, 2.7, p.cap, 0.6);
    k.block(x, h - 0.12, z + 1.86, w + 0.35, 0.14, 0.2, color, 0.05);
}
