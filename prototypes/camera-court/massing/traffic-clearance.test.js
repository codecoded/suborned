import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { Box3, Scene, Vector3 } from "three";
import lanes from "../../airmail/game/roadkit/lanes.json";
import { circuit } from "./circuits.js";
import { batch } from "./kit.js";
import { heights, lifts, office } from "./plan.js";
import { liftFrame } from "./lift-fittings.js";
import { forkedPier } from "./skytrain-structures.js";
import { civicLine } from "./city-rail.js";
import { railPiers } from "./skytrain-route.js";
import { expressPiers } from "./viaduct.js";

// Godot takes the mesh directly from each stock node. Include both LODs,
// off-centre bumpers and the delivery van's projecting bodywork.
const file = readFileSync(new URL("../../airmail/game/roadkit/fleet.glb", import.meta.url));
const fleet = JSON.parse(file.subarray(20, 20+file.readUInt32LE(12)).toString());
const cars = new Box3(), tram = new Box3();
for (const mesh of fleet.meshes) {
    const bounds = mesh.name.startsWith("Tram") ? tram : cars;
    for (const part of mesh.primitives) {
        const { min, max } = fleet.accessors[part.attributes.POSITION];
        bounds.union(new Box3(new Vector3(...min), new Vector3(...max)));
    }
}

function streetFoot(x, z, draw) {
    const scene = new Scene(), kit = batch(scene);
    draw(kit);
    kit.finish();
    scene.updateMatrixWorld(true);
    let radius = 0;
    const p = new Vector3();
    scene.traverse(node => {
        if (!node.isMesh) return;
        const vertices = node.geometry.attributes.position;
        for (let i=0; i<vertices.count; i++) {
            p.fromBufferAttribute(vertices,i).applyMatrix4(node.matrixWorld);
            if (p.y <= tram.max.y) radius = Math.max(radius, Math.hypot(p.x-x,p.z-z));
        }
    });
    expect(radius).toBeGreaterThan(.5);
    return { x, z, radius };
}

const piers = [...railPiers, ...expressPiers].map(p =>
    streetFoot(p.x, p.z, k => forkedPier(k, p.line ?? civicLine, p, {})));
const shafts = lifts.map(l => streetFoot(l.shaft.x, l.shaft.z, k => liftFrame(k, l, heights)));

test("the complete skyrail footings sit outside every surveyed carriageway, including junctions", () => {
    for (const p of piers) for (const {path,width,id} of office.roads) {
        for (let i=1; i<path.length; i++) {
            const [ax,az] = path[i-1], [bx,bz] = path[i];
            const len = Math.hypot(bx-ax,bz-az);
            if (!len) continue;
            const ux = (bx-ax)/len, uz = (bz-az)/len;
            const x = p.x-(ax+bx)/2, z = p.z-(az+bz)/2;
            const end = Math.abs(x*ux+z*uz) - len/2 - width/4;
            const side = Math.abs(x*uz-z*ux) - width/2;
            expect(Math.hypot(Math.max(0,end), Math.max(0,side)), id+" at "+[p.x,p.z])
                .toBeGreaterThan(p.radius);
        }
    }
});

function bodyClearance(at, dx, dz, box, foot) {
    const x = foot.x-at.x, z = foot.z-at.z;
    const side = x*dz-z*dx, along = x*dx+z*dz;
    return Math.hypot(Math.max(box.min.x-side, 0, side-box.max.x),
        Math.max(box.min.z-along, 0, along-box.max.z)) - foot.radius;
}

test("both full traffic circuits and the end-to-end street tram clear piers and lift bases", () => {
    expect(cars.isEmpty()).toBe(false);
    expect(tram.isEmpty()).toBe(false);
    const feet = [...piers, ...shafts], at = {}, ahead = {}, behind = {};
    for (const {name,points} of lanes.routes) {
        const route = circuit(points.map(([x,z]) => ({x,z})));
        let closest = Infinity;
        for (let d=0; d<route.length; d+=.10) {
            route.sample(d,at);
            route.sample(d+.48,ahead);
            route.sample(d+route.length-.48,behind);
            const dx = ahead.x-behind.x, dz = ahead.z-behind.z, length = Math.hypot(dx,dz);
            for (const foot of feet)
                closest = Math.min(closest, bodyClearance(at,dx/length,dz/length,cars,foot));
        }
        expect(closest,name).toBeGreaterThan(.75);
    }
    // The bidirectional shuttle keeps the same body heading when reversing.
    const stops = lanes.tram.stops;
    for (const foot of feet) {
        const x = Math.max(Math.min(...stops), Math.min(Math.max(...stops), foot.x));
        expect(bodyClearance({x,z:lanes.tram.z},1,0,tram,foot)).toBeGreaterThan(.75);
    }
});
