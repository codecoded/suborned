import { test, expect } from "bun:test";
import * as T from "three";
import { batch, paint } from "./kit.js";
import { finish } from "./architectural-finishes.js";
import { stationFurniture, stations } from "./skytrain-route.js";
import { canStand, network, pt } from "./plan.js";
import { cafeMass, insideCafe, tables } from "./cafe-plan.js";
import { cornerCafe } from "./corner-cafe.js";
import { streetDining } from "./street-dining.js";
import { raisedEntrances } from "./raised-frontages.js";
import { terraces, streetHeight, rocketCrossings, southPlot } from "./terraces.js";
import { createCell } from "./cell.js";
import { crossingKeeper } from "./crossing.js";

function model(build) {
    const scene = new T.Scene(),
        k = batch(scene);
    build(k);
    k.finish();
    scene.updateMatrixWorld(true);
    return scene;
}
const down = (scene, x, y, z, far) =>
    new T.Raycaster(new T.Vector3(x, y, z), new T.Vector3(0, -1, 0), 0.001, far).intersectObjects(scene.children);

test("dyed and ivory awning panels use continuous cloth coordinates across the fold", () => {
    const scene = new T.Scene();
    const kit = batch(scene, true, true);
    kit.section("cafe");
    cornerCafe(kit, cafeMass, true);
    kit.finish();
    const colours = new Set(), pigment = new T.Color();
    let hasCoping = false, hasFlap = false;
    scene.traverse(part => {
        if (!part.isMesh) return;
        const { finish: grade, position, color, uv } = part.geometry.attributes;
        for (let i = 0; i < grade.count; i++) {
            const kind = grade.getX(i);
            if (kind === finish.porcelain) hasCoping = true;
            if (kind !== finish.canvas) continue;
            colours.add(pigment.fromBufferAttribute(color, i).getHex());
            expect(uv.getY(i)).toBeLessThanOrEqual(-2);
            expect(uv.getX(i)).toBeGreaterThanOrEqual(0);
            if (Math.abs(position.getY(i) - 3.88) < .001) {
                hasFlap = true;
                expect(uv.getY(i)).toBeLessThan(-3.15);
            }
        }
    });
    expect(colours).toEqual(new Set([paint.cap, 0xb6352f]));
    expect(hasCoping && hasFlap).toBe(true);
});

test("platform seats and canopy posts have separate footprints and leave the boarding aisle free", () => {
    for (const station of stations) {
        const furniture = stationFurniture.filter(item => Math.abs(item.z - station.z) < 10);
        const seats = furniture.filter(item => item.bench);
        const posts = furniture.filter(item => !item.bench);
        expect(seats.length).toBe(2);
        expect(posts.length).toBe(4);
        for (const seat of seats) {
            for (const post of posts) expect(Math.abs(post.x - seat.x)).toBeGreaterThan(1.48 + .26 + .5);
            expect(canStand(seat.x, seat.z, 2)).toBe(false);
            expect(canStand(seat.x, station.at.z, 2)).toBe(true);
        }
    }
});

test("the October café's re-entrant street court is open to the sky, with tables and chairs on the pavement", () => {
    const cafe = model((k) => cornerCafe(k, cafeMass)),
        patio = model(streetDining);
    expect(insideCafe(-71, -14)).toBe(false);
    expect(insideCafe(-71, -1.4)).toBe(true);
    expect(down(cafe, -71, 20, -14, 21)).toHaveLength(0);
    expect(down(cafe, -71, 20, -1.4, 21).length).toBeGreaterThan(0);
    expect(tables.length).toBe(8);
    for (const t of tables) {
        expect(insideCafe(t.x, t.z)).toBe(false);
        expect(canStand(t.x, t.z, 0)).toBe(false);
        expect(down(patio, t.x, 0.91, t.z, 0.22).length).toBeGreaterThan(0);
        for (const c of t.chairs) {
            expect(insideCafe(c.x, c.z)).toBe(false);
            expect(canStand(c.x, c.z, 0)).toBe(false);
            expect(down(patio, c.x, 0.68, c.z, 0.23).length).toBeGreaterThan(0);
        }
    }
    for (let x = -76; x <= -65; x += 0.4)
        for (const dz of [-0.9, 0, 0.9]) expect(canStand(x, cafeMass.doorZ + dz, 0)).toBe(true);
});

test("every stair has a real tread at the sampled walking height and a supported landing", () => {
    const env = model(raisedEntrances);
    for (const terrace of terraces) {
        for (const {
            rect: [x, z, w, d],
            h,
        } of terrace.treads) {
            const px = x + w / 2,
                pz = z + d / 2;
            const hit = down(env, px, h + 0.2, pz, 0.23);
            expect(hit.length).toBeGreaterThan(0);
            expect(hit[0].point.y).toBeCloseTo(h, 2);
            expect(Math.abs(streetHeight(px, pz) - h)).toBeLessThan(0.09);
        }
    }
});

test("the squad climbs to all three terraces and can reach Rocket Market by either street crossing", () => {
    for (const [index, place] of [pt(0, -2), pt(-69, -26), pt(-74, 27)].entries()) {
        const cell = createCell(network());
        expect(cell.order(place)).toBe(true);
        let climbed = false;
        for (let i = 0; i < 8000 && cell.agents.some((a) => a.path.length); i++) {
            cell.tick(1 / 60, true);
            for (const a of cell.agents)
                if (a.level === 0 && !a.ride && !a.departure) {
                    expect(a.y).toBeCloseTo(streetHeight(a.x, a.z), 4);
                    if (a.y > 0.08 && a.y < terraces[index].h - 0.05) climbed = true;
                }
        }
        expect(climbed).toBe(true);
        expect(cell.agents.every((a) => !a.path.length && Math.abs(a.y - terraces[index].h) < 0.001)).toBe(true);
    }
    for (const [i, [left, , w]] of rocketCrossings.entries()) {
        const other = rocketCrossings[1 - i][0] + w / 2;
        const grid = network(
            (x, z, l) => canStand(x, z, l) && !(l === 0 && Math.abs(x - other) < 3 && z > 6 && z < southPlot[1]),
            [],
        );
        const path = grid.route(pt(-63, -8), pt(-74, 27));
        expect(path.at(-1)).toEqual(pt(-74, 27));
        expect(path.some((q) => q.z === 12 && Math.abs(q.x - left - w / 2) < 2.5)).toBe(true);
    }
});

test("pedestrians wait for the rear of the tram and approaching traffic yields until the crossing clears", () => {
    const gate = crossingKeeper();
    gate.vehicles([], -70);
    expect(gate.mayEnter(-70, 6, -70, 6.2, 0)).toBe(false);
    gate.pedestrians([], []);
    expect(gate.clearToMove(-70, -69.8, 9.45, 10.56)).toBe(true);
    expect(gate.clearToMove(-64.82, -65.04, 15, 2.12)).toBe(false);
    gate.vehicles([], 0);
    expect(gate.mayEnter(-70, 6, -70, 6.2, 0)).toBe(true);
    gate.pedestrians([{ x: -70, z: 14, level: 0 }], []);
    expect(gate.clearToMove(-64.82, -65.04, 15, 2.12)).toBe(false);
    gate.pedestrians([], []);
    expect(gate.clearToMove(-64.82, -65.04, 15, 2.12)).toBe(true);
});
