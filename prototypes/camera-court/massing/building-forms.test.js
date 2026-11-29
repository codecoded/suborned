import { expect, test } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { tower } from "./towers.js";
import { localTowers } from "./tower-sites.js";
import { frontages } from "./street-buildings.js";
import { masses, canStand, pt, network } from "./plan.js";

function model(build) {
    const scene = new T.Scene(),
        kit = batch(scene);
    build(kit);
    const setClay = kit.finish();
    scene.updateMatrixWorld(true);
    return { scene, setClay };
}
function hit(scene, start, direction, far) {
    return new T.Raycaster(new T.Vector3(...start), new T.Vector3(...direction), 0.001, far).intersectObjects(
        scene.children,
    )[0];
}

test("the archive blades, inhabited skybridge and observation lens have actual open sections", () => {
    for (const [kind, x, opening, solid] of [
        ["archive", 0, 0.86, 0.65],
        ["skybridge", 0, 0.56, 0.737],
        ["beacon", 0.3, 0.6, 0.788],
    ]) {
        const site = localTowers.find((t) => t.kind === kind),
            { scene } = model((k) => tower(k, site, true));
        const height = (f) => (site.base ?? 0) + (site.h - (site.base ?? 0)) * f;
        const through = (f) => hit(scene, [site.x + site.w * x, height(f), site.z + site.d], [0, 0, -1], site.d * 2);
        expect(through(opening)).toBeUndefined();
        expect(through(solid)).toBeDefined();
    }
});

test("press hall teeth register from above, the Records porch is reachable and the clock bridge has headroom", () => {
    const { scene } = model(frontages);
    const {
        rect: [left, back, w, d],
    } = masses.find((m) => m.id === "newsroom");
    const top = (x) => hit(scene, [x, 16, back + d / 2], [0, -1, 0], 16).point.y;
    for (let i = 0; i < 3; i++)
        expect(top(left + ((i + 0.83) * w) / 3) - top(left + ((i + 0.1) * w) / 3)).toBeGreaterThan(2.8);
    const {
        rect: [x, z, width, depth],
    } = masses.find((m) => m.id === "clock_hall");
    for (const y of [1.65, 24.25, 25.8, 26.35]) {
        for (const dx of [-1.4, 0, 1.4])
            expect(hit(scene, [x + width / 2 + dx, y, z + depth + 0.12], [0, 0, -1], depth + 0.18)).toBeUndefined();
    }
    const route = network().route(pt(-40, -23), pt(-40, -35));
    expect(route?.at(-1)).toEqual(pt(-40, -35));
    expect(route.some((p) => Math.abs(p.x - (x + width / 2)) < 2.6 && p.z === -32)).toBe(true);
    expect(canStand(-75, -15, 0)).toBe(true);
    expect(hit(scene, [-73.45, 1.55, -15], [-1, 0, 0], 1.8)).toBeUndefined();
    const door = pt(0, -6),
        path = network().route(pt(0, -1), door);
    expect(path?.at(-1)).toEqual(door);
    expect(canStand(0, -7.3, 0)).toBe(false);
    const doorWall = hit(scene, [0, 1.62, -3.3], [0, 0, -1], 4);
    expect(doorWall.distance).toBeGreaterThan(3.1);
});

test("plain clay reuses the same static geometry and restores the original finishes", () => {
    const { scene, setClay } = model(frontages);
    const originals = scene.children.map((mesh) => [mesh, mesh.geometry, mesh.material]);
    setClay(true);
    expect(scene.children.length).toBe(originals.length);
    for (const [mesh, geometry, finish] of originals) {
        expect(mesh.geometry).toBe(geometry);
        if (finish.transparent) {
            expect(mesh.material).toBe(finish);
            continue;
        }
        expect(mesh.material).not.toBe(finish);
        expect(mesh.material.map).toBeNull();
    }
    setClay(false);
    for (const [mesh, , finish] of originals) expect(mesh.material).toBe(finish);
});
