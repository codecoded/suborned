import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { batch, cyl, hoop, paint as p, sleeve } from "./kit.js";
import { cabinPoint, shaft } from "./landings.js";
import { liftFinish, tread } from "./transit-trim.js";

const TAU = Math.PI * 2;
// Vertex pigments also supply the simplified street reflections and diffuse bake.
const gold = 0xe5b25d, brass = 0xbd863e, champagne = 0xe0c99a, silver = 0xcdd2d2;

// Return the inside and outside faces of a rolled sheet. The ends terminate
// against the landing or car jambs; the boarding aperture stays open.
function skirt(radius, height, start, span) {
    const h = height / 2;
    const profile = [[radius - .065, -h], [radius - .012, -h], [radius, .02 - h],
        [radius, h - .02], [radius - .012, h], [radius - .065, h], [radius - .065, -h]];
    const geo = new T.LatheGeometry(profile.map(([r, y]) => new T.Vector2(r, y)), 32, start, span);
    const uv = geo.attributes.uv;
    for (let i = 0; i < uv.count; i++) uv.setY(i, .5 + geo.attributes.position.getY(i) / height);
    return geo;
}

function crown(radius) {
    const profile = [[0, -.10], [radius - .12, -.10], [radius, -.045], [radius, .075],
        [radius - .075, .14], [radius * .72, .22], [0, .265]];
    return new T.LatheGeometry(profile.map(([r, h]) => new T.Vector2(r, h)), 36);
}

export function liftFrame(k, lift, heights) {
    const s = shaft(lift), top = heights[lift.stops.at(-1)] + 3.25;
    const opening = .68;
    function pane(floor, bottom, height, start, span) {
        k.put(sleeve(s.r, height, start, span), s.x, floor + bottom + height / 2, s.z, p.water, {
            glass: "lift", yaw: lift.yaw, glassBase: bottom, glassHeight: height,
            arcStart: start / TAU, arcSpan: span / TAU,
        });
    }
    for (const [i, level] of lift.stops.entries()) {
        const y = heights[level], next = i + 1 < lift.stops.length ? heights[lift.stops[i + 1]] : top;
        pane(y, 0, next - y, opening, TAU - 2 * opening);
        pane(y, 2.55, next - y - 2.55, -opening, 2 * opening);
        k.put(skirt(s.r + .035, .26, opening, TAU - 2 * opening), s.x, y + .13, s.z, gold,
            { ...liftFinish.case, yaw: lift.yaw });
        k.put(hoop(s.r, .06), s.x, y + 2.52, s.z, gold, liftFinish.case);
        const sill = cabinPoint(lift, 0, 1.6);
        k.block(sill.x, y - .046, sill.z, 1.88, .1, 1.03, p.cap, .07, { ...tread, sillWidth: 1.88, sillDepth: 1.03, yaw: lift.yaw });
    }
    for (const a of [-2.45, -1.05, 1.05, 2.45]) {
        const pt = cabinPoint(lift, (s.r - .03) * Math.sin(a), (s.r - .03) * Math.cos(a));
        k.put(cyl(.047, .06, top, 8), pt.x, top / 2, pt.z, champagne, liftFinish.rib);
    }
    for (const side of [-1, 1]) {
        const jamb = cabinPoint(lift, side * 1.03, 1.3);
        k.put(cyl(.085, .095, top, 8), jamb.x, top / 2, jamb.z, champagne, liftFinish.rib);
    }
    k.put(crown(s.r + .32), s.x, top + .06, s.z, gold, liftFinish.case);
    k.put(hoop(s.r + .25, .052), s.x, top - .09, s.z, gold, liftFinish.case);
    k.put(cyl(.235, .34, .16, 16), s.x, top + .39, s.z, brass, liftFinish.case);
    k.put(new T.SphereGeometry(.52, 20, 10), s.x, top + .93, s.z, silver, liftFinish.globe);
    k.put(cyl(s.r + .12, s.r + .24, .14, 32), s.x, .05, s.z, p.stone);
}

// Export one moving car. The opening faces +Z as in cabinPoint(). Every lift
// instances the same opaque mesh; the shaft supplies the only layer of glass.
export function liftCar() {
    const scene = new T.Scene(), k = batch(scene);
    const r = 1.32, start = .81, span = TAU - 2 * start;
    k.put(cyl(r, r - .06, .16, 32), 0, -.07, 0, gold, { ...liftFinish.case, floorCap: true });
    k.put(skirt(r, .46, start, span), 0, .26, 0, gold, liftFinish.case);
    k.put(skirt(r, .085, start, span), 0, .92, 0, gold, liftFinish.case);
    for (const a of [-2.32, -start, start, 2.32]) {
        k.put(cyl(.049, .065, 2.18, 8), Math.sin(a) * r, 1.09, Math.cos(a) * r, champagne, liftFinish.rib);
    }
    k.put(cyl(r + .06, r + .1, .22, 36), 0, 2.22, 0, gold, liftFinish.case);
    k.finish();
    const car = new T.Mesh(mergeGeometries(scene.children.map(mesh => mesh.geometry)), scene.children[0].material);
    car.name = "hardware__liftcar__cab";
    return car;
}
