// A lift address is its public boarding point, in metres on the walk grid.
// Its normal points out of the cabin toward the main walkway.
const liftRadius = 1.58;
const cabinOffset = 2.65;
const sites = {
    Exchange: [-63, -20, 0, -1],
    "Clock hall": [-46, -17, 1, 0],
    "Records gallery": [-11, -30, 0, 1],
    "East landing": [8, -28, 1, 0],
    "Pneumatic Post": [30, -4, 0, -1],
    "Rocket Market": [-62, 23, 0, 1],
};

// An inset boarding bay lets the market lift sit wholly behind the street kerb.
// The gallery and platform carry straight on behind the landing.
const [marketX, marketZ] = sites["Rocket Market"];
export const marketLiftBay = [marketX-4, marketZ-cabinOffset-2, 8, 6.7];

function landing(x, z, nx, nz, near, far, width, opening) {
    const a = [x + nx * near, z + nz * near],
        b = [x + nx * far, z + nz * far];
    return {
        rect: [
            Math.min(a[0], b[0]) - (Math.abs(nz) * width) / 2,
            Math.min(a[1], b[1]) - (Math.abs(nx) * width) / 2,
            Math.abs(nx) * (far - near) + Math.abs(nz) * width,
            Math.abs(nz) * (far - near) + Math.abs(nx) * width,
        ],
        // A gap in the outside rail exactly the width of the door or stair.
        gate: { x: a[0], z: a[1], alongX: Boolean(nz), halfWidth: opening / 2 },
    };
}
export function liftSite({ name, levels, address }) {
    const [x, z, nx, nz] = address || sites[name];
    return {
        name,
        x,
        z,
        nx,
        nz,
        yaw: Math.atan2(nx, nz),
        stops: levels,
        shaft: { x: x - nx * cabinOffset, z: z - nz * cabinOffset, r: liftRadius },
        landing: landing(x, z, nx, nz, -1.06, 3.62, 3.62, 1.88),
    };
}
export const shaft = (site) => site.shaft;
// Cabin-local coordinates, with 'front' along the direction of the doorway.
export function cabinPoint(site, side, front) {
    return { x: site.shaft.x + side * site.nz + front * site.nx, z: site.shaft.z - side * site.nx + front * site.nz };
}
