import { test, expect } from "bun:test";
import * as T from "three";
import { lines, civicLine, sphereLine, sunsetLine, connections, interchange, lineOf, serves } from "./city-rail.js";
import { network, office } from "./plan.js";
import { createCell } from "./cell.js";
import { outerPrecincts } from "./rail-precincts.js";
import { batch } from "./kit.js";
import { cityBuildings } from "./district.js";
import { frontages } from "./street-buildings.js";
import { lyricCinema, pneumaticPost } from "./orbit-buildings.js";
import { palmHouse } from "./palm-house.js";
import { infrastructure } from "./decks.js";
import { skytrainWorks } from "./skytrain-works.js";

test("each interurban calls both ways and only boards passengers travelling in its direction", () => {
    for (const line of [sphereLine, sunsetLine]) {
        for (const call of line.legs) {
            const t = line.state(call.start + 1.4),
                s = call.from;
            expect(t.door).toBe(1);
            expect([t.x, t.z, t.y]).toEqual([s.x, s.z, line.height]);
            expect(serves(t, s, call.to)).toBe(true);
            for (const other of line.stops.filter((x) => (x.distance - s.distance) * call.sign < 0))
                expect(serves(t, s, other)).toBe(false);
            expect(line.state(call.start + line.period + 1.4).stop).toBe(s);
            expect(line.pose(s.distance - 12).z).toBeCloseTo(s.z);
            expect(line.pose(s.distance + 12).z).toBeCloseTo(s.z);
        }
        let last = line.state(0);
        for (let step = 0.2; step < line.period; step += 0.2) {
            const next = line.state(step);
            expect(Math.hypot(next.x - last.x, next.z - last.z)).toBeLessThan(4.41);
            if (next.door) expect(next.stop).toBeDefined();
            last = next;
        }
    }
});
test("the entire cell can change trains at all three interchanges and complete the city circuit", () => {
    const cell = createCell(network(), civicLine.stops[1]);
    const until = (predicate, seconds) => {
        for (let t = 0; t < seconds && !predicate(); t += 0.09) cell.tick(0.09, true);
        expect(predicate()).toBe(true);
    };
    function ride(to) {
        expect(cell.bookTrain(to)).toBe(true);
        until(() => cell.agents.every((a) => a.trainTrip?.phase === "riding"), 200);
        expect(new Set(cell.agents.map((a) => a.trainTrip.train)).size).toBe(1);
        until(() => cell.trainOffer() === to, 160);
    }
    function walkChange() {
        const other = interchange(cell.trainOffer()),
            old = cell.agents.map((a) => [a.x, a.y, a.z]);
        expect(cell.transfer()).toBe(other);
        expect(cell.agents.map((a) => [a.x, a.y, a.z])).toEqual(old);
        expect(cell.agents.every((a) => a.path.length > 0)).toBe(true);
        until(() => cell.trainOffer() === other, 65);
    }
    ride(civicLine.stops[0]);
    walkChange();
    ride(sphereLine.stops.at(-1));
    walkChange();
    ride(sunsetLine.stops[0]);
    walkChange();
    expect(cell.trainOffer()).toBe(civicLine.stops[1]);
    expect(cell.commuters.some((a) => a.changes > 1 && a.visits > 1)).toBe(true);
});
test("the station districts have actual walking transfers, street exits and no walking shortcut across the map", () => {
    const grid = network();
    for (const [a, b] of connections) {
        const path = grid.route(a.at, b.at);
        expect(path.at(-1)).toEqual(b.at);
        expect(path.some((p) => p.level !== a.at.level)).toBe(a.at.level !== b.at.level);
    }
    for (const r of outerPrecincts) {
        expect(grid.route(r.stop.at, r.exit).at(-1)).toEqual(r.exit);
        for (const site of r.places || []) expect(grid.route(r.stop.at, site.at).at(-1)).toEqual(site.at);
        expect(grid.route(civicLine.stops[0].at, r.exit)).toBeNull();
    }
});
function geometry(make) {
    const scene = new T.Scene(),
        k = batch(scene);
    make(k);
    k.finish();
    scene.updateMatrixWorld(true);
    return scene.children.map((o) => [new T.Box3().setFromObject(o), o]);
}
test("the city viaducts clear the built neighbourhoods and pass below the opening in the Crown Avenue arch", () => {
    const boxes = geometry((k) => {
        cityBuildings(k);
        frontages(k);
        lyricCinema(k);
        pneumaticPost(k);
        palmHouse(k);
    });
    const arch = office.landmarks.find((m) => m.mesh === "AvenueArch"),
        ray = new T.Raycaster(),
        down = new T.Vector3(0, -1, 0);
    let underArch = 0;
    for (const line of lines.slice(1))
        for (let dist = 0; dist <= line.length; dist += 1.4) {
            const p = line.pose(dist);
            for (const off of [-1.8, 0, 1.8]) {
                const x = p.x + off * p.dz,
                    z = p.z - off * p.dx;
                const meshes = boxes
                    .filter(([b]) => x >= b.min.x && x <= b.max.x && z >= b.min.z && z <= b.max.z && b.max.y > 33.4)
                    .map((a) => a[1]);
                ray.set(new T.Vector3(x, 510, z), down);
                const top = ray.intersectObjects(meshes)[0]?.point.y || 0;
                if (top < 33.4) continue;
                expect(Math.abs(z - arch.at[1])).toBeLessThan(4.3);
                for (const y of [33.4, 39.1])
                    expect(Math.hypot(x - arch.at[0], y - arch.height * 0.5)).toBeLessThan(arch.height * 0.48 - 4.2);
                underArch++;
            }
        }
    expect(underArch).toBeGreaterThan(0);
});
test("express platform edges have floors and clear doorways on all three cars", () => {
    const nodes = geometry((k) => {
        infrastructure(k);
        skytrainWorks(k);
    }).map((a) => a[1]);
    for (const line of lines.slice(1))
        for (const stop of line.stops) {
            expect(lineOf(stop)).toBe(line);
            for (const gate of stop.gates) {
                const z = stop.edge + stop.inward * 0.3;
                const floor = new T.Raycaster(
                    new T.Vector3(gate.x, line.height + 0.3, z),
                    new T.Vector3(0, -1, 0),
                    0,
                    0.45,
                );
                expect(floor.intersectObjects(nodes)[0].point.y).toBeCloseTo(line.height, 1);
                const threshold = new T.Raycaster(
                    new T.Vector3(gate.x, line.height + 0.96, stop.edge + stop.inward * 1.6),
                    new T.Vector3(0, 0, -stop.inward),
                    0,
                    2,
                );
                expect(threshold.intersectObjects(nodes)).toHaveLength(0);
            }
        }
});
