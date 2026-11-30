// The downtown changes of level and the compact public station precincts outside it.
import { sphereLine, sunsetLine, expressHeight } from "./city-rail.js";
import { quarters, zephyr } from "./three-districts.js";
const at = (x, z, level) => ({ x, z, level });
export const rocketTransfer = { name: "Rocket Market transfer", a: at(-40, 21, 2), b: at(-62, 21, 3), width: 2.35 };
export const transferStairs = [
    { name: "Clock Hall transfer", a: at(-36, -37, 2), b: at(-14, -37, 3), width: 2.35 },
    rocketTransfer,
];
export const upperLinks = [
    [-14.5, -48.1, 5.1, 12.95],
    [-66.5, 16.35, 5.1, 6.15],
];
export const civicArea = { id: "civic", bounds: [-95, -60, 203, 105] };
function precinct(stop, exitName, side = 1) {
    const x = stop.x,
        z = stop.z + stop.inward * 5,
        end = x + side * 22;
    const liftX = end + side * 3,
        groundZ = z + stop.inward * 11;
    return {
        id: stop.area,
        stop,
        exitName,
        bounds: [x - 33, Math.min(z, groundZ) - 17, 67, Math.abs(groundZ - z) + 36],
        plot: [x - 32, Math.min(z, groundZ) - 8, 64, Math.abs(groundZ - z) + 17],
        lift: { name: stop.name, levels: [0, 3], address: [liftX, z, -side, 0] },
        exit: at(x, groundZ, 0),
        height: expressHeight,
    };
}
export const outerPrecincts = [
    precinct(sphereLine.stops[1], "Boulevard colonnade"),
    precinct(sphereLine.stops[2], "Crown Circus forecourt", -1),
    precinct(sunsetLine.stops[1], "Sunset promenade"),
    precinct(sunsetLine.stops[2], "Western Park gate", -1),
];
for (const q of quarters) {
    const r = outerPrecincts.find((r) => r.id === q.area),
        [ax, az, aw, ad] = r.bounds,
        [bx, bz, bw, bd] = q.bounds;
    const x = Math.min(ax, bx - 2),
        z = Math.min(az, bz - 2);
    r.bounds = [x, z, Math.max(ax + aw, bx + bw + 3) - x, Math.max(az + ad, bz + bd + 3) - z];
    r.quarter = q;
    r.places = q.places;
    if (q === zephyr) r.lift.levels = [0, 1, 3];
}
const crown = outerPrecincts.find((r) => r.id === "crown");
crown.bounds = [-314, -212, 97, 89];
crown.places = [{ name: "Circus clock", at: at(-278, -158, 0) }];
// A broad paved path connects the street lift to the clock and semicircular arcade.
export const circusWalks = [
    [-292, -180, 51, 16],
    [-292, -167, 45, 13.5],
    [-285, -157, 24, 8],
    [-275, -153, 15, 7],
];
export const forecourtPostOffsets = [-7, 0, 7];
export function stationObstructs(x, z, level) {
    const r = outerPrecincts.find((r) => Math.abs(x - r.stop.x) < 37 && Math.abs(z - r.stop.z) < 53);
    if (!r) return false;
    const s = r.stop,
        side = s.inward,
        back = side > 0 ? r.plot[1] + r.plot[3] : r.plot[1];
    if (level === 3 && r.id === "crown") return [-12.4, 0, 12.4].some((o) => Math.hypot(x - s.x - o, z + 182) < 0.77);
    if (level !== 0) return false;
    if (r.id === "crown" && Math.hypot(x + 282, z + 153) < 3.68) return true;
    if ([-21, -13].some((o) => Math.abs(x - s.x - o) < 2.36 && Math.abs(z - back + side * 2) < 1.2)) return true;
    if (forecourtPostOffsets.some((o) => Math.hypot(x - r.exit.x - 12 - o, z - back + side * 1.75) < 0.71))
        return true;
    if ([-16, 15].some((o) => Math.hypot(x - s.x - o, z - s.z - side * 6.9) < 1.37)) return true;
    return r.id === "crown" && [-18, 18].some((o) => Math.hypot(x - s.x - o, z + 182) < 1.8);
}
export const regions = [civicArea, ...outerPrecincts];
export function regionAt(x, z) {
    return regions.find(({ bounds: [a, b, w, h] }) => x >= a && z >= b && x < a + w && z < b + h);
}

export const stationPromenades = outerPrecincts.map((r) => {
    const { x, z } = r.exit,
        side = r.stop.inward;
    return {
        count: r.id === "crown" ? 12 : 5,
        path: [
            [x - 23, z],
            [x - 12, z + side * 2],
            [x + 8, z + side * 1.5],
            [x + 22, z],
            [x + 12, z - side * 4],
            [x - 11, z - side * 5],
        ],
    };
});
