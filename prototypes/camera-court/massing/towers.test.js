import { expect, test } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { tower } from "./towers.js";
import { localTowers, recordsTower, skylineSites } from "./tower-sites.js";
import { buildDistrict } from "./district.js";
import { openingView, positionWalkCamera, startingFocus, walkLens } from "./view.js";
import { canStand, heights } from "./plan.js";

function builtTower(site) {
    const scene = new T.Scene(),
        kit = batch(scene);
    tower(kit, site, true);
    kit.finish();
    scene.updateMatrixWorld(true);
    return scene;
}

test("the occupied Records tower starts at its podium and the registry crown reaches its designed height", () => {
    for (const site of [recordsTower, skylineSites.find((s) => s.name === "Central Registry")]) {
        const scene = builtTower(site),
            box = new T.Box3().setFromObject(scene, true);
        expect(box.min.y).toBeCloseTo(site.base || 0, 3);
        expect(box.max.y).toBeCloseTo(site.h, 3);
        const crownX = site === recordsTower ? site.x + site.w * 0.21 : site.x;
        const ray = new T.Raycaster(new T.Vector3(crownX, site.h - 2, site.z + site.d), new T.Vector3(0, 0, -1));
        expect(ray.intersectObjects(scene.children).length).toBeGreaterThan(0);
    }
});
test("the Exchange crown is open above the ring and contains a suspended globe", () => {
    const site = skylineSites.find((s) => s.kind === "tidal"),
        scene = builtTower(site);
    const across = (y) =>
        new T.Raycaster(new T.Vector3(site.x, y, site.z + site.d), new T.Vector3(0, 0, -1)).intersectObjects(
            scene.children,
        );
    expect(across(site.h * 0.813)).toHaveLength(0);
    expect(across(site.h * 0.703).length).toBeGreaterThan(0);
});
test("new tower footprints clear the playable public floors", () => {
    for (const site of localTowers)
        for (const [level, y] of heights.entries()) {
            if (y < (site.base || 0)) continue;
            let overlap = 0;
            for (let x = Math.ceil(site.x - site.w / 2); x <= site.x + site.w / 2; x++) {
                for (let z = Math.ceil(site.z - site.d / 2); z <= site.z + site.d / 2; z++)
                    if (canStand(x, z, level)) overlap++;
            }
            expect(overlap).toBe(0);
        }
});

test("the opening squad view frames both Exchange tips, the tide globe and the Central Registry crown", () => {
    const scene = new T.Scene();
    buildDistrict(scene);
    scene.updateMatrixWorld(true);
    const camera = new T.PerspectiveCamera(walkLens.fov, 1.6, walkLens.near, walkLens.far);
    positionWalkCamera(camera, startingFocus(new T.Vector3()), openingView);
    const tide = skylineSites.find((s) => s.kind === "tidal"),
        registry = skylineSites.find((s) => s.name === "Central Registry");
    for (const [site, widthFraction, heightFraction] of [
        [tide, -0.215, 0.994],
        [tide, 0.215, 0.994],
        [tide, 0, 0.703],
        [registry, 0, 0.989],
    ]) {
        const target = new T.Vector3(site.x + site.w * widthFraction, site.h * heightFraction, site.z);
        const pixel = target.clone().project(camera);
        expect(Math.abs(pixel.x)).toBeLessThan(1);
        expect(Math.abs(pixel.y)).toBeLessThan(1);
        expect(pixel.z).toBeGreaterThan(0);
        expect(pixel.z).toBeLessThan(1);
        // End before the landmark's own facade. Includes the nearer rail, street wall and tall neighbours.
        const dir = target.sub(camera.position),
            end = dir.length() - site.d;
        const ray = new T.Raycaster(camera.position, dir.normalize(), walkLens.near, end);
        expect(ray.intersectObjects(scene.children, false)).toHaveLength(0);
    }
});
