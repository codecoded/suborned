import * as T from "three";

export function circuit(points) {
    const edges = [];
    let length = 0;
    for (let i = 0; i < points.length; i++) {
        const a = points[i],
            b = points[(i + 1) % points.length],
            d = Math.hypot(b.x - a.x, b.z - a.z);
        if (d < 0.01) continue;
        edges.push({ a, b, dx: (b.x - a.x) / d, dz: (b.z - a.z) / d, start: length });
        length += d;
    }
    function sample(distance, out) {
        const progress = distance % length;
        let lo = 0,
            hi = edges.length;
        while (lo + 1 < hi) {
            const m = (lo + hi) >> 1;
            if (edges[m].start <= progress) lo = m;
            else hi = m;
        }
        const edge = edges[lo],
            t = progress - edge.start;
        out.x = edge.a.x + edge.dx * t;
        out.z = edge.a.z + edge.dz * t;
        out.heading = Math.atan2(edge.dx, edge.dz);
    }
    return { sample, length };
}
export function roundCircuit(points) {
    const pts = points.map(([x, z]) => new T.Vector3(x, 0, z)),
        curved = [];
    for (let i = 0; i < pts.length; i++) {
        const a = pts[(i + pts.length - 1) % pts.length],
            b = pts[i],
            c = pts[(i + 1) % pts.length];
        const entry = b.clone().add(a.clone().sub(b).normalize().multiplyScalar(3.1));
        const exit = b.clone().add(c.clone().sub(b).normalize().multiplyScalar(3.1));
        curved.push(...new T.QuadraticBezierCurve3(entry, b, exit).getPoints(6));
    }
    return circuit(curved);
}
