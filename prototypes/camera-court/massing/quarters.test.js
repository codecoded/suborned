import { expect, test } from "bun:test";
import * as T from "three";
import { batch, floorFinish } from "./kit.js";
import { radiogram } from "./broadcast-quarter.js";
import { lidoArchitecture } from "./tidal-quarter.js";
import { zephyrArchitecture } from "./zephyr-hall.js";
import { quarterFrontages } from "./quarter-frontages.js";
import { districtInterests } from "./quarter-interests.js";
import { infrastructure } from "./decks.js";
import { stationCourts } from "./station-courts.js";
import { network, canStand, links, heights } from "./plan.js";
import { quarters, broadcast, tidal, zephyr, ferryBerth, pools } from "./three-districts.js";
import { outerPrecincts } from "./rail-precincts.js";
import { positionWalkCamera, walkLens } from "./view.js";
import { surveyCamera, surveyBounds } from "./survey-camera.js";

test("both public stairs in each quarter offer an independent route to its upper address", () => {
    for (const d of quarters) {
        const upper = d.places.find((p) => p.at.level === 1).at;
        for (const stair of d.stairs) {
            const grid = network(
                canStand,
                links.filter(
                    (l) =>
                        !outerPrecincts.some((r) => r.lift.name === l.name) && (!d.stairs.includes(l) || l === stair),
                ),
            );
            const walk = grid.route(d.entry, upper);
            expect(walk?.at(-1)).toEqual(upper);
            expect(walk).toContainEqual(stair.b);
        }
    }
    const grid = network(),
        r = outerPrecincts.find((r) => r.quarter === zephyr);
    const gallery = zephyr.places.find((p) => p.at.level === 1);
    const fromTrain = grid.route(r.stop.at, gallery.at);
    expect(fromTrain.at(-1)).toEqual(gallery.at);
    expect(fromTrain.every((p) => p.level === 1 || p.level === 3)).toBe(true);
});
test("the modeled bathing basins, public rotunda and rocket ferry agree with the walking plan", () => {
    const scene = new T.Scene(),
        k = batch(scene);
    for (const build of [radiogram, lidoArchitecture, zephyrArchitecture, quarterFrontages, infrastructure, stationCourts]) build(k);
    k.finish();
    districtInterests(scene);
    scene.updateMatrixWorld(true);
    const cast = (d, x, y, z, dir, far) => {
        const at = d.where([x, z]);
        return new T.Raycaster(new T.Vector3(at.x, y, at.z), new T.Vector3(...dir), 0, far).intersectObjects(
            scene.children,
        );
    };
    // The near bath carries the crest by the pedestrian entrance. Its sloping screen
    // projection still addresses the full width of the ring from a single pair of triangles.
    for (const [id, cx, cz, scale] of [[0,-5,-1,1.14],[1,8,15.2,1.216]]) {
        const rim = pools[id].map(([x,z]) => [cx+(x-cx)*scale,cz+(z-cz)*scale]);
        const toEntry = ([x,z]) => Math.hypot(x+tidal.origin[0]-tidal.entry.x,z+tidal.origin[1]-tidal.entry.z);
        const i = rim.reduce((best,point,k) => toEntry(point)<toEntry(rim[best]) ? k : best,0);
        const next=pools[id][(i+1)%rim.length], point=pools[id][i];
        const halfway=(scale+1.093)*.5;
        const x=cx+((point[0]+next[0])*.5-cx)*halfway, z=cz+((point[1]+next[1])*.5-cz)*halfway;
        const [hit]=cast(tidal,x,.3,z,[0,-1,0],.28);
        expect(hit.uv.x).toBeCloseTo(floorFinish.poolBorder.floorDetail+.125,2);
        if (id===1) expect(Math.abs(hit.uv.y)).toBeLessThan(1.);
        else expect(hit.uv.y).toBeGreaterThan(100.);
    }
    // The pathfinder and the rendered street must both open the former pier sites.
    const crossings = [
        [-89.96, -8.5], [-83.3, 5], [-50.5, 5], [-42.8, -12.5],
        [broadcast.origin[0] - 5, broadcast.origin[1] - 10.6],
        [tidal.origin[0] + 13, tidal.origin[1] - 18],
        [zephyr.origin[0] + 12.9, zephyr.origin[1]],
    ];
    for (const r of outerPrecincts) {
        const side = r.stop.inward, rear = r.plot[1] + (side > 0 ? r.plot[3] : 0);
        crossings.push([r.exit.x + 8.5, rear - side * 1.75]);
    }
    for (const [x, z] of crossings) {
        expect(canStand(x, z, 0)).toBe(true);
        const ray = new T.Raycaster(new T.Vector3(x - 1.2, 1.5, z), new T.Vector3(1, 0, 0), 0, 2.4);
        expect(ray.intersectObjects(scene.children)).toHaveLength(0);
    }
    const pier = zephyr.where([12.9, 11.3]);
    expect(canStand(pier.x, pier.z, 0)).toBe(false);
    expect(cast(zephyr, 10.5, 1.5, 11.3, [1, 0, 0], 4).length).toBeGreaterThan(0);
    for (const [x, z] of [
        [-5, -1],
        [8, 15.2],
    ]) {
        const at = tidal.where([x, z]);
        expect(canStand(at.x, at.z, 0)).toBe(false);
        expect(cast(tidal, x, 1, z, [0, -1, 0], 2)[0].point.y).toBeCloseTo(-0.17, 2);
    }
    // Stations and galleries cross the district in height; the nave and doorway must stay open at head height.
    expect(cast(tidal, 18, 1.62, -2, [0, 0, -1], 7)).toHaveLength(0);
    expect(cast(zephyr, 0, 1.62, -16, [0, 0, 1], 28)).toHaveLength(0);
    const underFerry = cast(zephyr, 0, 1.62, 0, [0, 1, 0], 30)[0].point.y;
    expect(underFerry).toBeGreaterThan(7);
    expect(underFerry).toBeLessThan(9);
    // Board across the real side door. The next window bay is still glazed.
    for (const y of [0.15, 1.0, 1.85])
        expect(cast(zephyr, 2.9, heights[1] + y, ferryBerth.doorZ, [-1, 0, 0], 6.05)).toHaveLength(0);
    expect(cast(zephyr, 2, heights[1] + 1.6, 2.45, [-1, 0, 0], 1.8).length).toBeGreaterThan(0);
    const saloon = zephyr.places.find((p) => p.name === "Passenger saloon").at;
    const route = network().route(zephyr.entry, saloon);
    expect(route?.at(-1)).toEqual(saloon);
    for (const x of [ferryBerth.x, -0.4, 1.2, 3.4]) {
        const surfaces = cast(zephyr, x, heights[1] + 0.2, ferryBerth.doorZ, [0, -1, 0], 0.4);
        expect(surfaces[0]?.point.y).toBeCloseTo(heights[1], 2);
        const inside = x < ferryBerth.x + ferryBerth.cabinFloor.width / 2;
        expect(surfaces[0].object.name.split("__")[0]).toBe(inside ? "floorwork" : "pavers");
        if (inside) expect(surfaces[0].uv.x).toBeCloseTo(floorFinish.linoleum.floorDetail);
    }
    for (const d of quarters) {
        const p = d.places.find((p) => p.at.level === 1).at;
        const hits = cast(d, p.x - d.origin[0], heights[1] + 0.4, p.z - d.origin[1], [0, -1, 0], 0.6);
        expect(hits[0]?.point.y).toBeCloseTo(heights[1], 2);
    }
});
test("the three local displays can be requested again after exploring or waiting", () => {
    const displays = districtInterests(new T.Scene());
    for (const d of quarters) {
        const a = d.where(d.mark.at);
        expect(displays.prompt(a)).toBe(d.mark.verb);
        expect(displays.speak(a)).toBe(d.mark.reply);
        expect(displays.active()).toContain(d.id);
        expect(displays.prompt({ ...a, level: 1 })).toBe("");
        displays.step(60);
        if (d === zephyr) {
            expect(displays.active()).toContain(d.id);
            expect(displays.prompt(a)).toBe(d.mark.dimVerb);
            expect(displays.speak(a)).toBe(d.mark.dimReply);
            displays.step(2);
        }
        expect(displays.active()).not.toContain(d.id);
        expect(displays.speak(a)).toBe(d.mark.reply);
    }
    expect(displays.speak({ x: 0, z: 0, level: 0 })).toBe("");
});
test("panning pins the grabbed pavement to the cursor and a landmark visit can return to the original play lens", () => {
    const camera = new T.PerspectiveCamera(walkLens.fov, 1.5, 0.16, 1350),
        aim = new T.Vector3(-52, 1.12, -200);
    const view = { yaw: 37, pitch: 30, distance: 24, follow: true, map: false, atlas: false },
        map = { pan: () => {} };
    const controls = surveyCamera(
        camera,
        view,
        aim,
        map,
        (b) => (view.follow = b),
        () => ({ width: 900, height: 600, floor: 0 }),
    );
    positionWalkCamera(camera, aim, view);
    const ray = new T.Raycaster();
    ray.setFromCamera(new T.Vector2(0, -0.66), camera);
    const grabbed = ray.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0)), new T.Vector3());
    controls.pan(44, -29, 494, 469);
    positionWalkCamera(camera, aim, view);
    const screen = grabbed.project(camera);
    expect((screen.x + 1) * 450).toBeCloseTo(494, 4);
    expect((1 - screen.y) * 300).toBeCloseTo(469, 4);
    expect(view.follow).toBe(false);
    controls.look(broadcast.camera);
    const tick = (sec, keys = new Set()) => {
        for (let t = 0; t < sec; t += 1 / 60) controls.step(1 / 60, keys);
    };
    tick(2);
    expect(aim.distanceTo(new T.Vector3(...broadcast.camera.focus))).toBeLessThan(0.001);
    controls.look(zephyr.camera);
    tick(0.15);
    controls.pan(3, 5);
    const interrupted = aim.clone();
    tick(2);
    expect(aim.distanceTo(interrupted)).toBe(0);
    view.follow = true;
    controls.resume();
    tick(2);
    expect([view.yaw, view.pitch, view.distance]).toEqual([37, 30, 24]);
    tick(15, new Set(["a"]));
    expect(aim.x).toBeGreaterThanOrEqual(surveyBounds[0]);
    expect(aim.z).toBeLessThanOrEqual(surveyBounds[3]);
});
