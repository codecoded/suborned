import * as T from "three";
import { toCreasedNormals } from "three/addons/utils/BufferGeometryUtils.js";
import measured from "./quay-bays.json" with { type: "json" };
import { finish } from "./architectural-finishes.js";

const stock = {
    lapis: [0x244776, finish.enamel], nickel: [0xc3c1b4, finish.nickel],
    brass: [0xc4a264, finish.bronze], bronze: [0x785739, finish.bronze],
    "cream ceramic": [0xe4d7c3, finish.porcelain],
};

export const stairLight = [-3.005, -.86]; // The east stair window faces Orbit Walk.

export function westWindow(tier, level) {
    return [tier[0] + .58, tier[1] - tier[6] - .04, level === 1 ? 10.68 : 17.45, level === 1 ? 15.88 : 20.55];
}

export function relayFittings(put, box, bar) {
    const metres = values => values.map(mm => mm / 1000);
    // Source geometry is surveyed along the street, across the plot and up.
    // The same opaque building batch carries the rolled frames and recessed nickel liners.
    for (const { stock: name, points, indices } of measured.frames) {
        const positions = points.flatMap(([along, across, up]) => metres([across, up, along]));
        const geometry = new T.BufferGeometry();
        geometry.setAttribute("position", new T.Float32BufferAttribute(positions, 3));
        geometry.setIndex(indices);
        put(toCreasedNormals(geometry, Math.PI / 5), 0, 0, 0, ...stock[name]);
    }
    for (const tread of measured.steps) box(...metres(tread), 0xd9c9ac, finish.limestone);
    for (const slab of measured.floors) box(...metres(slab), 0xc9ab83, finish.render);
    for (const [name, ...coordinates] of measured.rails) {
        const v = metres(coordinates);
        bar(v.slice(0, 3), v.slice(3, 6), v[6], ...stock[name], true);
    }
}
