// All dimensions in metres. Each district is laid out relative to its landmark court.
const point = (x, z, level = 0) => ({ x, z, level });
export function insidePolygon(points, x, z) {
    let inside = false;
    for (let i = 0, j = points.length - 1; i < points.length; j = i++) {
        const [a, b] = points[i],
            [c, d] = points[j];
        if (b > z !== d > z && x < ((c - a) * (z - b)) / (d - b) + a) inside = !inside;
    }
    return inside;
}
function bounds(points) {
    const xs = points.map((p) => p[0]),
        zs = points.map((p) => p[1]),
        x = Math.min(...xs),
        z = Math.min(...zs);
    return [x, z, Math.max(...xs) - x, Math.max(...zs) - z];
}
export function basin(cx, cz, rx, rz, angle, notch) {
    return Array.from({ length: 56 }, (_, i) => {
        const a = (i * Math.PI) / 28,
            u = rx * Math.cos(a),
            v = rz * (Math.sin(a) + notch * Math.cos(2 * a));
        return [cx + u * Math.cos(angle) - v * Math.sin(angle), cz + u * Math.sin(angle) + v * Math.cos(angle)];
    });
}
export const pools = [basin(-5, -1, 12.8, 8.2, -0.21, 0.28), basin(8, 15.2, 6.6, 4.05, 0.17, -0.21)];
function district(d) {
    const [ox, oz] = d.origin;
    const where = ([x, z, l = 0]) => point(x + ox, z + oz, l);
    const rect = ([x, z, w, h]) => [x + ox, z + oz, w, h];
    const walk = d.outline.map(([x, z]) => [x + ox, z + oz]);
    return {
        ...d,
        walk,
        bounds: bounds(walk),
        where,
        entry: where(d.entry),
        gallery: d.decks.map(rect),
        places: d.addresses.map(([name, x, z, l]) => ({ name, at: where([x, z, l]) })),
        stairs: d.flights.map(([name, a, b, width]) => ({ name, a: where(a), b: where(b), width })),
        masses: d.solids.map(([id, x, z, w, h, top]) => ({ id, rect: rect([x, z, w, h]), h: top })),
        camera: { ...d.camera, focus: [ox + d.camera.focus[0], d.camera.focus[1], oz + d.camera.focus[2]] },
        loops: d.routes.map(([level, count, path]) => ({ level, count, path: path.map(([x, z]) => [x + ox, z + oz]) })),
    };
}
export const radiogramGalleryPiers = [-12, 10];
export const lidoChairs = [[-17.6,14.6],[-17.6,20.8],[20.3,5.5],[20.3,8.2]];
export const lidoPlanting = {gallery:[-13.5,-4.5,6.5,16.5], cascade:[[-10,4.6],[4.5,3.3],[17.2,4.2]], court:[[-22.4,8.7,1.48],[24.3,22,1.64],[28.6,-1,1.53]]};
export const lidoGalleryPiers = [-17, 3, 24];
export const zephyrPortals = [-11.3, 11.3];
export const broadcast = district({
    id: "radio",
    area: "boulevard",
    name: "Broadcast Quarter",
    landmark: "Radiogram House",
    origin: [-56, -222],
    entry: [-2, 21],
    outline: [
        [-17, 33],
        [-17, -4],
        [-24, -9],
        [-24, -32],
        [-18, -39],
        [17, -39],
        [23, -32],
        [23, -8],
        [20, -2],
        [20, 17],
        [12, 23],
        [12, 33],
    ],
    decks: [
        [-16, -12, 34, 5.3],
        [13.5, -9.2, 5.3, 5.8],
        [-16, -14.4, 4.5, 6.2],
        [-20.4, -14, 6.4, 3.2],
    ],
    flights: [
        ["Studio stair", [16, 16], [16, -4, 1], 3.25],
        ["Library stair", [-19, -33], [-19, -14, 1], 2.65],
    ],
    solids: [
        ["West transmitter fin", -16, -29, 6.1, 11, 116],
        ["East receiver fin", 9.1, -28, 6.3, 10, 73],
        ["Record library", -21.5, -13.5, 5.1, 11, 7.8],
        ["Studio booth", -5.5, -21.6, 11, 6.2, 6.9],
    ],
    streetFixtures: [
        [-15.9, 16, 0.32],
        [-16, 24, 0.32],
        [19, 13, 0.32],
        [9, 21, 0.16],
        [-15, 11, 0.16],
        [-8, -32, 0.16],
        [-15.5, -3.2, 1.28],
        [6, 18.5, 1.82],
        [9, -32, 1.8],
    ],
    posts: [
        ...radiogramGalleryPiers.map((x) => [x, -10.6, 0.58]),
        [-12, 5, 1.45],
    ],
    addresses: [
        ["Listening court", -4, 7],
        ["Record library", -14, -2],
        ["Studio gallery", 0, -9, 1],
        ["Tuning desk", 5, -15],
        ["Transmitter passage", 0, -30],
    ],
    routes: [
        [
            0,
            8,
            [
                [-8, 18],
                [-5, 7],
                [7, 1],
                [8, -15],
                [0, -29],
                [-7, -17],
                [-11, -2],
            ],
        ],
        [
            1,
            3,
            [
                [-12, -9],
                [13, -9],
                [9, -8],
                [-5, -9],
            ],
        ],
    ],
    mark: {
        at: [5, -15],
        verb: "Ask the engineer for a signal check",
        reply: "The engineer runs a test tone. The indicator climbs to the red mark.",
    },
    camera: { focus: [0, 27, -18], yaw: 7, pitch: 15, distance: 64, bias: 9 },
    opening: { yaw: 1, pitch: 17, distance: 39 },
});
export const tidal = district({
    id: "lido",
    area: "sunset",
    name: "Tidal Quarter",
    landmark: "Sunset Lido",
    origin: [26, 115],
    entry: [-0.8, 19.6],
    outline: [
        [-15, 38],
        [-15, 32],
        [-25, 25],
        [-25, -24],
        [-20, -36],
        [-12, -40],
        [22, -40],
        [31, -33],
        [32, -17],
        [32, 18],
        [25, 27],
        [13, 32],
        [13, 38],
    ],
    decks: [
        [-20, -21, 46.2, 5],
        [21, -17.2, 5.2, 12.1],
        [-21.5, -21, 5.5, 9.4],
    ],
    flights: [
        ["Sun deck stair", [24, 15], [24, -5, 1], 3.5],
        ["Cabanas stair", [-19, -32], [-19, -12, 1], 2.75],
    ],
    solids: [
        ["Solarium Hotel", -16, -37.5, 38, 12, 81],
        ["Pool plant", -24, -11.5, 4, 7, 5.8],
    ],
    streetFixtures: [
        [-22, 24, 0.37],
        [21, 24, 0.37],
        [28, 14, 0.4],
        [28, -3, 0.35],
        [30, -20, 0.39],
        [-23, -15, 0.34],
        ...lidoChairs.map(([x,z])=>[x,z,1.02]),
        [-22.4, 8.7, 1.6],
        [24.3, 22, 1.8],
        [28.6, -1, 1.7],
    ],
    posts: [
        ...lidoGalleryPiers.map((x) => [x, -18, 0.63]),
        [-20.3, -2, 1.35],
        [-21.5, 3, 0.9],
    ],
    addresses: [
        ["Bathing court", 0, 10],
        ["Tide dial", 15, 1],
        ["Sun deck", 3, -18, 1],
        ["Changing rotunda", 18, -9],
        ["West cabanas", -17, 17],
    ],
    routes: [
        [
            0,
            10,
            [
                [0, 25],
                [-13, 18],
                [-18, 5],
                [-13, -13],
                [5, -12],
                [15, -2],
                [18, 12],
                [9, 22],
            ],
        ],
        [
            1,
            4,
            [
                [-19, -16],
                [23, -18],
                [24, -9],
                [4, -18],
            ],
        ],
    ],
    mark: {
        at: [15, 1],
        verb: "Ask the keeper to run the fountains",
        reply: "The keeper opens the valves. Three jets arc across the bathing pool.",
    },
    camera: { focus: [0, 4, -1], yaw: 20, pitch: 38, distance: 51, bias: 6 },
    opening: { yaw: 3, pitch: 25, distance: 13 },
});
// Zephyr's gallery meets the saloon across a fixed passenger bridge. The two
// floor rectangles join the existing level-one walk grid and its rail perimeter.
export const ferryBerth = {
    x: -3.15,
    doorZ: -1.45,
    doorHalf: 1.55,
    cabinFloor: { z: -0.58, width: 7.32, depth: 17.7, radius: 1.25 },
    aisle: [-4.66, -7.0, 3.02, 13.7],
    bridge: [-2.55, -2.94, 5.55, 2.98],
};
export const zephyr = district({
    id: "flight",
    area: "park",
    name: "Aeronautical Quarter",
    landmark: "Zephyr Hall",
    origin: [-257, 205],
    entry: [-5, -23],
    outline: [
        [-26, -27],
        [-22, -32],
        [-17, -32],
        [-17, -47],
        [-11, -47],
        [-11, -31],
        [6, -31],
        [6, -47],
        [14, -47],
        [14, -27.1],
        [21, -27.1],
        [27, -25],
        [27, 22],
        [19, 28],
        [-21, 28],
        [-29, 19],
        [-29, -14],
    ],
    decks: [
        [6.1, -46.3, 8.5, 4.4],
        [10.1, -44.3, 4.5, 48.1],
        [2.4, -3.4, 11.9, 5.5],
        ferryBerth.bridge,
        ferryBerth.aisle,
        [13, -14, 7.1, 11.2],
        [11, 0, 6.6, 4],
    ],
    flights: [
        ["Zephyr boarding stair", [16, 24], [16, 4, 1], 3.15],
        ["Park gallery stair", [18, -24], [18, -5, 1], 2.7],
    ],
    solids: [
        ["Port beacon", -23, 9, 6.3, 8, 89],
        ["Ticket office", 17, -5.3, 7.4, 9.6, 8.1],
        ["Parcel office", -27, -13, 5.3, 10.2, 5.7],
    ],
    streetFixtures: [
        [-19.5, -19.2, 1.73],
        [-22.7, 1, 1.65],
        [-17.4, 22.6, 2.1],
        [20.6, 15.1, 1.77],
        [-23, -7, 0.27],
        [-8.95, -6, 0.94],
        [-8.95, 5.55, 0.94],
    ],
    posts: [
        ...zephyrPortals.flatMap((z) => [
            [-12.9, z, 1.15],
            [12.9, z, 1.15],
        ]),
        [21, -11.6, 0.65],
        [10.6, -24, 0.55],
    ],
    addresses: [
        ["Wind garden", -17, -17],
        ["Zephyr nave", 0, 1],
        ["Ticket window", 16, 1],
        ["Ferry boarding gallery", 5, 0, 1],
        ["Passenger saloon", -3, 3, 1],
        ["Airship memorial", -14, 13],
    ],
    routes: [
        [
            0,
            9,
            [
                [-7, -23],
                [-18, -16],
                [-17, 2],
                [-12, 16],
                [0, 20],
                [7, 8],
                [0, -2],
                [4, -15],
            ],
        ],
        [
            1,
            4,
            [
                [12, -31],
                [12, -10],
                [4, 0],
                [12, 0],
                [12, -17],
            ],
        ],
    ],
    mark: {
        at: [16, 1],
        verb: "Ask the clerk to light the saloon",
        reply: "The clerk calls the steward. Amber reading lamps come on above the ferry seats.",
        dimVerb: "Ask the clerk to dim the saloon",
        dimReply: "The steward dims the lamps, starting at the back of the saloon.",
    },
    camera: { focus: [-2, 12, -1], yaw: 23, pitch: 15, distance: 43, bias: 5 },
    opening: { yaw: -151, pitch: 21, distance: 23 },
});
export const quarters = [broadcast, tidal, zephyr];
export function quarterObstructs(d, x, z, level) {
    const u = x - d.origin[0],
        v = z - d.origin[1];
    if (level === 0) {
        if (d.posts.some(([a, b, r]) => (u - a) ** 2 + (v - b) ** 2 < (r + 0.3) ** 2)) return true;
        if (d.streetFixtures.some(([a, b, r]) => (u - a) ** 2 + (v - b) ** 2 < (r + 0.23) ** 2)) return true;
        if (d === tidal && Math.abs(u + 21.45) < 1.8 && [13, 17, 21].some((c) => Math.abs(c - v) < 1.58)) return true;
        if (d === tidal) {
            if (
                pools.some(
                    (p) =>
                        insidePolygon(p, u, v) ||
                        insidePolygon(p, u + 0.52, v) ||
                        insidePolygon(p, u - 0.52, v) ||
                        insidePolygon(p, u, v + 0.52) ||
                        insidePolygon(p, u, v - 0.52),
                )
            )
                return true;
            const dx = u - 18,
                dz = v + 9,
                r = Math.hypot(dx, dz);
            if (r > 4.3 && r < 5.5 && (dz < 0 || Math.abs(dx) > 2.3)) return true;
        }
    }
    if (level === 1) {
        if (d === broadcast && Math.abs(u + 0.4) < 9.6 && v < -11.1 && v > -20) return true;
        if (
            d === tidal &&
            ([-11, 1, 13.8].some((x) => Math.hypot(u - x, v + 17.4) < 0.85) ||
                (Math.abs(v + 20.3) < 0.66 && [-14.8, -3.6, 7.5, 18.7].some((x) => Math.abs(u - x) < 1.84)))
        )
            return true;
    }
    return false;
}
