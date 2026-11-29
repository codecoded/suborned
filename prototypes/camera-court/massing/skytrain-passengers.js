import { carriagePitch } from "./skytrain-route.js";
import { platforms, lineOf, interchange } from "./city-rail.js";
import { waitingPoint } from "./skytrain-service.js";
import { heights } from "./plan.js";

// Travellers use the end cars. A rider crossing the interchange must walk to the
// other platform and catch its train through the doors, just as the cell does.
export function stationPassengers(grid, railway) {
    const people = platforms.flatMap((stop, n) =>
        Array.from({ length: n < 2 ? 4 : 2 }, (_, i) => {
            const index = i,
                carOffset = (i % 2 ? 1 : -1) * carriagePitch;
            const a = {
                index,
                stop,
                carOffset,
                ...waitingPoint(stop, index, carOffset),
                y: heights[stop.at.level],
                heading: 0,
                phase: i * 1.35 + n,
                scale: 0.95 + ((n + i) % 3) * 0.04,
                speed: 1.35 + 0.06 * i,
                path: [],
                walking: false,
                trainTrip: null,
                visits: 0,
                steps: "queue",
                changes: 0,
                changesLines: (i + n) % 2 === 0,
                forward: i % 2 === 0,
            };
            queue(a);
            return a;
        }),
    );
    function queue(a) {
        const stops = lineOf(a.stop).stops,
            i = stops.indexOf(a.stop);
        const next = i === 0 || (i < stops.length - 1 && a.forward) ? i + 1 : i - 1;
        a.forward = next > i;
        a.trainTrip = {
            from: a.stop,
            to: stops[next],
            phase: "waiting",
            carOffset: a.carOffset,
            progress: 0,
            party: [a],
            pose: {},
        };
    }
    function send(a, where) {
        const path = grid.route(a, where);
        if (!path) return false;
        a.path = path;
        return true;
    }
    function walk(a, dt) {
        let travel = a.speed * dt;
        while (travel > 0 && a.path.length) {
            const q = a.path[0],
                dx = q.x - a.x,
                dz = q.z - a.z,
                dy = heights[q.level] - a.y,
                d = Math.hypot(dx, dz, dy);
            if (d > 0.001) a.heading = Math.atan2(dx, dz);
            if (d > travel) {
                a.x += (dx * travel) / d;
                a.y += (dy * travel) / d;
                a.z += (dz * travel) / d;
                break;
            }
            a.x = q.x;
            a.z = q.z;
            a.y = heights[q.level];
            a.level = q.level;
            a.path.shift();
            travel -= d;
        }
        a.walking = true;
    }
    function alight(a, stop) {
        a.stop = stop;
        a.visits++;
        const change = interchange(stop);
        if (change && a.changesLines && send(a, waitingPoint(change, a.index, a.carOffset))) {
            a.stop = change;
            a.steps = "queue";
            a.changes++;
            return;
        }
        const sign = a.carOffset > 0 ? 1 : -1;
        a.steps = "promenade";
        send(a, { x: stop.x + sign * 16, z: stop.at.z + stop.inward, level: stop.at.level });
    }
    function tick(dt) {
        for (const a of people) {
            a.walking = false;
            if (a.trainTrip) {
                const trip = a.trainTrip;
                railway.movePassenger(a, dt);
                if (!a.trainTrip) alight(a, trip.to);
            } else if (a.path.length) walk(a, dt);
            else if (a.steps === "promenade") {
                a.steps = "queue";
                send(a, waitingPoint(a.stop, a.index, a.carOffset));
            } else queue(a);
            if (a.walking) a.phase += dt * a.speed * 6.5;
        }
        railway.board(people);
    }
    return { people, tick };
}
