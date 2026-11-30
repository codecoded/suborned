import { expect, test } from "bun:test";
import { Raycaster, Scene, Vector3 } from "three";
import { batch, paint } from "./kit.js";
import { grip } from "./transit-trim.js";
import { liftCar } from "./lift-fittings.js";
import { raisedEntrances } from "./raised-frontages.js";
import { terraces } from "./terraces.js";

test("painted stone and a two-coupling rail retain their own finishes in one sector draw", () => {
    const scene = new Scene(), k = batch(scene, true);
    k.block(3, .3, 3, 5.2, .6, .3, paint.stone);
    k.rod([.4, 1, 3], [5.6, 1, 3], .06, paint.metal, grip(5.2));
    k.finish();
    expect(scene.children).toHaveLength(1);
    const mesh = scene.children[0], uv = mesh.geometry.attributes.uv;
    expect(mesh.name).toStartWith("hardware__");
    const tagged = [], plain = [];
    for (let i = 0; i < uv.count; i += 3) {
        const triangle = [i, i + 1, i + 2].map(j => uv.getY(j) >= 0);
        expect(triangle.every(tag => tag === triangle[0])).toBe(true);
        for (let j = i; j < i + 3; j++) (triangle[0] ? tagged : plain).push(uv.getX(j));
    }
    expect(plain.length).toBeGreaterThan(0);
    expect(Math.min(...tagged)).toBeCloseTo(0);
    expect(Math.max(...tagged)).toBeCloseTo(2);
});

test("the shared car has a clear boarding opening below the roof and an enclosed rear skirt", () => {
    const car = liftCar();
    const ray = new Raycaster(new Vector3(0, .3, 2), new Vector3(0, 0, -1), 0, 4);
    const hits = ray.intersectObject(car);
    expect(hits.length).toBeGreaterThan(0);
    expect(hits.every(hit => hit.point.z < -1.1)).toBe(true);
    expect(car.geometry.groups).toHaveLength(0);
});

test("each raised stair grip meets the landing rail height at its shoulder", () => {
    const bars = [];
    raisedEntrances({ block() {}, put() {}, rod(a, b) { bars.push([a, b]); } });
    for (const t of terraces) {
        for (const wall of t.walls.filter(w => w.flight)) {
            const rail = bars.find(([a, b]) => a[0] === wall.ax && a[2] === wall.az && b[0] === wall.bx && b[2] === wall.bz);
            expect(rail[1][1]).toBeCloseTo(t.h + .89);
        }
    }
});
