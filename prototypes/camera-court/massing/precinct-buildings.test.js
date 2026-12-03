import { expect, test } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { precinctBuilding } from "./precinct-buildings.js";

function build(type, facing = "south", width = 21, depth = 17, height = 33) {
    const scene = new T.Scene();
    const k = batch(scene, false, true);
    precinctBuilding(k, type, 45, 45, width, depth, height, facing);
    k.finish();
    scene.updateMatrixWorld(true);
    return scene;
}

test("the six building families turn within their lot and share a single opaque facade batch", () => {
    for (const type of ["studios", "wireless", "sunLoggias", "rotunda", "sortingWorks", "ticketWings"]) {
        for (const facing of ["south", "east", "north", "west"]) {
            const scene = build(type, facing),
                box = new T.Box3().setFromObject(scene, true);
            expect(scene.children).toHaveLength(1);
            const position = scene.children[0].geometry.attributes.position;
            expect(position.count / 3).toBeLessThan(2500);
            expect(box.min.y).toBeCloseTo(0, 3);
            expect(box.max.y).toBeGreaterThan(32.5);
            expect(box.max.x - box.min.x).toBeLessThan(22.4);
            expect(box.max.z - box.min.z).toBeLessThan(18.4);
            for (const v of [box.min.x, box.max.x, box.min.z, box.max.z]) expect(Number.isFinite(v)).toBe(true);
        }
    }
});

test("the booking hall has open air below and above its occupied bridge", () => {
    const scene = build("ticketWings");
    const hits = (y) =>
        new T.Raycaster(new T.Vector3(45, y, 60), new T.Vector3(0, 0, -1), 0.01, 30).intersectObjects(scene.children);
    expect(hits(2)).toHaveLength(0);
    expect(hits(20).length).toBeGreaterThan(0);
    expect(hits(26)).toHaveLength(0);
});

test("the studio end glass is recessed below its copper roof", () => {
    const scene = build("studios");
    const down = new T.Raycaster(new T.Vector3(45.12, 40, 45), new T.Vector3(0, -1, 0));
    const roof = down.intersectObjects(scene.children);
    const pane = (hit) => hit.object.geometry.attributes.uv.getX(hit.face.a) > 0.3;
    expect(roof[0].point.y).toBeGreaterThan(32);
    expect(roof.filter((hit) => hit.distance < roof[0].distance + 0.1).some(pane)).toBe(false);
    const street = new T.Raycaster(new T.Vector3(45.12, 31.5, 60), new T.Vector3(0, 0, -1));
    const end = street.intersectObjects(scene.children)[0];
    expect(pane(end)).toBe(true);
    expect(end.point.z).toBeLessThan(45 + 17 * 0.46 - 0.5);
});
