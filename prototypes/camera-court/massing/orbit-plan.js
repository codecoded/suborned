import lyric from "./lyric-plan.json";

// The public end of the Orbit Gardens parcel fronts Apron Road. Coordinates match the civic plan.
export const gardensPlot = [28, -47, 78.5, 53];
// The postern approach runs between the postal bridge feet and the closed motor gate.
export const apronCrossings = [[-20.5,4.2],[-7.7,2.6]].map(([z,width]) => [15.65,z-width/2,12.7,width]);
export const gardensEntry = { x: 36, z: -20, level: 0 };
export const gardenSites = [
    { name: "Lyric Cinema", at: { x: 45, z: -26, level: 0 } },
    { name: "Pneumatic Post", at: { x: 48, z: -5, level: 0 } },
    { name: "Palm House", at: { x: 77, z: -21, level: 0 } },
    { name: "Palm House gallery", at: { x: 77, z: -15, level: 1 } },
    { name: "Post bridge", at: { x: 40, z: -8, level: 2 } },
    { name: "Orbit Gardens", at: gardensEntry },
    { name: "Post sorting gallery", at: { x: 48, z: 0, level: 2 } },
];
export const gardenGallery = [
    [28.1, -10.65, 28.5, 3.95],
    [52.6, -16.85, 4.0, 10.65],
    [52.6, -16.85, 39.8, 4.0],
    [53.0, -8.0, 19.8, 3.8],
    [69.0, -15.0, 3.8, 10.8],
];
export const postBridge = [
    [11.0, -10.65, 38.5, 4.45],
    [45.3, -9.4, 4.2, 11.1],
    [41.15, -0.45, 13.95, 4.55],
];
export const gardenPiers = [
    [15.25, -9.85, 2],
    [28.95, -9.85, 2],
    [47.9, -8.85, 2],
    [55.8, -13.7, 1],
    [85.1, -14.0, 1],
    [71.9, -5.05, 1],
];
export const nave = { x: 77, z: -21, length: 22, radius: 11, spring: 3.25, rise: 12.9 };
export const cinema = { id: "lyric", rect: lyric.parcel, h: lyric.roof };
export const post = { id: "tube_post", rect: [32.2, -1.4, 23.6, 6.3], h: 7.6 };
export const postTower = { id: "post_tower", rect: [32.3, -1.1, 8.3, 5.6], h: 72 };
export const ticketBooth = { id: "lyric_booth", rect: [33.76, -38.43, 1.73, 3.76], h: 3.45 };
export const postCounter = { id: "tube_counter", rect: [44.1, -3.75, 9.9, 0.78], h: 1.15 };
const [lx, lz, lw, ld] = cinema.rect;
const blade = lyric.blade;
export const marqueeBlade = { id: "lyric_blade", rect: [
    lx + lw/2 + blade.centre[0] - blade.depth/2, lz + ld/2 + blade.centre[1] - blade.width/2, blade.depth, blade.width
], h: blade.height, base: blade.base };
const lantern=lyric.lantern;
function roofMass(id, centre, w, d, base, h) {
    return { id, rect:[lx+lw/2+centre[0]-w/2,lz+ld/2+centre[1]-d/2,w,d],base,h };
}
const dome=roofMass("lyric_lantern",lantern.centre,...lantern.waist.slice(0,2),lantern.sill,lantern.glassTop);
const crown=roofMass("lyric_crown",lantern.throat,3.65,1.20,lantern.glassTop,lantern.blades[0][2]);
export const gardenMasses = [cinema, { id: "lyric_studios", rect: lyric.studios, h: 18.65 }, post, postTower, ticketBooth, postCounter, marqueeBlade,dome,crown];
// Solid borders hold the glass ribs and the growing beds. Both axial portals stay open.
export const gardenBeds = [
    [77, -28.6, 18.6, 5.3],
    [77, -13.4, 18.6, 5.3],
    [33.6, -25.85, 3.4, 1.35],
    [50.2, -26.1, 3.05, 1.45],
    [55.85, -1.95, 2.1, 5.1],
    [59.4, -31.0, 2.1, 7.1],
    [58.9, 1.6, 3.8, 2.0],
    [89.45, -32.95, 4.1, 1.8],
    [98.0, -28.9, 10.7, 3.6],
    [98.0, -11.9, 10.7, 3.6],
    [103.0, -20.4, 2.45, 9.4],
];
export const naveSills = [
    [77, -32, 22.3, 0.46],
    [77, -10, 22.3, 0.46],
];
export const gardenObstacles = [
    ...gardenBeds,
    [lyric.trees[0][0], lyric.trees[0][1], 1.65, 1.65],
    ...naveSills,
    // Behind the horseshoe counter is the clerk’s working aisle.
    [49.05, -2.43, 9.9, 2.58],
    [54.2, -4.05, 0.68, 0.68],
    [38.6, -27.08, 0.6, 0.6],
    [43.98, -4.05, 0.55, 0.55],
];
export const tubeLine = [
    [44.6, 1.55, -3.1],
    [44.6, 4.17, -3.1],
    [45.13, 4.72, -3.1],
    [51.63, 4.72, -3.1],
    [52.19, 4.17, -3.1],
    [52.19, 1.55, -3.1],
];
export const sortingFixtures = [
    [48, 3.27, 8.75, 0.75],
    ...[41.45, 54.8].flatMap((x) => [-0.18, 3.7].map((z) => [x, z, 0.44, 0.44])),
];
export const gardenVase = { x: 38.6, z: -27.08 };
export const cropAisle = [36, -21, 53];
