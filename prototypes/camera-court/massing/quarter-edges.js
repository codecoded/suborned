// Occupied blocks behind the public courts. Their lowest-detail storeys share the skyline atlas.
import { precinctBuilding } from "./precinct-buildings.js";
import { localKit, paving } from "./quarter-kit.js";
import { broadcast, tidal, zephyr } from "./three-districts.js";
const blocks = [
    [
        broadcast,
        [
            ["studios", "east", -43, -68, 23, 19, 36],
            ["wireless", "south", -15, -83, 23, 21, 54],
            ["ticketWings", "south", 18, -77, 20, 17, 39],
            ["studios", "west", 49, -65, 22, 25, 49],
            ["sunLoggias", "west", 74, -50, 18, 24, 29],
            ["sortingWorks", "east", -69, -94, 27, 24, 50],
        ],
    ],
    [
        tidal,
        [
            ["sunLoggias", "west", 68, -31, 21, 18, 33],
            ["rotunda", "west", 69, 2, 27, 20, 26],
            ["ticketWings", "south", 43, -64, 21, 15, 33],
            ["sunLoggias", "east", -47, 9, 15, 19, 27],
        ],
    ],
    [
        zephyr,
        [
            ["ticketWings", "east", -81, 1, 17, 28, 31],
            ["sortingWorks", "east", -88, -27, 23, 19, 45],
            ["studios", "east", -100, 20, 23, 19, 35],
            ["wireless", "east", -127, -7, 28, 26, 66],
            ["ticketWings", "east", -151, -33, 31, 23, 54],
        ],
    ],
];
export function quarterEdges(base) {
    for (const [d, lots] of blocks) {
        const k = localKit(base, d);
        for (const [use, facing, x, z, w, depth, h] of lots) {
            k.put(
                paving([
                    [-w * 0.67, -depth * 0.69],
                    [w * 0.64, -depth * 0.69],
                    [w * 0.69, depth * 0.48],
                    [w * 0.53, depth * 0.69],
                    [-w * 0.67, depth * 0.69],
                ]),
                x,
                -0.05,
                z,
                0xb7b6a3,
                { pavers: true },
            );
            precinctBuilding(k,use,x,z,w,depth,h,facing);
        }
    }
}
