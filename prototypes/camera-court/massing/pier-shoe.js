import * as T from "three";
import { finish } from "./architectural-finishes.js";

// Bounds on the developed support atlas. Sample its periodic gutters at the join.
const cuts = { skirt: [0,0,1024,320], collar: [0,320,1024,384], brace: [0,384,1024,512] };
export function pierStockUV(geo, name) {
    const [x, y, right, bottom] = cuts[name];
    const uv = geo.attributes.uv;
    for (let i = 0; i < uv.count; i++) {
        const u = uv.getX(i), v = uv.getY(i);
        const s = name === "brace" ? v : u;
        const t = name === "brace" ? u : 1-v;
        uv.setXY(i, (x+6+s*(right-x-12))/1024, -8-(y+6+t*(bottom-y-12))/512);
    }
}

function turning(base, profile) {
    const mesh = new T.LatheGeometry(profile.map(([height, radius]) => new T.Vector2(base*radius, height)), 24);
    const uv = mesh.attributes.uv, position = mesh.attributes.position;
    const low = profile[0][0], height = profile.at(-1)[0]-low;
    for (let i = 0; i < uv.count; i++) uv.setY(i, (position.getY(i)-low)/height);
    return mesh;
}

export function pierShoe(foot, base, palette, floor) {
    foot(turning(base, [[floor,1.077], [1.68,.905]]), 0, palette.cobalt,
        { pierStock:"skirt", surface:finish.enamel });
    foot(turning(base, [[1.645,.905], [1.67,.986], [1.84,.962], [1.873,.974], [1.892,.895]]),
        0, palette.brass, { pierStock:"collar", surface:finish.bronze });
}
