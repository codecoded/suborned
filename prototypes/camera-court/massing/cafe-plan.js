import { buildings } from "../../../contracts/world/civic-block.json";
import office from "../../airmail/game/records/office_precinct.json";

const original = buildings.find((b) => b.id === "cafe");
const range = (axis) => {
    const values = original.polygon.map((p) => p[axis]);
    return Math.max(...values) - Math.min(...values);
};
const width = range(0),
    depth = range(1);
const [doorX, doorZ] = office.cafeDoor;
export const diningApron = { center: [-72.69, -10.11], width: 16.05, depth: 30.37, radius: 2.65 };
// The timber and opal lenses sit flush with the pavement, including at the door.
// Measure the full closed perimeter so the last two lights have the same spacing.
const [cx,cz] = diningApron.center;
const east = cx+diningApron.width/2, endZ = cz+diningApron.depth/2, startZ = cz-diningApron.depth/2;
const turn = 2.15;
function quarter(x,z,a) {
    return Array.from({length:9},(_,i)=>{
        const angle=a+Math.PI*i/16;
        return [x+turn*Math.cos(angle),z+turn*Math.sin(angle)];
    });
}
export const cafeBorder = {
    width: .20,
    paths: [[
        [2*cx-east+turn,startZ],
        ...quarter(east-turn,startZ+turn,-Math.PI/2),
        ...quarter(east-turn,endZ-turn,0),
        ...quarter(2*cx-east+turn,endZ-turn,Math.PI/2),
        ...quarter(2*cx-east+turn,startZ+turn,Math.PI),
    ]],
};
export const edgeLights = cafeBorder.paths.flatMap(path => {
    const lights = [];
    const length=path.slice(1).reduce((sum,[x,z],i)=>sum+Math.hypot(x-path[i][0],z-path[i][1]),0);
    const spacing=length/Math.round(length/3.15);
    let next=spacing/2;
    for (let i=1;i<path.length;i++) {
        const [x,z]=path[i-1], dx=path[i][0]-x, dz=path[i][1]-z, len=Math.hypot(dx,dz);
        for (;next<=len;next+=spacing) lights.push({x:x+dx*next/len,z:z+dz*next/len,dx:dx/len,dz:dz/len});
        next-=len;
    }
    return lights;
});
const north = -20.9;
// The October testbed plan, also used by the playable Handover in office_rooms.gd.
// Its three arcs form a long counter, an inside corner and a short round-ended wing.
const world = (u, v) => [doorX + ((2 - v) * width) / 10.4, north + ((9.4 - u) * depth) / 18.4];
const outline = [world(-9, 6)];
function arc(u, v, radius, from, to) {
    for (let i = 0; i <= 14; i++) {
        const a = ((from + ((to - from) * i) / 14) * Math.PI) / 180;
        outline.push(world(u + radius * Math.cos(a), v + radius * Math.sin(a)));
    }
}
arc(7.4, 4, 2, 90, -90);
const entry = outline.length;
arc(-3.6, 0.6, 1.4, 90, 180);
arc(-7, -2.4, 2, 0, -180);
const doorBack = doorX - 2.45;
const ground = [
    ...outline.slice(0, entry),
    [doorX, doorZ - 1.62],
    [doorBack, doorZ - 1.62],
    [doorBack, doorZ + 1.62],
    [doorX, doorZ + 1.62],
    ...outline.slice(entry),
];
const left = world(0, 6)[0];
export const cafeMass = {
    id: "cafe",
    rect: [left, north, width, depth],
    h: original.height,
    polygon: ground,
    outline,
    doorX,
    doorZ,
    doorBack,
    porch: [doorBack + 0.12, doorZ - 1.53, 2.59, 3.06],
};
export function insideCafe(x, z, margin = 0) {
    let inside = false;
    for (let i = 0, j = ground.length - 1; i < ground.length; j = i++) {
        const [ax, az] = ground[j],
            [bx, bz] = ground[i];
        if (az > z !== bz > z && x < ax + ((z - az) * (bx - ax)) / (bz - az)) inside = !inside;
        if (margin > 0) {
            const dx = bx - ax,
                dz = bz - az;
            const t = Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)));
            if ((x - ax - t * dx) ** 2 + (z - az - t * dz) ** 2 < margin * margin) return true;
        }
    }
    return inside;
}

// Four front tables retain their street addresses. Two pairs turn the corner
// into the court and along the sunny flank, with an aisle opposite the entrance.
const positions = [...office.tables.slice(0, 4), [-66.8, -10.55], [-67.2, -19.55], [-72.2, 3.68], [-77.1, 3.5]];
export const tables = positions.map(([x, z], i) => {
    const yaw = [0.16, 0.94, -0.14, 0.63, -0.36, 0.88, -0.16, 0.48][i];
    const chairs = Array.from({ length: i === 3 || i === 7 ? 2 : 3 }, (_, j) => {
        const a = yaw + (j * 2 * Math.PI) / (i === 3 || i === 7 ? 2 : 3);
        return { x: x + 0.94 * Math.sin(a), z: z + 0.94 * Math.cos(a), yaw: a + Math.PI };
    });
    return { x, z, chairs, parasol: [0, 2, 5, 6].includes(i) };
});
export const patioBeds = [
    [-65.2, -6.9, 0.72, 3.8],
    [-65.2, -20.85, 0.72, 2.96],
];
export function patioBlocked(x, z) {
    return (
        tables.some(
            (t) =>
                Math.abs(x - t.x) < 1.7 &&
                Math.abs(z - t.z) < 1.7 &&
                ((x - t.x) ** 2 + (z - t.z) ** 2 < 0.92 ** 2 ||
                    t.chairs.some((c) => (x - c.x) ** 2 + (z - c.z) ** 2 < 0.64 ** 2)),
        ) || patioBeds.some(([bx, bz, w, d]) => Math.abs(x - bx) < w / 2 + 0.29 && Math.abs(z - bz) < d / 2 + 0.29)
    );
}
