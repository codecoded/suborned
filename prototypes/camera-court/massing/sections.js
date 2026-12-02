import * as T from "three";

// A continuous shell for an inhabited tower. Adjacent rings at the same height
// make actual setback terraces. Each wall has strip UVs measured in metres,
// so a four-metre floor stays four metres tall on a 100 m or a 400 m building.
export const bevel = [
    [-0.66, 1],
    [0.66, 1],
    [0.89, 0.95],
    [0.98, 0.81],
    [1, 0.63],
    [1, -0.63],
    [0.98, -0.81],
    [0.89, -0.95],
    [0.66, -1],
    [-0.66, -1],
    [-0.89, -0.95],
    [-0.98, -0.81],
    [-1, -0.63],
    [-1, 0.63],
    [-0.98, 0.81],
    [-0.89, 0.95],
];
export const rectangle = [
    [-1, 1],
    [1, 1],
    [1, -1],
    [-1, -1],
];
export const chamfer = [
    [-0.7, 1],
    [0.7, 1],
    [1, 0.7],
    [1, -0.7],
    [0.7, -1],
    [-0.7, -1],
    [-1, -0.7],
    [-1, 0.7],
];
export const rounded = [
    [-0.38, 1],
    [0.38, 1],
    [0.69, 0.94],
    [0.91, 0.7],
    [1, 0.38],
    [1, -0.38],
    [0.91, -0.7],
    [0.69, -0.94],
    [0.38, -1],
    [-0.38, -1],
    [-0.69, -0.94],
    [-0.91, -0.7],
    [-1, -0.38],
    [-1, 0.38],
    [-0.91, 0.7],
    [-0.69, 0.94],
];
export const oval = Array.from({ length: 24 }, (_, i) => [Math.sin((i * Math.PI) / 12), Math.cos((i * Math.PI) / 12)]);
export function shell(outline, rows, storey = 3.75, capTop = true) {
    const pos = [],
        uv = [];
    const emit = (v, u, y) => {
        pos.push(...v);
        uv.push(u, y);
    };
    const vertex = ([nx, nz], [y, w, d, cx = 0, cz = 0]) => [cx + w * nx * 0.5, y, cz + d * nz * 0.5];
    for (let j = 1; j < rows.length; j++) {
        let u = 0;
        const a = rows[j - 1],
            b = rows[j],
            ledge = Math.abs(a[0] - b[0]) < 0.001;
        for (let i = 0; i < outline.length; i++) {
            const start = outline[i],
                end = outline[(i + 1) % outline.length];
            const v0 = vertex(start, a),
                v1 = vertex(end, a),
                v2 = vertex(end, b),
                v3 = vertex(start, b);
            const next = u + Math.hypot(v1[0] - v0[0], v1[2] - v0[2]) / 3.05;
            const low = ledge ? 0.06 : a[0] / storey,
                high = ledge ? 0.06 : b[0] / storey;
            emit(v0, u, low);
            emit(v1, next, low);
            emit(v2, next, high);
            emit(v0, u, low);
            emit(v2, next, high);
            emit(v3, u, high);
            u = next;
        }
    }
    const cap = rows.at(-1);
    for (let i = 0; capTop && i < outline.length; i++) {
        emit([cap[3] || 0, cap[0], cap[4] || 0], 0.5, 0.06);
        emit(vertex(outline[i], cap), 0.5, 0.06);
        emit(vertex(outline[(i + 1) % outline.length], cap), 0.5, 0.06);
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
    g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2));
    g.computeVertexNormals();
    return g;
}

// Extrude a front elevation along Z. Openings are part of the profile.
export function section(points, depth) {
    const shape = new T.Shape();
    points.forEach(([x, y], i) => shape[i ? "lineTo" : "moveTo"](x, y));
    shape.closePath();
    return new T.ExtrudeGeometry(shape, { depth, bevelEnabled: false }).translate(0, 0, -depth / 2);
}

// A barrel section between its two spring points, with a clear span below.
export function vault(width, rise, thickness, depth) {
    const points = [];
    for (let i = 0; i <= 18; i++) {
        const a = (Math.PI * i) / 18;
        points.push([(Math.cos(a) * width) / 2, Math.sin(a) * rise]);
    }
    for (let i = 18; i >= 0; i--) {
        const a = (Math.PI * i) / 18;
        points.push([Math.cos(a) * (width / 2 - thickness), Math.sin(a) * (rise - thickness)]);
    }
    return section(points, depth);
}
