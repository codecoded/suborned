// Parametric panels retain the same tangent field where adjacent finishes meet.
import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";

export const coat = { enamel: 1, nickel: 2, soft: 3, lens: 4, crest: 5, smoked: 6, stripe: 7, endcap: 8 };
export const mix = T.MathUtils.lerp;
export const palette = {
    ivory: 0xf4dfb5,
    cobalt: 0x193b83,
    nickel: 0xd4c7af,
    brass: 0xc3975b,
    oxblood: 0x9d4538,
    rubber: 0x27252a,
    leather: 0xb6803d,
    lamp: 0xffba52,
    amber: 0xe2a862,
    chrome: 0xe1ded6,
    sill: 0x918b82,
    gasket: 0x292a31,
    bronze: 0x745335,
};

export function patch(nx, ny, sample, reverse = false, uvAt) {
    const positions = [],
        uvs = [],
        indices = [];
    for (let j = 0; j <= ny; j++)
        for (let i = 0; i <= nx; i++) {
            const u = i / nx,
                v = j / ny;
            positions.push(...sample(u, v));
            uvs.push(...(uvAt ? uvAt(u, v) : [u, 1 - v]));
            if (i === nx || j === ny) continue;
            const a = j * (nx + 1) + i,
                b = a + 1,
                c = a + nx + 1,
                d = c + 1;
            indices.push(...(reverse ? [a, c, b, b, c, d] : [a, b, c, b, d, c]));
        }
    const geometry = new T.BufferGeometry();
    geometry.setAttribute("position", new T.Float32BufferAttribute(positions, 3));
    geometry.setAttribute("uv", new T.Float32BufferAttribute(uvs, 2));
    // Fans close on a shared centre. Omit the zero-area half of their last quad.
    const clean = [];
    for (let i = 0; i < indices.length; i += 3) {
        const [a, b, c] = [indices[i] * 3, indices[i + 1] * 3, indices[i + 2] * 3];
        const ax = positions[b] - positions[a],
            ay = positions[b + 1] - positions[a + 1],
            az = positions[b + 2] - positions[a + 2];
        const bx = positions[c] - positions[a],
            by = positions[c + 1] - positions[a + 1],
            bz = positions[c + 2] - positions[a + 2];
        if ((ay * bz - az * by) ** 2 + (az * bx - ax * bz) ** 2 + (ax * by - ay * bx) ** 2 > 1e-18)
            clean.push(indices[i], indices[i + 1], indices[i + 2]);
    }
    geometry.setIndex(clean);
    geometry.computeVertexNormals();
    return geometry;
}

export function pigment(parts, geometry, tint, grade) {
    if (!geometry.index) geometry.setIndex(Array.from({ length: geometry.attributes.position.count }, (_, i) => i));
    const count = geometry.attributes.position.count,
        rgb = new Float32Array(count * 3);
    const color = new T.Color(tint);
    for (let i = 0; i < count; i++) color.toArray(rgb, i * 3);
    geometry.setAttribute("color", new T.BufferAttribute(rgb, 3));
    geometry.setAttribute("finish", new T.Float32BufferAttribute(new Float32Array(count).fill(grade), 1));
    parts.push(geometry);
}

export function mergeParts(parts) {
    const geometry = mergeGeometries(parts);
    for (const part of parts) part.dispose();
    return geometry;
}

export function slab(parts, x, y, z, w, h, d, color, finish) {
    pigment(parts, new T.BoxGeometry(w, h, d).translate(x, y, z), color, finish);
}

export function contour(t, rows) {
    if (t <= rows[0][0]) return rows[0].slice(1);
    let i = 1;
    while (i < rows.length && rows[i][0] < t) i++;
    if (i === rows.length) return rows.at(-1).slice(1);
    const a = rows[i - 1],
        b = rows[i],
        f = (t - a[0]) / (b[0] - a[0]);
    return a.slice(1).map((value, k) => mix(value, b[k + 1], f));
}

// A closed rounded opening. Identical intervals on the inner and outer paths keep rolled lips watertight.
export function roundLoop(w, h, r, n = 4) {
    const points = [];
    for (const [x, y, angle] of [
        [1, 1, 0],
        [-1, 1, 90],
        [-1, -1, 180],
        [1, -1, 270],
    ]) {
        for (let j = 0; j <= n; j++) {
            const a = ((angle + (j * 90) / n) * Math.PI) / 180;
            points.push([x * (w / 2 - r) + r * Math.cos(a), y * (h / 2 - r) + r * Math.sin(a)]);
        }
    }
    return points;
}
