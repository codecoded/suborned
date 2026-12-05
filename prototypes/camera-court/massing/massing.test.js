import { expect, test } from "bun:test";
import { network, canStand, lifts, links, stairs, sites, shaft, heights, pt } from "./plan.js";
import { createCell } from "./cell.js";

const grid = network();
test("every public destination connects, and a change of level uses one of the designed transfers", () => {
    for (const a of sites)
        for (const b of sites) {
            const path = grid.route(a.at, b.at);
            expect(path?.at(-1)).toEqual(b.at);
            let prev = a.at;
            for (const p of path) {
                if (prev.level !== p.level)
                    expect(
                        links.some(
                            (l) =>
                                [l.a, l.b].some((e) => e.x === p.x && e.z === p.z && e.level === p.level) &&
                                [l.a, l.b].some((e) => e.x === prev.x && e.z === prev.z && e.level === prev.level),
                        ),
                    ).toBe(true);
                prev = p;
            }
        }
});
test("both upper walks have a second route round the block on their own floor", () => {
    for (const [l, cut, start, goal] of [
        [1, [-59, -28, 2, 7], pt(-70, -24, 1), pt(-47, -24, 1)],
        // Clock Hall's new platform runs alongside the rear concourse; close both at this section.
        [2, [-15, -48, 3, 14], pt(-24, -37, 2), pt(1, -37, 2)],
    ]) {
        const [x, z, w, d] = cut;
        const bypass = network(
            (a, b, f) => f === l && canStand(a, b, f) && !(a >= x && a < x + w && b >= z && b < z + d),
            [],
        );
        const around = bypass.route(start, goal);
        expect(around?.at(-1)).toEqual(goal);
        expect(around.some((p) => p.z >= 0)).toBe(true);
    }
});
test("stairs connect the entire building section even with all lifts out of service", () => {
    const g = network(canStand, stairs);
    const run = g.route(sites[0].at, sites[6].at);
    expect(run?.at(-1)).toEqual(sites[6].at);
    expect(run.some((p) => p.x === stairs[0].b.x && p.level === 1)).toBe(true);
    expect(run.some((p) => p.x === stairs[1].b.x && p.level === 2)).toBe(true);
});
test("pedestrians go around glass shafts and cross Orbit Walk at the two crossings", () => {
    for (const l of lifts) {
        const s = shaft(l);
        for (const level of l.stops) expect(canStand(s.x, s.z, level)).toBe(false);
    }
    for (const z of [-24, -23, -11, -9]) expect(canStand(-26, z, 0)).toBe(true);
    for (const z of [-26, -20, -14, -5, 1, 5]) expect(canStand(-26, z, 0)).toBe(false);
});
test("the cell boards a docked car, rides behind closed doors and steps back onto the landing", () => {
    const c = createCell(grid);
    c.order(sites[6].at);
    const riders = new Set(),
        step = 1 / 60;
    let parties = 0;
    for (let i = 0; i < 60 * 95; i++) {
        c.tick(step);
        for (const a of c.agents)
            if (a.ride) {
                const car = a.ride.car;
                riders.add(a.name);
                expect(a.y).toBeCloseTo(car.y, 6);
                if (car.state === "riding") {
                    expect(car.door).toBe(0);
                    expect(a.ride.progress).toBe(1);
                }
                if (car.passengers.length >= 2) parties++;
            }
        if (i > 2 && c.agents.every((a) => !a.ride && !a.path.length)) break;
    }
    expect(riders.size).toBe(4);
    expect(parties).toBeGreaterThan(0);
    expect(c.agents.every((a) => a.y === heights[2] && !a.path.length && !a.ride)).toBe(true);
});
test("an order issued mid-ride starts from the destination landing", () => {
    const c = createCell(grid);
    c.choose(0);
    c.order(sites[6].at);
    const a = c.agents[0];
    let sent = false;
    for (let i = 0; i < 7200; i++) {
        c.tick(1 / 60);
        if (!sent && a.ride?.car.state === "riding") {
            c.order(sites[1].at);
            sent = true;
        }
    }
    expect(sent).toBe(true);
    expect([a.x, a.z, a.level]).toEqual([sites[1].at.x, sites[1].at.z, 0]);
    expect(a.path).toEqual([]);
});
