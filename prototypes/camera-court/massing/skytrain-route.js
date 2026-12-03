// The local circuit uses the Harbour plan's loop radius and 24 m platform datum.
// Distance runs clockwise from the west end of the northern tangent, in metres.
import precinct from "../../airmail/game/roadkit/precinct.json";
import { civicVerge } from "./pier-survey.js";
export const platformHeight = precinct.datum.concourse;
export const radius = 40;
const west = -74,
    east = 27,
    centreZ = -8;
const straight = east - west,
    bend = Math.PI * radius,
    half = straight + bend;
export const railLength = 2 * half;
export const railBounds = {
    west: west - radius,
    east: east + radius,
    north: centreZ - radius,
    south: centreZ + radius,
};
export const carriagePitch = 7.65;
export function railPose(distance, out = {}) {
    let d = ((distance % railLength) + railLength) % railLength;
    const south = d >= half;
    if (south) d -= half;
    const sign = south ? -1 : 1;
    if (d <= straight) {
        out.x = (south ? east : west) + sign * d;
        out.z = centreZ - sign * radius;
        out.dx = sign;
        out.dz = 0;
    } else {
        const angle = (d - straight) / radius;
        out.x = (south ? west : east) + sign * radius * Math.sin(angle);
        out.z = centreZ - sign * radius * Math.cos(angle);
        out.dx = sign * Math.cos(angle);
        out.dz = sign * Math.sin(angle);
    }
    out.heading = Math.atan2(out.dx, out.dz);
    return out;
}
function station(name, x, south) {
    const distance = south ? half + east - x : x - west;
    const { z, dx } = railPose(distance);
    const edge = z + dx * 1.72,
        depth = 7.25,
        length = 44;
    return {
        name,
        x,
        z,
        distance,
        inward: dx,
        edge,
        platform: [x - length / 2, dx > 0 ? edge : edge - depth, length, depth],
        at: { x, z: z + dx * 4, level: 2 },
        gates: [-1, 0, 1].map((c) => ({ x: x + c * carriagePitch, z: edge, alongX: true, halfWidth: 0.93 })),
    };
}
export const stations = [station("Clock Hall", -21, false), station("Rocket Market", -52, true)];
// Carry the Quay concourse on the roof of Quay House. The full-width turn
// joins Clock Hall before the booking windows and continues to Rocket Market.
const [hallX, hallZ, width, run] = precinct.decks[1];
const [houseX, , houseWidth] = precinct.buildings.find(b => b.name === "quay_house").rect;
const roofWest = houseX + (houseWidth - width) / 2;
const turnZ = hallZ + run - width;
const marketEnd = 27.5;
export const upperWalk = [
    [-87.9, -40.1, 50.7, 4.5],
    [-87.9, -40.1, 4.3, 67.6],
    [-87.9, 23.15, roofWest + width + 87.9, marketEnd - 23.15],
    [hallX, turnZ, roofWest + width - hallX, width],
    [roofWest, turnZ, width, marketEnd - turnZ],
    [roofWest, -.4, 15.45 - roofWest, 4.1],
    [-84.7, -11.8, 5.3, 8.4],
];
export const marketGallery = [
    [-76.85, 9.1, 4.35, 18.4],
    [-76.85, 23.15, 46.25, 4.35],
    [-34.95, 8.15, 4.35, 19.35],
    [-43.5, 8.15, 12.9, 4.45],
];
// Station furniture stays on the back edge, leaving a continuous trackside aisle.
export const stationFurniture = stations.flatMap((station) => {
    const z = station.z + station.inward * 7.65;
    const posts = [-15, -5, 5, 15].map(offset => ({x: station.x + offset, z, bench: false}));
    const seats = [-2.4, 2.4].map(offset => ({x: station.x + offset, z, bench: true}));
    return [...posts, ...seats];
});
export const forecourtBeds = [
    [-78, 40.9, 9.6, 1.8],
    [-44, 40.9, 8.4, 1.8],
];
export const bridgePiers = [
    [-76.4, 19.05, 1],
    [-34.25, 20.7, 1],
    [-86.8, -38.25, 2],
    [-86.8, -19.8, 2],
    [-85.7, 4.85, 2],
    [-86.8, 25.7, 2],
    [-63.5, -38.8, 2],
    [-65.4, 26.85, 2],
    [-40.1, 24.25, 2],
];
export const railPiers = [];
const supportCount = 22;
for (let i = 0; i < supportCount; i++) {
    const d = (railLength * (i + 0.16)) / supportCount,
        p = railPose(d);
    // The two legs crossing Rocket Lane have a clear span above the carriageway.
    // Clock Hall's station is carried by the side of the platform on Garden Row.
    let footZ = p.z;
    if (p.z < -47.9) footZ = -48.9;
    else if (p.z > 5 && p.z < 18) footZ = p.z < 12 ? 4.7 : 19.3;
    const [x,z] = civicVerge(p.x,footZ);
    railPiers.push({ x, z, headX: p.x, headZ: p.z, dx: p.dx, dz: p.dz });
}
// Scale the two legs to their real lengths; trains dwell, accelerate, cruise, and brake.
const dwell = 6.4,
    ramp = 2.6,
    speed = 10.4;
const legs = stations.map((s, i) => {
    const length = (stations[1 - i].distance - s.distance + railLength) % railLength;
    return { s, length, running: length / speed + ramp };
});
export const railPeriod = legs.reduce((t, l) => t + dwell + l.running, 0);
export const marketArrival = dwell + legs[0].running;
export function trainState(time, out = {}) {
    let t = ((time % railPeriod) + railPeriod) % railPeriod;
    const leg = t < dwell + legs[0].running ? legs[0] : legs[1];
    if (leg === legs[1]) t -= dwell + legs[0].running;
    out.stop = t < dwell ? leg.s : null;
    out.door = t < dwell ? Math.max(0, Math.min(1, (t - 0.15) / 0.65, (dwell - 0.15 - t) / 0.65)) : 0;
    out.openFor = t < dwell ? dwell - 0.8 - t : 0;
    const run = Math.max(0, t - dwell);
    let travel;
    if (run < ramp) travel = (speed * run * run) / (2 * ramp);
    else if (run > leg.running - ramp) travel = leg.length - (speed * (leg.running - run) ** 2) / (2 * ramp);
    else travel = speed * (run - ramp / 2);
    out.distance = (leg.s.distance + travel) % railLength;
    return railPose(out.distance, out);
}
export const railOutline = Array.from({ length: 161 }, (_, i) => {
    const p = railPose((railLength * i) / 160);
    return [p.x, p.z];
});
