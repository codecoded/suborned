import { lines } from "./city-rail.js";
import { test, expect } from "bun:test";
import * as T from "three";
import { standards } from "../../../contracts/world/harbour-district.plan.json";
import { railLength, railPeriod, stations, railPose, trainState, radius, platformHeight, upperWalk } from "./skytrain-route.js";
import { canStand, network, pt, surfaces } from "./plan.js";
import { createCell } from "./cell.js";
import { batch } from "./kit.js";
import { frontages } from "./street-buildings.js";
import { streetWall } from "./neighbour-buildings.js";
import { localTowers } from "./tower-sites.js";
import { tower } from "./towers.js";
import { infrastructure } from "./decks.js";
import { lyricCinema, pneumaticPost } from "./orbit-buildings.js";
import { palmHouse } from "./palm-house.js";
import { skytrainWorks } from "./skytrain-works.js";
import lyric from "./lyric-plan.json";
import { railPiers as civicPiers } from "./skytrain-route.js";
import { expressPiers } from "./viaduct.js";

test("the Lyric rehearsal walls and stage-door approach clear the surveyed railway feet", () => {
    const [x,z,w,d]=lyric.studios;
    const nearest=(v,low,high)=>Math.max(low,Math.min(high,v));
    for (const pier of [...civicPiers,...expressPiers]) {
        const dx=pier.x-nearest(pier.x,x,x+w), dz=pier.z-nearest(pier.z,z,z+d);
        // Includes the flared stone toe and the moulded pilasters on the stage wing.
        expect(Math.hypot(dx,dz)).toBeGreaterThan(1.78);
        expect(Math.hypot(pier.x-(x-.35),pier.z-(z-.75))).toBeGreaterThan(3.);
    }
});

function build(draw) {
    const s = new T.Scene(),
        k = batch(s);
    draw(k);
    k.finish();
    s.updateMatrixWorld(true);
    return s;
}
test("the two services keep their separation over a complete timetable and stop at platform height", () => {
    expect(radius).toBe(standards.skyrail.radiusLoop);
    expect(platformHeight).toBe(standards.skyrail.height);
    for (const s of stations) {
        const other = stations.find((next) => next !== s),
            d = (other.distance - s.distance + railLength) % railLength;
        expect(d).toBeGreaterThanOrEqual(standards.skyrail.stationSpacing[0]);
        expect(railPose(s.distance).x).toBeCloseTo(s.x, 6);
        expect(railPose(s.distance).z).toBeCloseTo(s.z, 6);
    }
    const called = new Set();
    for (let t = 0; t < railPeriod; t += 0.15) {
        const a = trainState(t),
            b = trainState(t + railPeriod / 2),
            gap = Math.abs(a.distance - b.distance);
        expect(Math.min(gap, railLength - gap)).toBeGreaterThan(29);
        const next = trainState(t + 0.01);
        expect(Math.hypot(next.x - a.x, next.z - a.z)).toBeLessThan(0.11);
        if (a.door > 0) {
            called.add(a.stop);
            expect(a.distance).toBeCloseTo(a.stop.distance, 5);
        }
    }
    expect(called.size).toBe(2);
    const a = railPose(-0.001),
        b = railPose(0.001);
    expect(Math.hypot(a.x - b.x, a.z - b.z)).toBeCloseTo(0.002, 4);
    expect(a.heading).toBeCloseTo(b.heading, 4);
});
test("the train clears surrounding roofs and all public walks, and platform gates line up with the doors", () => {
    const buildings = build((k) => {
        frontages(k);
        lyricCinema(k);
        pneumaticPost(k);
        palmHouse(k);
        streetWall(k);
        for (const t of localTowers) tower(k, t, true);
    });
    const works = build((k) => {
        skytrainWorks(k);
        infrastructure(k);
    });
    const ray = new T.Raycaster(),
        down = new T.Vector3(0, -1, 0);
    for (let d = 0; d < railLength; d += 1.3) {
        const q = railPose(d);
        for (const off of [-1.57, 0, 1.57]) {
            const x = q.x + off * q.dz,
                z = q.z - off * q.dx;
            ray.far = 230;
            ray.set(new T.Vector3(x, 195, z), down);
            expect(ray.intersectObjects(buildings.children)[0]?.point.y ?? 0).toBeLessThan(21.5);
            expect(surfaces[2].some(([a, b, w, h]) => x >= a && x <= a + w && z >= b && z <= b + h)).toBe(false);
        }
    }
    for (const s of stations)
        for (const gate of s.gates) {
            ray.far = 2.4;
            ray.set(
                new T.Vector3(gate.x, platformHeight + 0.96, s.edge + s.inward * 1.7),
                new T.Vector3(0, 0, -s.inward),
            );
            expect(ray.intersectObjects(works.children)).toHaveLength(0);
            ray.set(new T.Vector3(gate.x, platformHeight + 0.3, s.edge + s.inward * 0.33), down);
            expect(ray.intersectObjects(works.children)[0].point.y).toBeCloseTo(platformHeight, 1);
        }
});
test("the cell can ride both ways, split up and give an order to a moving passenger", () => {
    const c = createCell(network(), stations[1]);
    const until = (fn) => {
        for (let i = 0; i < 5000 && !fn(); i++) c.tick(0.033, true);
        expect(fn()).toBe(true);
    };
    expect(c.trainOffer()).toBe(stations[1]);
    expect(c.bookTrain()).toBe(true);
    until(() => c.agents.every((a) => a.trainTrip?.phase === "riding"));
    const train = c.agents[0].trainTrip.train;
    expect(c.agents.every((a) => a.trainTrip.train === train)).toBe(true);
    c.choose(0);
    const cafe = pt(-81, -8, 2);
    expect(c.order(cafe)).toBe(true);
    until(() => c.agents.every((a) => !a.trainTrip) && c.agents[0].x === cafe.x && c.agents[0].z === cafe.z);
    expect(c.agents.slice(1).every((a) => Math.abs(a.z - stations[0].at.z) < 2)).toBe(true);
    c.choose(1);
    expect(c.bookTrain()).toBe(true);
    until(() => !c.agents[1].trainTrip);
    expect(c.trainOffer()).toBe(stations[1]);
    c.choose(-1);
    expect(c.trainOffer()).toBeUndefined();
});
test("an unboarded passenger can walk away; the remaining party catches the next service", () => {
    const c = createCell(network(), stations[1]);
    c.tick(10);
    expect(c.bookTrain()).toBe(true);
    c.choose(2);
    c.order(pt(-81, -8, 2));
    expect(c.agents[2].trainTrip).toBeNull();
    for (let i = 0; i < 3600; i++) c.tick(0.033, true);
    expect(c.agents.filter((a) => a.index !== 2).every((a) => !a.trainTrip && a.z < -42)).toBe(true);
    expect([c.agents[2].x, c.agents[2].z]).toEqual([-81, -8]);
});
test("both station approaches stay connected on foot with the opposite bridge closed", () => {
    const crossings = upperWalk.filter(([, z, , d]) => z <= 3 && z + d >= 12);
    expect(crossings).toHaveLength(2);
    for (const closed of crossings) {
        const [left, , width] = closed;
        const [openLeft, , openWidth] = crossings.find(deck => deck !== closed);
        const g = network(
            (x, z, l) => l === 2 && canStand(x, z, l) && !(x >= left && x <= left + width && z > 3 && z < 12),
            [],
        );
        const path = g.route(stations[0].at, stations[1].at);
        expect(path?.at(-1)).toEqual(stations[1].at);
        expect(path.some(q => q.z === 8 && q.x >= openLeft && q.x <= openLeft + openWidth)).toBe(true);
    }
    const lower = network((x, z, l) => l === 1 && canStand(x, z, l), []);
    expect(lower.route(pt(-74, 11, 1), pt(-33, 24, 1)).at(-1)).toEqual(pt(-33, 24, 1));
});
test("commuters leave the end cars through open doors, walk the platform and catch another service", () => {
    const c = createCell(network());
    const arrived = new Set(),
        rodeAgain = new Set();
    const horizon = 2 * Math.max(...lines.map((l) => l.period));
    for (let time = 0; time < horizon && rodeAgain.size < c.commuters.length; time += 0.033) {
        c.tick(0.033);
        for (const a of c.commuters) {
            if (!a.trainTrip && a.path.length) arrived.add(a);
            if (arrived.has(a) && a.trainTrip?.phase === "riding") rodeAgain.add(a);
            if (a.trainTrip?.phase === "boarding" || a.trainTrip?.phase === "leaving")
                expect(a.trainTrip.train.door).toBeGreaterThan(0.9);
        }
    }
    expect(arrived.size).toBe(c.commuters.length);
    expect(rodeAgain.size).toBe(c.commuters.length);
});
