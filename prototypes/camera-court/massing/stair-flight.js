import { BufferGeometry, Float32BufferAttribute } from "three";
import { riserCount, stairSection } from "./stair-plan.js";

// The local X axis runs uphill. Narrow stone stringers enclose the ends of the
// treads. Their outer edges and the soffit are continuous from landing to landing.
export function stairFlight(run, rise, width) {
    const count = riserCount(rise);
    const halfRiser = rise / (2 * count);
    const outer = width / 2;
    const inner = outer - 0.10;
    const curb = halfRiser + 0.035;
    const depth = stairSection.depth;
    const vertices = [];
    function quad(a, b, c, d) {
        vertices.push(...a, ...b, ...c, ...a, ...c, ...d);
    }
    // A point on the incline, relative to the centre of the flight.
    const point = (t, z, dy = 0) => [(t - 0.5) * run, (t - 0.5) * rise + dy, z];
    for (let i = 0; i < count; i++) {
        const start = i / count, end = (i + 1) / count;
        const riserBase = i === 0 ? -depth : -halfRiser;
        const a = point(start, -inner, halfRiser), b = point(start, inner, halfRiser);
        const c = point(end, inner, -halfRiser), d = point(end, -inner, -halfRiser);
        quad(a, b, c, d); // tread
        quad(point(start, inner, riserBase), b, a, point(start, -inner, riserBase));
        quad(a, d, point(end, -inner, curb), point(start, -inner, curb));
        quad(c, b, point(start, inner, curb), point(end, inner, curb));
    }
    quad(point(1, -inner, -depth), point(1, -inner, -halfRiser),
        point(1, inner, -halfRiser), point(1, inner, -depth));
    quad(point(0, -outer, -depth), point(1, -outer, -depth), point(1, outer, -depth), point(0, outer, -depth));
    for (const side of [-1, 1]) {
        const trim = (a, b, c, d) => side > 0 ? quad(a, b, c, d) : quad(d, c, b, a);
        const inside = side * inner, outside = side * outer;
        trim(point(0, inside, curb), point(0, outside, curb), point(1, outside, curb), point(1, inside, curb));
        trim(point(0, outside, -depth), point(1, outside, -depth), point(1, outside, curb), point(0, outside, curb));
        trim(point(0, outside, -depth), point(0, outside, curb), point(0, inside, curb), point(0, inside, -depth));
        trim(point(1, inside, -depth), point(1, inside, curb), point(1, outside, curb), point(1, outside, -depth));
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(vertices, 3));
    geometry.computeVertexNormals();
    return geometry;
}
