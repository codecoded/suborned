import { buildings } from "../../../contracts/world/civic-block.json";
import office from "../../airmail/game/records/office_precinct.json";

const original = buildings.find((b) => b.id === "cafe");
const entrance = original.entrances.find((e) => e.id === "cafe-entrance");
// The street door retains its Handover address. The north end sits just
// clear of the gallery, so the entrance is in the northern dining bay.
const dx = office.cafeDoor[0] - entrance.at[0],
    dz = 19.1;
const plan = original.polygon.map(([x, z]) => [x + dx, z + dz]);
const xs = plan.map((p) => p[0]),
    zs = plan.map((p) => p[1]);
const left = Math.min(...xs),
    front = Math.max(...xs),
    north = Math.min(...zs),
    south = Math.max(...zs);
const width = front - left,
    depth = south - north;
const cx = (left + front) * 0.5,
    cz = (north + south) * 0.5;
const corners = plan.filter(([x, z], i) => {
    const a = plan[(i + plan.length - 1) % plan.length],
        b = plan[(i + 1) % plan.length];
    return Math.abs((x - a[0]) * (b[1] - z) - (z - a[1]) * (b[0] - x)) > 0.0001;
});
const planes = corners.map(([x, z], i) => {
    const [bx, bz] = corners[(i + 1) % corners.length],
        ex = bx - x,
        ez = bz - z,
        len = Math.hypot(ex, ez);
    return [x, z, -ez / len, ex / len];
});
export const cafeMass = {
    id: "cafe",
    rect: [left, north, width, depth],
    h: original.height,
    polygon: corners,
    cx,
    cz,
    front,
    doorZ: office.cafeDoor[1],
    outline: corners.map(([x, z]) => [(2 * (x - cx)) / width, (2 * (z - cz)) / depth]).reverse(),
    porch: [front - 2.22, office.cafeDoor[1] - 2.62, 2.64, 5.24],
};
export function insideCafe(x, z, margin = 0) {
    return planes.every(([ax, az, nx, nz]) => (x - ax) * nx + (z - az) * nz >= -margin);
}
