// An order crosses floors at the same staircase or working lift pictured on the plan.
import { heights, lifts, start, floorHeight } from "./plan.js";
import { cabinPoint } from "./landings.js";
import { terraces, inRect } from "./terraces.js";
import { interchange } from "./city-rail.js";
import { createSkytrain } from "./skytrain-service.js";
import { stationPassengers } from "./skytrain-passengers.js";

const seats = [
    [-0.51, 0.4],
    [0.51, 0.4],
    [-0.51, -0.5],
    [0.51, -0.5],
];
const formation = [
    [0, 0],
    [1, 1],
    [-1, 1],
    [0, 2],
];
const smooth = (t) => t * t * (3 - 2 * t);
const mix = (a, b, t) => a + (b - a) * t;
const names = ["Scout", "Fixer", "Tech", "Enforcer"];

function makeCar(site) {
    return {
        site,
        level: site.stops[0],
        y: heights[site.stops[0]],
        door: 1,
        state: "open",
        passengers: [],
        queue: [],
        timer: 0,
        elapsed: 0,
    };
}
function depart(car, to) {
    car.from = car.y;
    car.to = to;
    car.elapsed = 0;
    car.duration = 0.65 + Math.abs(car.from - heights[to]) / 5.7;
    car.state = "closing";
}
function load(car, agent) {
    const seatIndex = seats.findIndex((_, i) => !car.passengers.some((a) => a.ride.seatIndex === i));
    const seat = seats[seatIndex];
    agent.ride = {
        car,
        seatIndex,
        to: agent.path[0].level,
        seat: cabinPoint(car.site, ...seat),
        progress: 0,
        exiting: false,
    };
    car.passengers.push(agent);
    car.timer = 0.9;
}
function tickCar(car, dt) {
    if (car.state === "riding") {
        car.elapsed += dt;
        const t = Math.min(1, car.elapsed / car.duration);
        car.y = mix(car.from, heights[car.to], smooth(t));
        if (t === 1) {
            car.level = car.to;
            car.state = "opening";
        }
    } else if (car.state === "closing") {
        car.door = Math.max(0, car.door - dt * 2.8);
        if (car.door === 0) car.state = "riding";
    } else if (car.state === "opening") {
        car.door = Math.min(1, car.door + dt * 2.8);
        if (car.door === 1) {
            car.state = "open";
            for (const a of car.passengers) if (a.ride.to === car.level) a.ride.exiting = true;
            car.timer = 0.42;
        }
    } else {
        if (car.passengers.some((a) => a.ride.exiting)) return;
        for (const a of car.queue.filter((a) => a.level === car.level)) {
            if (car.passengers.length === 4) break;
            car.queue.splice(car.queue.indexOf(a), 1);
            load(car, a);
        }
        car.timer -= dt;
        if (car.timer <= 0) {
            const next = car.passengers[0]?.ride.to ?? car.queue[0]?.level;
            if (next !== undefined && next !== car.level) depart(car, next);
        }
    }
}
function ride(a, dt) {
    const r = a.ride,
        c = r.car;
    r.progress = Math.min(1, Math.max(0, r.progress + (r.exiting ? -1 : 1) * dt * 1.65));
    a.x = mix(c.site.x, r.seat.x, smooth(r.progress));
    a.z = mix(c.site.z, r.seat.z, smooth(r.progress));
    a.y = c.y;
    a.heading = c.site.yaw + (r.exiting ? 0 : Math.PI);
    a.walking = r.progress > 0 && r.progress < 1;
    if (r.exiting && r.progress === 0) {
        a.level = c.level;
        a.path.shift();
        c.passengers.splice(c.passengers.indexOf(a), 1);
        a.ride = null;
    }
}
function shortPath(path) {
    if (path.length < 3) return path;
    return path.filter((p, i) => {
        if (!i || i === path.length - 1) return true;
        const a = path[i - 1],
            b = path[i + 1];
        return p.level !== a.level || p.level !== b.level || p.x - a.x !== b.x - p.x || p.z - a.z !== b.z - p.z;
    });
}
export function createCell(grid, stationStart = null, streetStart = null) {
    const arrival = stationStart
        ? formation.map(([x, z]) => ({
              x: stationStart.at.x + x,
              z: stationStart.at.z + (z === 2 ? -1 : z),
              level: stationStart.at.level,
          }))
        : streetStart
          ? formation.map(([x, z]) => ({ x: streetStart.x + x, z: streetStart.z + z, level: 0 }))
          : start;
    const agents = arrival.map((p, i) => ({
        ...p,
        index: i,
        y: heights[p.level],
        name: names[i],
        heading: -0.9,
        walking: false,
        path: [],
        phase: i,
        ride: null,
        departure: null,
        pending: null,
        trainTrip: null,
    }));
    const cars = lifts.map(makeCar);
    const railway = createSkytrain(stationStart);
    const commuters = stationPassengers(grid, railway);
    let selected = -1;
    function choose(i) {
        selected = i >= 0 && i < 4 ? i : -1;
    }
    function plan(a, p) {
        if (a.ride || a.departure || (a.trainTrip && a.trainTrip.phase !== "waiting")) {
            a.pending = p;
            return true;
        }
        const route = grid.route(a, p);
        if (!route) return false;
        a.trainTrip = null;
        for (const car of cars) car.queue = car.queue.filter((b) => a !== b);
        const origin = grid.nearby(a.x, a.z, a.level);
        a.path = shortPath([origin, ...route]);
        return true;
    }
    function order(p) {
        if (!p || !grid.walkable(p.x, p.z, p.level)) return false;
        const roster = selected < 0 ? agents : [agents[selected]];
        const taken = new Set();
        const deck = p.level === 0 && terraces.find((t) => inRect(t.rect, p.x, p.z));
        const deckSpots = [];
        if (deck) {
            for (let z = p.z - 3; z <= p.z + 3; z++)
                for (let x = p.x - 3; x <= p.x + 3; x++)
                    if (inRect(deck.rect, x, z) && grid.walkable(x, z, 0)) deckSpots.push({ x, z, level: 0 });
        }
        return roster
            .map((a, i) => {
                const f = formation[i];
                let dest = grid.nearby(p.x + f[0], p.z + f[1], p.level, 2) || p;
                if (deckSpots.length) {
                    const cost = (q) => (q.x - p.x - f[0]) ** 2 + (q.z - p.z - f[1]) ** 2;
                    deckSpots.sort((a, b) => cost(a) - cost(b));
                    dest = deckSpots.shift();
                }
                if (taken.has(dest.x + "/" + dest.z)) {
                    for (const [dx, dz] of [
                        [-1, 0],
                        [1, 0],
                        [0, -1],
                        [-1, -1],
                        [0, 1],
                    ]) {
                        const q = grid.nearby(p.x + dx, p.z + dz, p.level, 0);
                        if (q && !taken.has(q.x + "/" + q.z)) {
                            dest = q;
                            break;
                        }
                    }
                }
                taken.add(dest.x + "/" + dest.z);
                return plan(a, dest);
            })
            .every(Boolean);
    }
    function advance(a, dt, speed, mayEnter) {
        a.walking = false;
        if (railway.movePassenger(a, dt)) return;
        if (a.ride) {
            ride(a, dt);
            return;
        }
        if (a.pending && !a.departure) {
            const p = a.pending;
            a.pending = null;
            plan(a, p);
        }
        for (let time = dt; time > 1e-6 && a.path.length;) {
            const target = a.path[0],
                street = a.level === 0 && target.level === 0,
                dy = street ? 0 : floorHeight(target.x, target.z, target.level) - a.y,
                dx = target.x - a.x,
                dz = target.z - a.z;
            if (target.level !== a.level && !a.departure) {
                const car = cars.find(
                    (c) => c.site.x === target.x && c.site.z === target.z && Math.hypot(dx, dz) < 0.01,
                );
                if (car) {
                    if (!car.queue.includes(a)) car.queue.push(a);
                    return;
                }
                a.departure = { x: a.x, z: a.z };
            }
            const distance = Math.hypot(dx, dy, dz);
            if (distance < 0.001) {
                a.level = target.level;
                a.departure = null;
                a.path.shift();
                continue;
            }
            const fraction = Math.min(1, (time * speed) / distance);
            if (street && mayEnter && !mayEnter(a.x, a.z, a.x + dx * fraction, a.z + dz * fraction, 0)) return;
            a.x += dx * fraction;
            a.z += dz * fraction;
            a.y = street ? floorHeight(a.x, a.z, 0) : a.y + dy * fraction;
            if (Math.hypot(dx, dz) > 0.001) a.heading = Math.atan2(dx, dz);
            a.walking = true;
            time -= (fraction * distance) / speed;
            if (fraction === 1) {
                a.level = target.level;
                a.departure = null;
                a.path.shift();
                if (a.pending) return;
            }
        }
    }
    function tick(dt, fast = false, mayEnter) {
        railway.tick(dt);
        for (const c of cars) tickCar(c, dt);
        for (const a of agents) {
            advance(a, dt, fast ? 6.2 : 3.45, mayEnter);
            if (a.walking) a.phase += dt * (fast ? 10 : 7.9);
        }
        railway.board(agents);
        commuters.tick(dt);
    }
    return {
        agents,
        cars,
        trains: railway.trains,
        commuters: commuters.people,
        trainOffer: () => railway.offer(selected < 0 ? agents : [agents[selected]]),
        bookTrain: (to) => railway.book(selected < 0 ? [...agents] : [agents[selected]], plan, to),
        transfer() {
            const roster = selected < 0 ? agents : [agents[selected]];
            const other = interchange(railway.offer(roster));
            return other && order(other.at) ? other : null;
        },
        choose,
        order,
        tick,
        get selected() {
            return selected;
        },
    };
}
