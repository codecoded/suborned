import { stations, railPeriod, marketArrival } from "./skytrain-route.js";
import { platforms, civicLine, lines, destinations, lineOf, serves } from "./city-rail.js";

const blend = (a, b, t) => a + (b - a) * t;
const ease = (t) => t * t * (3 - 2 * t);
const waitOffsets = [
    [0, 0],
    [1, 0],
    [-1, 0],
    [0, 1],
];
export function waitingPoint(s, slot, carOffset = 0) {
    const [side, row] = waitOffsets[slot];
    return { x: Math.round(s.x + s.inward * carOffset) + side, z: s.at.z + s.inward * row, level: s.at.level };
}
function onPlatform(a, s) {
    const [x, z, w, d] = s.platform;
    return (
        a.level === s.at.level &&
        !a.ride &&
        !a.departure &&
        !a.trainTrip &&
        !a.pending &&
        !a.path.length &&
        a.x >= x &&
        a.x <= x + w &&
        a.z >= z &&
        a.z <= z + d
    );
}
export function createSkytrain(startStop = null) {
    let time = 0;
    const entry = startStop === true ? stations[1] : startStop;
    const localPhase = entry === stations[1] ? marketArrival - 2.8 : 1.2;
    const trains = [
        { line: civicLine, offset: localPhase },
        { line: civicLine, offset: localPhase + railPeriod / 2 },
    ];
    for (const [i, line] of lines.slice(1).entries()) {
        const firstCall = line.legs.find((l) => l.from === entry);
        const offset = firstCall
            ? firstCall.start + 0.2
            : entry?.area === "crown"
              ? line.legs.find((l) => l.from.area === "crown").start - 5.5
              : 9 + i * 23;
        trains.push({ line, offset });
    }
    function tick(dt) {
        time += dt;
        for (const t of trains) t.line.state(time + t.offset, t);
    }
    tick(0);
    function offer(roster) {
        return platforms.find((s) => roster.every((a) => onPlatform(a, s)));
    }
    function book(roster, plan, destination) {
        const from = offer(roster);
        if (!from) return false;
        const to = destination || destinations(from)[0];
        if (to === from || lineOf(to) !== lineOf(from)) return false;
        for (const [i, a] of roster.entries()) {
            const wait = waitingPoint(from, a.index);
            if (!plan(a, wait)) {
                for (const member of roster.slice(0, i)) member.path = [];
                return false;
            }
        }
        for (const a of roster) a.trainTrip = { from, to, party: roster, phase: "waiting", progress: 0 };
        return true;
    }
    function board(agents) {
        for (const a of agents) {
            const trip = a.trainTrip;
            if (trip?.phase !== "waiting") continue;
            const members = trip.party.filter((member) => member.trainTrip?.party === trip.party);
            if (members.some((member) => member.path.length)) continue;
            const train = trains.find((t) => serves(t, trip.from, trip.to) && t.openFor >= 1.45 && t.door >= 0.98);
            if (train) for (const member of members) Object.assign(member.trainTrip, { phase: "boarding", train });
        }
    }
    function movePassenger(a, dt) {
        const trip = a.trainTrip;
        if (!trip || trip.phase === "waiting") return false;
        const train = trip.train,
            atEnd = train.stop === trip.to;
        const car = trip.carOffset ? train.line.pose(train.distance + trip.carOffset, trip.pose) : train;
        if (trip.phase === "riding" && atEnd && train.door >= 0.98) trip.phase = "leaving";
        const leaving = trip.phase === "leaving",
            stop = leaving ? trip.to : trip.from;
        if (trip.phase !== "riding")
            trip.progress = Math.max(0, Math.min(1, trip.progress + ((leaving ? -1 : 1) * dt) / 0.98));
        const side = a.index % 2 ? 0.48 : -0.48,
            row = a.index < 2 ? 0.62 : -0.62;
        const p = trip.progress;
        if (p === 1) {
            a.x = car.x + car.dx * row + car.dz * side;
            a.z = car.z + car.dz * row - car.dx * side;
        } else {
            const wait = waitingPoint(stop, a.index, trip.carOffset),
                gateX = stop.x + stop.inward * (trip.carOffset || 0),
                gateZ = stop.z + stop.inward * 1.62;
            if (p < 0.5) {
                const t = ease(p * 2);
                a.x = blend(wait.x, gateX, t);
                a.z = blend(wait.z, gateZ, t);
            } else {
                const t = ease((p - 0.5) * 2);
                a.x = blend(gateX, car.x + car.dx * row + car.dz * side, t);
                a.z = blend(gateZ, car.z + car.dz * row - car.dx * side, t);
            }
        }
        a.y = train.line.height;
        a.level = stop.at.level;
        a.walking = p > 0 && p < 1;
        a.heading = a.walking ? (leaving ? 0 : Math.PI) + (stop.inward < 0 ? Math.PI : 0) : car.heading;
        if (p === 1 && !leaving) trip.phase = "riding";
        if (p === 0 && leaving) a.trainTrip = null;
        return true;
    }
    return { trains, tick, offer, book, board, movePassenger };
}
