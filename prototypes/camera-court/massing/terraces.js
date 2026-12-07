import { structures } from "../../../contracts/world/civic-block.json";

const originalSteps = structures.find((s) => s.id === "office-public-steps");
const originalLanding = structures.find((s) => s.id === originalSteps.landing);
export const southPlot = [-90, 18, 57, 25.5];
export const rocketCrossings = [-66.5, -42].map((x) => [x - 2.15, 5.7, 4.3, 12.6]);
export const marketHall = { id: "rocket_market", rect: [-84.4, 29, 19.8, 4.05], h: 9.7 };
export const tramworks = { id: "rocket_tramworks", rect: [-60.6, 26.7, 25.6, 6.35], h: 12 };
export const marketColumns = [-83.7, -77.5, -70.9, -64.9].map((x) => ({ x, z: 25.48 }));
// The market backs onto the residential plots on Rocket Lane and Lamplight Lane.
export const marketNeighbours = [
    ["court", -100.2, 36, 19.4, 10.8, 14.6],
    ["flats", -104, 53.8, 23.2, 13.8, 32.4],
    ["flats", -88, 73, 32.6, 17, 25.8],
    ["court", -26.5, 84, 28.9, 13.8, 19.5],
];

export const inRect = ([x, z, w, d], px, pz) => px >= x && px <= x + w && pz >= z && pz <= z + d;
function terrace(name, rect, h, entries, sides) {
    const [x, z, w, d] = rect;
    const edge = (side) => (side === "north" ? z : side === "south" ? z + d : side === "west" ? x : x + w);
    const treads = [],
        walls = [],
        flights = [];
    function wall(ax, az, bx, bz, flight = false) {
        if (Math.hypot(bx - ax, bz - az) > 0.04) walls.push({ ax, az, bx, bz, flight });
    }
    for (const [side, at, span, count, going] of entries) {
        const crossX = side === "north" || side === "south",
            sign = side === "north" || side === "west" ? -1 : 1;
        const line = edge(side),
            length = count * going,
            foot = line + sign * length;
        const area = crossX
            ? [at - span / 2, Math.min(line, foot), span, length]
            : [Math.min(line, foot), at - span / 2, length, span];
        flights.push({ side, at, span, crossX, sign, foot, length, area, risers: count });
        for (let i = 0; i < count; i++) {
            const a = foot - sign * i * going,
                b = a - sign * going,
                low = Math.min(a, b);
            treads.push({
                rect: crossX ? [at - span / 2, low, span, going] : [low, at - span / 2, going, span],
                h: ((i + 1) * h) / count,
            });
        }
        for (const off of [-span / 2, span / 2]) {
            if (crossX) wall(at + off, foot, at + off, line, true);
            else wall(foot, at + off, line, at + off, true);
        }
    }
    for (const side of sides) {
        const crossX = side === "north" || side === "south",
            line = edge(side);
        const lo = crossX ? x : z,
            hi = lo + (crossX ? w : d);
        let start = lo;
        const add = (a, b) => (crossX ? wall(a, line, b, line) : wall(line, a, line, b));
        for (const flight of flights.filter((f) => f.side === side).sort((a, b) => a.at - b.at)) {
            add(start, flight.at - flight.span / 2);
            start = flight.at + flight.span / 2;
        }
        add(start, hi);
    }
    return { name, rect, h, flights, treads, walls };
}
export const terraces = [
    terrace(
        "Records terrace",
        [-7.3, -6.8, 14.6, 6.38],
        originalLanding.height,
        [["south", 0, 6.2, originalSteps.risers, originalSteps.going]],
        ["west", "south", "east"],
    ),
    terrace(
        "Exchange terrace",
        [-73.72, -29.82, 11.65, 5.73],
        0.68,
        [["south", -69, 5.5, 4, 0.43]],
        ["west", "south", "east"],
    ),
    terrace(
        "Rocket Market terrace",
        [-84.9, 23.65, 20.8, 9.4],
        1.2,
        [
            ["north", -79, 6.1, 8, 0.36],
            ["east", 26.45, 3.7, 8, 0.36],
        ],
        ["west", "north", "east"],
    ),
    terrace(
        "Lyric foyer",
        [31.1, -31.05, 21.6, 6.6],
        0.72,
        [
            ["south", 45.0, 7.2, 5, 0.41],
            ["east", -27.35, 3.35, 5, 0.41],
            ["west", -27.65, 3.8, 5, 0.41],
        ],
        ["west", "south", "east"],
    ),
];
export const streetTops = terraces.flatMap((t) => [{ rect: t.rect, h: t.h }, ...t.treads]);
export function streetHeight(x, z) {
    for (const t of terraces) {
        if (inRect(t.rect, x, z)) return t.h;
        for (const f of t.flights)
            if (inRect(f.area, x, z)) {
                const travel = (f.foot - (f.crossX ? z : x)) * f.sign;
                return Math.max(0, Math.min(1, travel / f.length)) * t.h;
            }
    }
    return 0;
}
export function terraceBlocked(x, z) {
    return (
        terraces.some((t) =>
            t.walls.some(({ ax, az, bx, bz }) => {
                const dx = Math.max(Math.min(ax, bx) - x, 0, x - Math.max(ax, bx));
                const dz = Math.max(Math.min(az, bz) - z, 0, z - Math.max(az, bz));
                return dx * dx + dz * dz < 0.73 ** 2;
            }),
        ) || marketColumns.some((p) => (p.x - x) ** 2 + (p.z - z) ** 2 < 0.56 ** 2)
    );
}
