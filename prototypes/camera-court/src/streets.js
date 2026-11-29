import { buildWalkGrid } from "./walk-grid.js";

// All dimensions are metres. The same footprints drive street furniture placement,
// command routing and the study's opaque-building sightline test.
export const levels = [0, 9.43, 24];
export const tramDeck = { x: 18, z: 1, w: 6, d: 40 };
export const skyDeck = { x: -4, z: -15, w: 50, d: 6 };
export const lifts = [
    { x: 18, z: -15, stops: [0, 1, 2] },
    { x: 18, z: 18, stops: [0, 1] },
    { x: -26, z: -15, stops: [0, 2] },
];
export const sites = {
    court: { label: "Post counter", x: 1, z: 12, level: 0 },
    crossing: { label: "Tram crossing", x: -7, z: 2, level: 0 },
    tram: { label: "Tram deck · 9 m", x: 18, z: 3, level: 1 },
    sky: { label: "Sky concourse · 24 m", x: 1, z: -15, level: 2 },
    passage: { label: "West passage", x: -23, z: 14, level: 0 },
};
export const solids = [];
export function footprint(x, z, w, d, h) {
    solids.push({ x, z, w, d, h });
}
export function inside(r, x, z, pad = 0) {
    return Math.abs(x - r.x) <= r.w / 2 + pad && Math.abs(z - r.z) <= r.d / 2 + pad;
}
let grid;
export function bakeWalks() {
    const links = lifts.flatMap(({ x, z, stops }) =>
        stops.flatMap((level, i) => stops.slice(i + 1).map((to) => ({ a: { x, z, level }, b: { x, z, level: to } }))),
    );
    grid = buildWalkGrid({
        levels,
        links,
        bounds: [-54, -39, 109, 77],
        canStand(x, z, l) {
            if (lifts.some((lift) => x === lift.x && z === lift.z && lift.stops.includes(l))) return true;
            if (l === 0) return !solids.some((s) => inside(s, x, z, 0.32));
            return inside(l === 1 ? tramDeck : skyDeck, x, z, -0.42);
        },
    });
}
export const walkable = (x, z, l = 0) => grid.walkable(x, z, l);
export const nearby = (x, z, l, limit) => grid.nearby(x, z, l, limit);
export const route = (from, to) => grid.route(from, to);
