import { test, expect } from "bun:test";
import * as T from "three";
import { network, canStand, pt, heights } from "./plan.js";
import { gardenSites, apronCrossings, nave } from "./orbit-plan.js";
import { gardenErrand } from "./garden-life.js";
import { batch } from "./kit.js";
import { palmHouse } from "./palm-house.js";
import { infrastructure } from "./decks.js";
import { crossingKeeper } from "./crossing.js";

test("either Apron crossing reaches all three venues when the opposite crossing closes", () => {
    for (const [, z, , depth] of apronCrossings) {
        const g = network(
            (x, y, l) => l === 0 && canStand(x, y, l) && !(x > 16 && x < 28 && y >= z && y <= z + depth),
            [],
        );
        for (const site of gardenSites.slice(0, 3)) {
            const route = g.route(pt(14, -13), site.at);
            expect(route?.at(-1)).toEqual(site.at);
            expect(route.some((p) => p.x === 22 && (p.z < z || p.z > z + depth))).toBe(true);
        }
    }
    expect(canStand(22, -15, 0)).toBe(false);
    expect(canStand(48, -2, 0)).toBe(false);
});
test("a squad fits through both axial portals of the Palm House and along its upper catwalk", () => {
    const scene = new T.Scene(),
        k = batch(scene);
    palmHouse(k);
    infrastructure(k);
    k.finish();
    scene.updateMatrixWorld(true);
    const ray = new T.Raycaster();
    for (const [level, cz] of [
        [0, nave.z],
        [1, -15],
    ]) {
        for (const offset of [-0.7, 0, 0.7]) {
            const z = cz + offset,
                low = heights[level];
            for (let x = 65; x <= 89; x++) expect(canStand(x, z, level)).toBe(true);
            for (const y of [0.28, 1, 1.75]) {
                ray.set(new T.Vector3(65, low + y, z), new T.Vector3(1, 0, 0));
                ray.far = 24;
                expect(ray.intersectObjects(scene.children)).toHaveLength(0);
            }
        }
    }
});
test("traffic yields on the new cross street and clears before pedestrians enter", () => {
    const c = crossingKeeper(),
        z = apronCrossings[0][1]+apronCrossings[0][3]/2;
    c.vehicles([{ x: 25, z }], -57);
    expect(c.mayEnter(16, z, 16.1, z, 0)).toBe(false);
    c.pedestrians([], []);
    expect(c.clearToMove(25, 25, z-5.05, 2.12, z-4.85)).toBe(false);
    expect(c.clearToMove(25, 25, z, 2.12, z - 0.2)).toBe(true);
    c.vehicles([], 0);
    expect(c.mayEnter(28, z, 27.9, z, 0)).toBe(true);
    c.pedestrians([{ x: 22, z, level: 0 }], []);
    expect(c.clearToMove(19, 19, z+5.05, 2.12, z+4.85)).toBe(false);
    expect(c.mayEnter(16, z, 16.1, z, 1)).toBe(true);
});
test("the usher contacts the Post and the gardener delivers the flowers while the cell is elsewhere", () => {
    const g = network(),
        errand = gardenErrand(g),
        [usher, , gardener] = errand.workers;
    const visit = { x: 45, z: -26, level: 0 };
    // Approach the ticket booth inside the foyer.
    visit.x = 41;
    for (let i = 0; i < 900; i++) errand.tick(0.1);
    expect(errand.stage).toBe("ready");
    expect(errand.prompt({ ...visit, level: 1 })).toBe("");
    expect(errand.speak(visit)).toContain("slip");
    expect(errand.speak(visit)).toBe("");
    const seen = new Set();
    for (let i = 0; i < 1800; i++) {
        errand.tick(0.05);
        seen.add(errand.stage);
        expect(g.walkable(usher.x, usher.z)).toBe(true);
        expect(g.walkable(gardener.x, gardener.z)).toBe(true);
        if (errand.stage === "tube") expect(Math.hypot(usher.x - 48, usher.z + 5)).toBeLessThan(0.01);
        if (errand.stage === "foyer") expect(Math.hypot(gardener.x - 38, gardener.z + 26)).toBeLessThan(0.02);
    }
    expect(seen).toEqual(new Set(["toPost", "tube", "delivery", "foyer", "returning", "ready"]));
    expect(errand.deliveries).toBe(1);
    expect(errand.speak(visit)).toContain("slip");
});
