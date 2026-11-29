// Dimensions are metres. Near sites share the Handover street coordinates.
// The four distant skyline groups sit beyond the playable block.
export const recordsTower = {
    name: "Records tower",
    kind: "archive",
    x: 0,
    z: -14,
    w: 16.5,
    d: 19.7,
    h: 118,
    base: 15.83,
};
export const localTowers = [
    recordsTower,
    { name: "Garden Row", kind: "garden", x: -50.5, z: -83, w: 34, d: 29, h: 142 },
    { name: "Starline House", kind: "skybridge", x: -121, z: -48, w: 30, d: 28, h: 126 },
    { name: "Pylon Row", kind: "beacon", x: -1.5, z: -84, w: 30, d: 33, h: 168 },
    { name: "Lamplight House", kind: "lantern", x: -141, z: -97, w: 32, d: 30, h: 98 },
    // Leave a station forecourt between the 24 m platform and the prow's street wall.
    { name: "Rocket Lane", kind: "prow", x: -48, z: 62.5, w: 43, d: 26, h: 106 },
    { name: "South Arcade", kind: "viaduct", x: 2, z: 52, w: 40, d: 32, h: 134 },
];
// Outer precinct lots keep their original street addresses. Their occupied
// volumes and setbacks establish scale through an orbit from either level.
export const parcels = {
    "boulevard-west": { h: 72, kind: "lantern" },
    "west-wall-n": { h: 170, kind: "spire" },
    "east-wall-s": { h: 81, kind: "terrace" },
    "east-wall": { h: 128, kind: "skybridge" },
    "east-wall-n": { h: 156, kind: "viaduct" },
    "lamplight-west": { h: 108, kind: "lantern" },
    "terrace-s": { h: 96, kind: "garden" },
    "west-terraces": { h: 113, kind: "garden" },
    n1: { h: 123, kind: "viaduct" },
    n2: { h: 94, kind: "terrace" },
    ss2: { h: 150, kind: "skybridge" },
    ss3: { h: 87, kind: "prow" },
    ss4: { h: 118, kind: "spire" },
    "lantern-court": { h: 124, kind: "lantern" },
    "lantern-west": { h: 89, kind: "terrace" },
    "lantern-south": { h: 117, kind: "garden" },
    "west-row-w1": { h: 114, kind: "prow" },
    "west-row-e1": { h: 145, kind: "spire" },
    "west-row-w2": { h: 83, kind: "garden" },
    "west-row-e2": { h: 110, kind: "skybridge" },
    "west-row-w3": { h: 154, kind: "spire" },
    "west-row-e3": { h: 85, kind: "terrace" },
    "west-row-w4": { h: 96, kind: "lantern" },
    "west-row-e4": { h: 129, kind: "viaduct" },
    "west-row-w5": { h: 116, kind: "garden" },
    "west-row-e5": { h: 88, kind: "prow" },
};
export const skylineSites = [
    { name: "Tide Exchange", kind: "tidal", x: -392, z: -854, w: 137, d: 69, h: 405 },
    { name: "Meridian Observatory", kind: "disc", x: -192, z: -574, w: 73, d: 68, h: 214 },
    { name: "Central Registry", kind: "spire", x: -578, z: -970, w: 108, d: 99, h: 464 },
    { name: "North skyport", kind: "arch", x: -683, z: -588, w: 107, d: 58, h: 271 },
    { name: "Tide offices", kind: "terrace", x: -512, z: -754, w: 74, d: 67, h: 227 },
    { name: "Lamplight needle", kind: "spire", x: -863, z: -343, w: 80, d: 72, h: 348 },
    { name: "West exchange", kind: "terrace", x: -706, z: 148, w: 89, d: 65, h: 273 },
    { name: "South skyport", kind: "arch", x: -305, z: 624, w: 118, d: 84, h: 238 },
    { name: "Rocket terminal", kind: "spire", x: 72, z: 916, w: 94, d: 90, h: 386 },
    { name: "Lantern radio", kind: "disc", x: 491, z: 316, w: 73, d: 68, h: 202 },
    { name: "Harbour exchange", kind: "terrace", x: 581, z: -88, w: 76, d: 57, h: 212 },
    { name: "East registry", kind: "spire", x: 530, z: -607, w: 93, d: 83, h: 336 },
    { name: "Crown Gardens", kind: "terrace", x: 271, z: -770, w: 68, d: 75, h: 254 },
];
