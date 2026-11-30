import { expect, test } from "bun:test";
import { Raycaster, Scene, Vector3 } from "three";
import { batch, paint } from "./kit.js";
import { grip } from "./transit-trim.js";
import { railPost } from "./public-railing.js";
import { liftCar, liftFrame } from "./lift-fittings.js";
import { heights, lifts } from "./plan.js";
import { raisedEntrances } from "./raised-frontages.js";
import { terraces } from "./terraces.js";

test("the repeated nickel pressing retains a real through-eye within 44 triangles", () => {
    const scene=new Scene(), k=batch(scene);
    railPost(k,0,0,0,1,1,0);
    k.finish();
    const mesh=scene.children[0];
    expect(mesh.geometry.attributes.position.count/3).toBeLessThanOrEqual(44);
    const ray=(x,y)=>new Raycaster(new Vector3(x,y,1),new Vector3(0,0,-1)).intersectObject(mesh);
    expect(ray(.012,.89)).toHaveLength(0);
    expect(ray(0,.38).length).toBeGreaterThan(0);
});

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

test("the Exchange roof and moving car sample gold, with a silver globe on the crown", () => {
    const lift = lifts.find(site => site.name === "Exchange");
    const scene = new Scene(), kit = batch(scene);
    liftFrame(kit, lift, heights);
    kit.finish();
    const metal = scene.children.filter(mesh => mesh.name.startsWith("hardware__"));
    const { x, z } = lift.shaft, above = heights[lift.stops.at(-1)] + 6;
    const down = new Vector3(0, -1, 0);
    function pigment(meshes, start, direction) {
        const hit = new Raycaster(start, direction).intersectObjects(meshes)[0];
        const { data, width, height } = hit.object.material.map.image;
        const i = 4 * (Math.floor(hit.uv.y * height) * width + Math.floor(hit.uv.x * width));
        return Array.from(data.slice(i, i + 4));
    }
    const roof = pigment(metal, new Vector3(x + .8, above, z), down);
    const car = pigment([liftCar()], new Vector3(0, .32, 2), new Vector3(0, 0, -1));
    for (const [red, green, blue, metalness] of [roof, car]) {
        expect(red).toBeGreaterThan(green * 1.2);
        expect(green).toBeGreaterThan(blue * 1.5);
        expect(metalness).toBeGreaterThan(205);
    }
    const [r, g, b, polish] = pigment(metal, new Vector3(x, above, z + .1), down);
    expect(Math.max(r,g,b) - Math.min(r,g,b)).toBeLessThan(12);
    expect(polish).toBe(255);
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
