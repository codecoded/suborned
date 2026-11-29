import { beforeAll, expect, test } from "bun:test";
import { bakeWalks, footprint, lifts, route, walkable } from "./streets.js";

beforeAll(() => {
    footprint(0, 8, 4, 4, 5);
    bakeWalks();
});

test("a squad route from pavement to the sky concourse changes floors at a real lift", () => {
    const start = { x: 5, z: 12, level: 0 };
    const goal = { x: -2, z: -15, level: 2 };
    const path = route(start, goal);
    expect(path.at(-1)).toEqual(goal);
    let previous = start;
    let changes = 0;
    for (const step of path) {
        expect(walkable(step.x, step.z, step.level)).toBe(true);
        if (previous.level !== step.level) {
            changes++;
            expect(
                lifts.some(
                    (l) =>
                        l.x === step.x &&
                        l.z === step.z &&
                        l.stops.includes(previous.level) &&
                        l.stops.includes(step.level),
                ),
            ).toBe(true);
            expect([previous.x, previous.z]).toEqual([step.x, step.z]);
        }
        previous = step;
    }
    expect(changes).toBeGreaterThan(0);
});

test("the ground route passes around a solid corner", () => {
    const start = { x: -4, z: 8, level: 0 };
    const goal = { x: 4, z: 8, level: 0 };
    const path = route(start, goal);
    expect(path.at(-1)).toEqual(goal);
    let previous = start;
    for (const step of path) {
        if (previous.x !== step.x && previous.z !== step.z) {
            expect(walkable(step.x, previous.z, 0)).toBe(true);
            expect(walkable(previous.x, step.z, 0)).toBe(true);
        }
        previous = step;
    }
});
