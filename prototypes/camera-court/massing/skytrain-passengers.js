import { stations, carriagePitch, platformHeight } from "./skytrain-route.js";
import { waitingPoint } from "./skytrain-service.js";

// Local travellers use the two end cars. The middle car is available to the cell.
export function stationPassengers(grid, railway) {
    const people = Array.from({ length: 8 }, (_, i) => {
        const index = i >> 1,
            stop = stations[index % 2],
            carOffset = i % 2 ? carriagePitch : -carriagePitch;
        const a = {
            index,
            stop,
            carOffset,
            ...waitingPoint(stop, index, carOffset),
            y: platformHeight,
            heading: 0,
            phase: i * 1.35,
            scale: 0.95 + (i % 3) * 0.04,
            speed: 1.15 + 0.03 * i,
            path: [],
            returning: false,
            walking: false,
            trainTrip: null,
        };
        joinQueue(a);
        return a;
    });
    function joinQueue(a) {
        a.trainTrip = {
            from: a.stop,
            to: stations.find((s) => s !== a.stop),
            phase: "waiting",
            carOffset: a.carOffset,
            progress: 0,
            party: [a],
            pose: {},
        };
    }
    function send(a, where) {
        const path = grid.route(a, where);
        if (!path || path.some((q) => q.level !== 2))
            throw Error("Station promenade is disconnected at " + a.stop.name);
        a.path = path;
    }
    function walk(a, dt) {
        let travel = a.speed * dt;
        while (travel > 0 && a.path.length) {
            const q = a.path[0],
                dx = q.x - a.x,
                dz = q.z - a.z,
                d = Math.hypot(dx, dz);
            if (d > 0.001) a.heading = Math.atan2(dx, dz);
            if (d > travel) {
                a.x += (dx * travel) / d;
                a.z += (dz * travel) / d;
                break;
            }
            a.x = q.x;
            a.z = q.z;
            a.path.shift();
            travel -= d;
        }
        a.walking = true;
    }
    function tick(dt) {
        for (const a of people) {
            const trip = a.trainTrip;
            a.walking = false;
            if (trip) {
                railway.movePassenger(a, dt);
                if (!a.trainTrip) {
                    a.stop = trip.to;
                    const left = a.carOffset > 0;
                    const [x, z] =
                        a.stop === stations[0] ? (left ? [-40, -37] : [-12, -37]) : left ? [-69, 25] : [-39, 25];
                    a.returning = false;
                    send(a, { x, z, level: 2 });
                }
            } else if (a.path.length) walk(a, dt);
            else if (!a.returning) {
                a.returning = true;
                send(a, waitingPoint(a.stop, a.index, a.carOffset));
            } else joinQueue(a);
            if (a.walking) a.phase += dt * a.speed * 6.5;
        }
        railway.board(people);
    }
    return { people, tick };
}
