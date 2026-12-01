import { expect, test } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { infrastructure } from "./decks.js";
import { stairFlight } from "./stair-flight.js";
import { civic, lifts, walkways, heights, contains, network, canStand, pt, links, stairs, sites } from "./plan.js";
import { outerPrecincts } from "./rail-precincts.js";
import { cabinPoint } from "./landings.js";
import { createCell } from "./cell.js";
import { cafeMass } from "./cafe-plan.js";
import { frontages } from "./street-buildings.js";

function build(fn) {
    const scene = new T.Scene(),
        kit = batch(scene);
    fn(kit);
    kit.finish();
    scene.updateMatrixWorld(true);
    return scene;
}

test("a public flight has level treads above a continuous soffit and raised stringers", () => {
    const run = 22, rise = heights[1], width = 2.8;
    const flight = new T.Mesh(stairFlight(run, rise, width));
    const count = Math.ceil(rise / 0.185);
    const ray = new T.Raycaster();
    function heightAt(t, z, up) {
        ray.set(new T.Vector3((t - 0.5) * run, up ? -rise : rise, z), new T.Vector3(0, up ? 1 : -1, 0));
        return ray.intersectObject(flight)[0].point.y;
    }
    for (let i = 0; i < count; i++) {
        const tread = rise * ((i + 0.5) / count - 0.5);
        for (const part of [0.05, 0.95]) {
            const t = (i + part) / count, incline = (t - 0.5) * rise;
            expect(heightAt(t, 0, false)).toBeCloseTo(tread, 4);
            expect(heightAt(t, 0, true)).toBeCloseTo(incline - 0.46, 4);
            for (const side of [-1, 1]) {
                expect(heightAt(t, side * (width / 2 - 0.04), false)).toBeGreaterThan(tread);
            }
        }
    }
});

test("every lift stands outside every passing walkway and has an unrailed threshold at each stop", () => {
    const site = build(infrastructure);
    for (const lift of lifts) {
        const s = lift.shaft;
        for (let i = 1; i <= lift.stops.at(-1); i++) {
            for (const [x, z, w, d] of walkways[i]) {
                const centreGap = Math.hypot(Math.max(x - s.x, 0, s.x - x - w), Math.max(z - s.z, 0, s.z - z - d));
                expect(centreGap - s.r).toBeGreaterThan(3);
            }
        }
        for (const level of lift.stops) {
            expect(canStand(lift.x, lift.z, level)).toBe(true);
            if (level === 0) continue;
            expect(walkways[level].some((r) => contains(r, lift.x, lift.z))).toBe(false);
            for (const span of [-0.7, 0, 0.7]) {
                // Head and both handrail heights must be clear right through
                // the gate, curved sleeve and cabin opening.
                const start = cabinPoint(lift, span, 3.5);
                for (const above of [0.34, 0.96, 1.55]) {
                    const ray = new T.Raycaster(
                        new T.Vector3(start.x, heights[level] + above, start.z),
                        new T.Vector3(-lift.nx, 0, -lift.nz),
                        0.01,
                        2.55,
                    );
                    expect(ray.intersectObjects(site.children)).toHaveLength(0);
                }
                // Continuously supported from the cabin sill to the main corridor.
                for (let f = 1.23; f <= 6.55; f += 0.22) {
                    const q = cabinPoint(lift, span, f);
                    const ray = new T.Raycaster(
                        new T.Vector3(q.x, heights[level] + 0.27, q.z),
                        new T.Vector3(0, -1, 0),
                        0.005,
                        0.45,
                    );
                    expect(ray.intersectObjects(site.children).length).toBeGreaterThan(0);
                }
            }
        }
    }
});

test("the ticket frontage is clear and the roof walk has a continuous rail past the old landing", () => {
    const scene = build(infrastructure);
    const ray = (from, direction, length) => new T.Raycaster(from, direction, .001, length).intersectObjects(scene.children);
    for (const x of [-50, -48.65, -47, -46]) {
        expect(canStand(x, 1, 0)).toBe(true);
        expect(canStand(x, 1, 2)).toBe(false);
        expect(ray(new T.Vector3(x, .08, 1), new T.Vector3(0, 1, 0), 30)).toHaveLength(0);
    }
    const [x, , w] = civic.buildings.find(b => b.name === "quay_house").rect;
    const centre = x + w / 2, width = civic.decks[1][2];
    for (const z of [-4, 0, 1, 2, 4]) {
        expect(canStand(centre, z, 2)).toBe(true);
        const rail = ray(new T.Vector3(centre, heights[2]+.96, z), new T.Vector3(-1, 0, 0), width)[0];
        expect(rail?.point.x).toBeCloseTo(centre-width/2+.065, 1);
    }
    const grid = network();
    const counter = pt(-49, -2), roof = pt(centre, 0, 2);
    expect(grid.route(counter, roof)?.length).toBeGreaterThan(0);
    expect(grid.route(roof, sites.find(s => s.name === "Rocket Market station").at)?.length).toBeGreaterThan(0);
});

test("the four cell members ride each side lift up and down through its own doorway", () => {
    for (const lift of lifts) {
        // Isolate this transfer so a different lift cannot conceal an invalid stop.
        const grid = network(
                canStand,
                links.filter((e) => e.name === lift.name),
            ),
            cell = createCell(grid, null, outerPrecincts.find((r) => r.lift.name === lift.name)?.exit);
        const stop = lift.stops.at(-1);
        for (const level of [stop, 0]) {
            expect(cell.order(pt(lift.x, lift.z, level))).toBe(true);
            const boarded = new Set(),
                cars = new Set();
            for (let i = 0; i < 100 * 60; i++) {
                cell.tick(1 / 60, true);
                cell.agents.forEach((a) => {
                    if (!a.ride) return;
                    cars.add(a.ride.car.site);
                    boarded.add(a.name);
                });
                if (i > 1 && cell.agents.every((a) => a.level === level && !a.path.length && !a.ride)) break;
            }
            expect([...cars]).toEqual([lift]);
            expect(boarded.size).toBe(4);
            expect(cell.agents.every((a) => a.level === level && !a.ride && !a.path.length)).toBe(true);
        }
    }
});

test("the three-storey café fits its original footprint and clears its door, galleries and arcade stair", () => {
    const site = build((k) => frontages(k, [cafeMass]));
    const box = new T.Box3().setFromObject(site, true),
        size = box.getSize(new T.Vector3());
    expect(cafeMass.rect[2]).toBeCloseTo(11.3, 2);
    expect(cafeMass.rect[3]).toBeCloseTo(22, 2);
    // The striped awning projects 1.05 m outside the ground-floor walls.
    expect(size.x).toBeCloseTo(cafeMass.rect[2] + 2.1, 1);
    expect(size.z).toBeCloseTo(cafeMass.rect[3] + 2.1, 1);
    expect(box.max.y).toBeCloseTo(16.8, 3);
    const door = sites.find((s) => s.name === "Café door").at;
    expect(network().route(sites[0].at, door)?.at(-1)).toEqual(door);
    const doorRay = new T.Raycaster(new T.Vector3(door.x, 1.6, door.z), new T.Vector3(-1, 0, 0), 0.001, 4.6);
    expect(doorRay.intersectObjects(site.children).every(hit=>hit.distance>3)).toBe(true);
    for (const r of walkways[1]) {
        const [x, z, w, d] = r;
        expect(x + w <= box.min.x || x >= box.max.x || z + d <= box.min.z || z >= box.max.z).toBe(true);
    }
    const stair = stairs.find((f) => f.name === "Arcade stair");
    expect(box.min.x - (stair.a.x + stair.width / 2)).toBeGreaterThan(0.6);
});
