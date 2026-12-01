// The two interurban viaducts follow street rights of way. Distances, train poses,
// platforms and the map all sample the same tangent-and-arc alignment in metres.
import {
    stations as localStops,
    railPose,
    railLength,
    railOutline,
    trainState,
    railPeriod,
    carriagePitch,
} from "./skytrain-route.js";

export const expressHeight = 36;
const rad = 40;
function alignment(points) {
    const pieces = [];
    let length = 0,
        last = points[0];
    function straight(to) {
        const [x, z] = last,
            dx = to[0] - x,
            dz = to[1] - z,
            run = Math.hypot(dx, dz);
        if (run) {
            pieces.push({ x, z, dx: dx / run, dz: dz / run, start: length, run });
            length += run;
        }
        last = to;
    }
    for (let i = 1; i < points.length - 1; i++) {
        const [x, z] = points[i],
            prev = points[i - 1],
            next = points[i + 1];
        const ax = Math.sign(x - prev[0]),
            az = Math.sign(z - prev[1]),
            bx = Math.sign(next[0] - x),
            bz = Math.sign(next[1] - z);
        straight([x - ax * rad, z - az * rad]);
        const run = (Math.PI * rad) / 2;
        pieces.push({ x: last[0] + bx * rad, z: last[1] + bz * rad, ax, az, bx, bz, start: length, run });
        length += run;
        last = [x + bx * rad, z + bz * rad];
    }
    straight(points.at(-1));
    function pose(distance, out = {}) {
        const d = Math.max(0, Math.min(length, distance)),
            p = pieces.find((s) => d <= s.start + s.run) || pieces.at(-1);
        const u = d - p.start;
        if (p.ax === undefined) {
            out.x = p.x + u * p.dx;
            out.z = p.z + u * p.dz;
            out.dx = p.dx;
            out.dz = p.dz;
        } else {
            const c = Math.cos(u / rad),
                s = Math.sin(u / rad);
            out.x = p.x + rad * (p.ax * s - p.bx * c);
            out.z = p.z + rad * (p.az * s - p.bz * c);
            out.dx = p.ax * c + p.bx * s;
            out.dz = p.az * c + p.bz * s;
        }
        out.heading = Math.atan2(out.dx, out.dz);
        out.y = expressHeight;
        return out;
    }
    function stopDistance(x, z) {
        const p = pieces.find((p) => p.dz === 0 && p.z === z && (x - p.x) * p.dx >= 0 && (x - p.x) * p.dx <= p.run);
        if (!p) throw Error("Station must stand on a horizontal tangent at " + [x, z]);
        return p.start + (x - p.x) * p.dx;
    }
    const samples = Math.ceil(length / 4);
    return {
        length,
        pose,
        stopDistance,
        outline: Array.from({ length: samples + 1 }, (_, i) => {
            const p = pose((i * length) / samples);
            return [p.x, p.z];
        }),
    };
}
function interurban(id, name, color, points, addresses) {
    const track = alignment(points);
    const stops = addresses.map(([name, x, z, area]) => {
        const distance = track.stopDistance(x, z),
            inward = track.pose(distance).dx,
            edge = z + inward * 1.72;
        return {
            name,
            x,
            z,
            inward,
            edge,
            distance,
            area,
            platform: [x - 22, inward > 0 ? edge : edge - 7.25, 44, 7.25],
            at: { x, z: z + inward * 4, level: 3 },
            gates: [-1, 0, 1].map((i) => ({ x: x + i * carriagePitch, z: edge, alongX: true, halfWidth: 0.93 })),
        };
    });
    const calls = [...stops, ...stops.slice(1, -1).reverse()];
    const speed = 22,
        ramp = 3.8,
        dwell = 7.4;
    let period = 0;
    const legs = calls.map((from, i) => {
        const to = calls[(i + 1) % calls.length],
            length = Math.abs(to.distance - from.distance),
            run = length / speed + ramp;
        const start = period;
        period += dwell + run;
        return { from, to, length, run, start, sign: Math.sign(to.distance - from.distance) };
    });
    function state(time, out = {}) {
        const phase = ((time % period) + period) % period,
            leg = legs.find((l) => phase < l.start + dwell + l.run) || legs.at(-1);
        const t = phase - leg.start,
            u = Math.max(0, t - dwell);
        let travel = speed * (u - ramp * 0.5);
        if (u < ramp) travel = (speed * u * u) / (2 * ramp);
        else if (u > leg.run - ramp) travel = leg.length - (speed * (leg.run - u) ** 2) / (2 * ramp);
        out.stop = t < dwell ? leg.from : null;
        out.door = t < dwell ? Math.max(0, Math.min(1, (t - 0.15) / 0.65, (dwell - 0.15 - t) / 0.65)) : 0;
        out.openFor = t < dwell ? dwell - 0.8 - t : 0;
        out.direction = leg.sign;
        out.distance = leg.from.distance + travel * leg.sign;
        return track.pose(out.distance, out);
    }
    return { id, name, color, ...track, stops, state, period, legs, height: expressHeight };
}
export const civicLine = {
    id: "civic",
    name: "Civic",
    color: "#b34639",
    stops: localStops,
    pose: railPose,
    length: railLength,
    outline: railOutline,
    state: trainState,
    period: railPeriod,
    height: 24,
};
export const sphereLine = interurban(
    "sphere",
    "Sphere",
    "#294b91",
    [
        [-45, -54],
        [45, -54],
        [45, -174],
        [-281, -174],
    ],
    [
        ["Clock Hall", -21, -54, "civic"],
        ["Boulevard", -56, -174, "boulevard"],
        ["Crown Circus", -267, -174, "crown"],
    ],
);
export const sunsetLine = interurban(
    "sunset",
    "Sunset",
    "#ac742e",
    [
        [-76, 10],
        [116, 10],
        [116, 166],
        [-329, 166],
        [-329, -190],
        [-245, -190],
    ],
    [
        ["Rocket Market", -52, 10, "civic"],
        ["Sunset Promenade", 26, 166, "sunset"],
        ["Western Park", -228, 166, "park"],
        ["Crown Circus", -267, -190, "crown"],
    ],
);
export const lines = [civicLine, sphereLine, sunsetLine];
export const platforms = lines.flatMap((l) => l.stops);
const owners = new Map(lines.flatMap((l) => l.stops.map((s) => [s, l])));
export const lineOf = (stop) => owners.get(stop);
export const connections = [
    [localStops[0], sphereLine.stops[0]],
    [localStops[1], sunsetLine.stops[0]],
    [sphereLine.stops.at(-1), sunsetLine.stops.at(-1)],
];
export const interchange = (stop) => connections.find((pair) => pair.includes(stop))?.find((s) => s !== stop);
export function destinations(stop) {
    const stops = lineOf(stop).stops,
        i = stops.indexOf(stop);
    return [...stops.slice(i + 1), ...stops.slice(0, i).reverse()];
}
export function serves(train, from, to) {
    return train.stop === from && (!train.direction || train.direction === Math.sign(to.distance - from.distance));
}
