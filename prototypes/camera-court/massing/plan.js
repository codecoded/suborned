// Geometry, plans and walking all use the Godot precinct coordinate system in metres.
import lyric from "./lyric-plan.json";
import office from "../../airmail/game/records/office_precinct.json";
import civic from "../../airmail/game/roadkit/precinct.json";
import {
    gardensPlot,
    gardenGallery,
    postBridge,
    gardenSites,
    gardenMasses,
    gardenPiers,
    gardenObstacles,
    sortingFixtures,
    apronCrossings,
} from "./orbit-plan.js";
import { cafeMass, insideCafe, patioBlocked } from "./cafe-plan.js";
import { southPlot, rocketCrossings, marketHall, tramworks, terraceBlocked, streetHeight } from "./terraces.js";
import { liftSite, shaft, cabinPoint, marketLiftBay } from "./landings.js";
import { planFlight, cutDeck } from "./stair-plan.js";
import { buildWalkGrid } from "../src/walk-grid.js";
import {
    upperWalk,
    marketGallery,
    stations,
    bridgePiers,
    railPiers,
    stationFurniture,
    forecourtBeds,
} from "./skytrain-route.js";

import { platforms, expressHeight, lines } from "./city-rail.js";
import { expressPiers } from "./viaduct.js";
import {
    outerPrecincts,
    regions,
    regionAt,
    stationObstructs,
    circusWalks,
    transferStairs,
    upperLinks,
} from "./rail-precincts.js";
import { quarters, zephyr, insidePolygon, quarterObstructs } from "./three-districts.js";
export { office, civic, shaft };
export const heights = [civic.datum.walk, civic.datum.deck, civic.datum.concourse, expressHeight];
export const floorNames = ["Street", "Gallery", "Concourse", "City rail"];
export const floorHeight = (x, z, level) => (level === 0 ? streetHeight(x, z) : heights[level]);
export const pt = (x, z, level = 0) => ({ x, z, level });
export const contains = ([left, top, w, d], x, z, inset = 0) =>
    x >= left + inset && x <= left + w - inset && z >= top + inset && z <= top + d - inset;

const [gx, gz, gw, gd] = civic.decks[0];
const west = -94.45;
const gallery = [
    [gx, gz, gw + 3.8, gd],
    [west, gz, gx - west + 1, gd],
    [west, gz, 4.8, 40.2],
    [west, 8, -38.5 - west, 4.6],
    [-43.55, -27.6, 5.05, 40.2],
    ...marketGallery,
    ...gardenGallery,
    ...quarters.flatMap((d) => d.gallery),
];
// The rear walk enters the clock hall through its public upper floor. Its open bay is built into the mass.
const concourse = [
    civic.decks[1],
    [-43.55, -39.8, 5.5, 14.8],
    [-43.55, -39.8, 59, 5.2],
    [10.45, -39.8, 5, 43.5],
    ...upperWalk,
    ...postBridge,
    ...stations.map((s) => s.platform),
];
export const plots = [
    ...Object.values(office.plots),
    southPlot,
    gardensPlot,
    lyric.studiosWalk,
    ...outerPrecincts.map((r) => r.plot),
    ...circusWalks,
    [zephyr.origin[0] - 17.5, zephyr.origin[1] - 50, 32, 5.8],
];
export const walkways = [
    [...plots, ...quarters.map((d) => d.bounds)],
    gallery.flatMap(r => cutDeck(r, marketLiftBay)),
    concourse.flatMap(r => cutDeck(r, marketLiftBay)),
    [...platforms.filter((s) => s.at.level === 3).map((s) => s.platform), ...upperLinks],
];
// Both Harbour crossings address the side passages of the Records Annex.
const orbitCrossings = civic.crossings.filter(c => c.road === "orbit-walk")
    .map(({harbourAt, ...crossing}) => harbourAt ? {...crossing, at:harbourAt} : crossing);
// The Unity survey carries studs at three kerbs. Move each pad with its own crossing.
export const tactileLandings = office.crossings.map(([x,z]) => {
    const crossing = civic.crossings.find(c => c.axis === "x" && c.at[1] === z && Math.abs(x-c.at[0]) === c.span/2);
    if (!crossing?.harbourAt) return [x,z];
    return [x+crossing.harbourAt[0]-crossing.at[0],z+crossing.harbourAt[1]-crossing.at[1]];
});
export const signalCrossings = [
    ...orbitCrossings,
    ...rocketCrossings.map(([x,z,w,d],i) => ({road:"rocket-lane", at:[x+w/2,z+d/2], axis:"z", span:12, width:w, phase:i})),
    ...apronCrossings.map(([x,z,w,d],i) => ({road:"apron", at:[x+w/2,z+d/2], axis:"x", span:12, width:d, phase:i})),
];
export const crossings = [
    ...orbitCrossings
        .map((c) => [c.at[0] - c.span / 2 - 1, c.at[1] - c.width / 2, c.span + 2, c.width]),
    ...rocketCrossings,
    ...apronCrossings,
];

export const ticketHall = civic.halls.find(h => h.name === "tickets");
const ticketPosts = ticketHall.posts.map(([dx,dz]) => [ticketHall.rect[0]+dx, ticketHall.rect[1]+dz]);
const bookingFixtures = Object.values(ticketHall.fixtures).map(([dx,dz,w,d]) =>
    [ticketHall.rect[0]+dx,ticketHall.rect[1]+dz,w,d]);

export const masses = [
    ...civic.buildings.map((b) => ({ id: b.name, rect: b.harbourRect ?? b.rect, h: b.height })),
    ...gardenMasses,
    ...quarters.flatMap((d) => d.masses),
    cafeMass,
    marketHall,
    tramworks,
    { id: "dispatch", rect: [-18.53, -33.6, 4.95, 8.3], h: 4.05 },
    { id: "records", rect: [-8.5, -24.5, 17, 21], h: 15.8 },
    { id: "records_wing", rect: [-11.7, -17.1, 3.2, 6.2], h: 38 },
    { id: "records_wing", rect: [8.5, -17.1, 3.2, 6.2], h: 38 },
    { id: "tickets", rect: [...ticketHall.rect.slice(0,3),1.35], h: ticketHall.height },
    { id: "records_control", rect: civic.controlCabinet.rect, h: civic.controlCabinet.height },
];
// Clear pedestrian space inside the street wall, including the outer threshold.
export const publicPassages = {
    cafe: cafeMass.porch,
    lyric: lyric.publicPorch,
    exchange: [-69.92, -29.48, 4.05, 2.13],
    clock_hall: [-43.75, -35.19, 5.2, 7.74],
    records: [-2.3, -6.53, 4.6, 3.35],
};
export const stairs = [
    { name: "Arcade stair", a: pt(-88, -15), b: pt(-88, 7, 1), width: 2.6 },
    { name: "Quay stair", a: pt(-68, -23, 1), b: pt(-44, -23, 2), width: 2.9 },
    { name: "Market stair", a: pt(-58, 20), b: pt(-36, 20, 1), width: 2.7 },
    { name: "Palm stair", a: pt(90, 4), b: pt(90, -13, 1), width: 2.55 },
    ...transferStairs,
    ...quarters.flatMap((d) => d.stairs),
    { name: "Postal stair", a: pt(70, -6, 1), b: pt(47, -6, 2), width: 2.65 },
];
export const lifts = [
    ...civic.lifts,
    ...outerPrecincts.map((r) => r.lift),
    { name: "East landing", levels: [0, 2] },
    { name: "Rocket Market", levels: [0, 1, 2] },
    { name: "Pneumatic Post", levels: [0, 1, 2] },
].map(liftSite);
const clockLift = lifts.find((l) => l.name === "Clock hall");
const flights = stairs.map((f) => ({ ...f, ...planFlight(f, heights) }));
export const landings = heights.map((_, level) => [
    ...lifts.filter((l) => level > 0 && l.stops.includes(level)).map((l) => l.landing),
    ...flights.filter((f) => f.a.level === level).map((f) => f.lower),
    ...flights.filter((f) => f.b.level === level).map((f) => f.upper),
]);
const wells = heights.map((_, level) => flights.map((f) => f.well(level)).filter(Boolean));
const startingFlights = heights.map((_, level) => flights.filter((f) => f.a.level === level));
export const stairRailExclusions = startingFlights.map((fs) => fs.map((f) => f.railExclusion));
const deckFootprints = walkways.map((r, level) =>
    level ? [...r, ...landings[level].map((b) => b.rect), ...startingFlights[level].map((f) => f.apron)] : [...r, ...crossings],
);
export const surfaces = deckFootprints.map((rects, level) =>
    wells[level].reduce((pieces, hole) => pieces.flatMap((r) => cutDeck(r, hole)), rects),
);
const stairApproaches = landings.map((pads) => pads.filter((p) => p.approach).map((p) => p.approach));
export const links = [...stairs];
for (const { x, z, stops, name } of lifts) {
    for (let i = 0; i < stops.length; i++)
        for (const to of stops.slice(i + 1)) links.push({ name, a: pt(x, z, stops[i]), b: pt(x, z, to) });
}
export const sites = [
    { name: "Fountain Court", at: pt(-63, -8) },
    { name: "Café door", at: pt(-73, -15) },
    { name: "Records steps", at: pt(0, -1) },
    { name: "Dispatch door", at: pt(-12, -30) },
    { name: "West gallery", at: pt(-92, -12, 1) },
    { name: "Exchange balcony", at: pt(-60, -24, 1) },
    { name: "Quay overlook", at: pt(-21, 1, 2) },
    { name: "Clock hall bridge", at: pt(-12, -37, 2) },
    { name: "Clock hall lift", at: pt(clockLift.x, clockLift.z) },
    { name: "Clock hall passage", at: pt(-40, -33) },
    { name: "Café pavement tables", at: pt(-69, -12) },
    { name: "Exchange terrace", at: pt(-69, -26) },
    { name: "Rocket Market terrace", at: pt(-74, 27) },
    { name: "Tramworks walk", at: pt(-49, 21) },
    ...stations.map((s) => ({ name: s.name + " station", at: s.at })),
    { name: "Market footbridge", at: pt(-74, 17, 1) },
    { name: "Starline skywalk", at: pt(-86, -5, 2) },
    { name: "Café overlook", at: pt(-81, -8, 2) },
    { name: "Station forecourt", at: pt(-53, 39) },
    ...gardenSites,
    ...platforms
        .filter((s) => s.area === "civic")
        .map((s) => ({ name: s.name + " · " + lines.find((l) => l.stops.includes(s)).name + " platform", at: s.at })),
];
export const start = [pt(-63, -8), pt(-62, -7), pt(-65, -7), pt(-64, -6)];
export const landingPosts = lifts.flatMap((l) =>
    [-1, 1].map((side) => ({ ...cabinPoint(l, side * 1.03, 1.3), h: heights[l.stops.at(-1)] + 2.55 })),
);
// Supports stay at deck edges and behind the clear spine. Repeated locations share a column.
export const columns = [];
const placePiers = (list, h) =>
    list.forEach(([x, z]) => {
        const existing = columns.find((p) => p.x === x && p.z === z);
        if (existing) existing.h = Math.max(existing.h, h);
        else columns.push({ x, z, h });
    });
placePiers(
    [
        [-71, 5.0],
        [-14, -26.9],
    ],
    heights[1],
);
placePiers(
    [
        [-42.8, -38.9],
        [-42.8, -26.9],
        [-14, 2.95],
        [9.8, 2.95],
        [14.6, -32.8],
        [-12.8, -38.9],
    ],
    heights[2],
);
function blockedByFlight(x, z, level) {
    return startingFlights[level].some(({ a, width, ux, uz, underpass }) => {
        const along = (x - a.x) * ux + (z - a.z) * uz;
        const across = Math.abs((x - a.x) * uz - (z - a.z) * ux);
        return along > 0 && along < underpass && across < width / 2 + 0.18;
    });
}
for (const [x, z, l] of [...bridgePiers, ...gardenPiers]) placePiers([[x, z]], heights[l]);
export function canStand(x, z, level) {
    if (!deckFootprints[level]) return false;
    // Keep clearance at real edges, not along seams left by splitting a slab.
    const approach = stairApproaches[level].some((r) => contains(r, x, z));
    const inset = level && !approach ? 0.36 : 0;
    if (!deckFootprints[level].some((r) => contains(r, x, z, inset))) return false;
    if (wells[level].some((r) => contains(r, x, z, approach ? 0.001 : -inset))) return false;
    const q = quarters.find((d) => contains(d.bounds, x, z));
    if (
        q &&
        ((level === 0 && !insidePolygon(q.walk, x, z) && !plots.some((r) => contains(r, x, z))) ||
            quarterObstructs(q, x, z, level))
    )
        return false;
    if (stationObstructs(x, z, level)) return false;
    if (
        level === 3 &&
        platforms.some(
            (s) =>
                s.at.level === 3 &&
                s.area !== "crown" &&
                [-15, -5, 5, 15].some(
                    (off) => Math.abs(x - s.x - off) < 0.53 && Math.abs(z - s.z - s.inward * 7.65) < 0.58,
                ),
        )
    )
        return false;
    if (level === 0 && Math.hypot(x - office.fountain[0], z - office.fountain[1]) < 3.65) return false;
    if (
        level === 2 &&
        sortingFixtures.some(([cx, cz, w, d]) => Math.abs(x - cx) < w / 2 + 0.26 && Math.abs(z - cz) < d / 2 + 0.26)
    )
        return false;
    if (
        level === 0 &&
        gardenObstacles.some(([cx, cz, w, d]) => Math.abs(x - cx) < w / 2 + 0.28 && Math.abs(z - cz) < d / 2 + 0.28)
    )
        return false;
    if (level === 0 && ticketPosts.some(([px,pz]) => (x-px)**2+(z-pz)**2 < .54**2)) return false;
    if (level === 0 && bookingFixtures.some(r => contains(r,x,z,-.28))) return false;
    if (level === 0 && (terraceBlocked(x, z) || patioBlocked(x, z))) return false;
    if (
        level === 0 &&
        forecourtBeds.some(([cx, cz, w, d]) => Math.abs(x - cx) < w / 2 + 0.3 && Math.abs(z - cz) < d / 2 + 0.3)
    )
        return false;
    if (level < 3 && expressPiers.some((p) => (p.x - x) ** 2 + (p.z - z) ** 2 < 1.26 ** 2)) return false;
    if (level < 2 && railPiers.some((p) => (p.x - x) ** 2 + (p.z - z) ** 2 < 1.16 ** 2)) return false;
    if (
        level === 2 &&
        stationFurniture.some((p) => Math.abs(x - p.x) < (p.bench ? 1.72 : 0.57) && Math.abs(z - p.z) < 0.66)
    )
        return false;
    if (
        masses.some((m) => {
            if (m.id === "tickets" || (m.base && heights[level] + 1.9 < m.base)) return false;
            if (m.h <= heights[level] + 0.15 || !contains(m.rect, x, z, -0.28)) return false;
            if (m.id === "cafe" && !insideCafe(x, z, 0.28)) return false;
            if (level === 0 && publicPassages[m.id] && contains(publicPassages[m.id], x, z)) return false;
            if (level === 2 && m.id === "clock_hall" && x >= -43 && x <= -39) return false;
            return true;
        })
    )
        return false;
    if (columns.some((p) => p.h > heights[level] + 0.1 && Math.hypot(x - p.x, z - p.z) < 0.76)) return false;
    if (
        lifts.some((l) => {
            const s = shaft(l);
            return l.stops.at(-1) >= level && Math.hypot(x - s.x, z - s.z) < s.r + 0.14;
        })
    )
        return false;
    if (landingPosts.some((p) => p.h > heights[level] && Math.hypot(x - p.x, z - p.z) < 0.4)) return false;
    return !blockedByFlight(x, z, level);
}
export function network(accept = canStand, connections = links) {
    // A city-scale railway connects small pedestrian grids. Distant empty blocks
    // never enter a walking search or increase the downtown A* allocation.
    const grids = new Map();
    function grid(region) {
        if (!region) return null;
        if (!grids.has(region))
            grids.set(
                region,
                buildWalkGrid({
                    bounds: region.bounds,
                    levels: heights,
                    canStand: accept,
                    links: connections.filter((e) => regionAt(e.a.x, e.a.z) === region),
                }),
            );
        return grids.get(region);
    }
    grid(regions[0]);
    return {
        walkable(x, z, l) {
            return grid(regionAt(x, z))?.walkable(x, z, l) ?? false;
        },
        nearby(x, z, l, r) {
            return grid(regionAt(x, z))?.nearby(x, z, l, r) ?? null;
        },
        route(a, b) {
            const region = regionAt(a.x, a.z);
            return region && region === regionAt(b.x, b.z) ? grid(region).route(a, b) : null;
        },
    };
}
