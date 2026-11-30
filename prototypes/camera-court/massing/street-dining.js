import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { cafeMass, diningApron, tables, patioBeds } from "./cafe-plan.js";

const coral = 0xdc8a77;
function parasol(k, x, z, colour) {
    k.put(cyl(0.037, 0.048, 2.35, 8), x, 1.22, z, p.brass);
    for (let i = 0; i < 8; i++) {
        const segment = new T.CylinderGeometry(0.09, 1.18, 0.41, 3, 1, true, (i * Math.PI) / 4, Math.PI / 4);
        k.put(segment, x, 2.26, z, i % 2 ? p.cap : colour);
    }
    k.put(cyl(0.064, 0.07, 0.11, 8), x, 2.51, z, p.brass);
}
function chair(k, c, colour) {
    const { x, z, yaw } = c,
        dx = Math.sin(yaw),
        dz = Math.cos(yaw);
    k.put(cyl(0.105, 0.25, 0.11, 12), x, 0.07, z, p.metal);
    k.put(cyl(0.075, 0.105, 0.31, 10), x, 0.26, z, p.metal);
    k.put(cyl(0.29, 0.19, 0.12, 16), x, 0.44, z, p.cap);
    k.put(cyl(0.264, 0.264, 0.06, 16), x, 0.53, z, colour);
    // A curved bucket back on a tulip base. The open side faces the table.
    const back = new T.CylinderGeometry(0.35, 0.28, 0.42, 14, 1, true, 0.62 * Math.PI, 0.76 * Math.PI);
    k.put(back, x - dx * 0.02, 0.69, z - dz * 0.02, p.cap, { yaw });
    k.put(back.clone().scale(-0.97, 0.96, 0.97), x - dx * 0.02, 0.69, z - dz * 0.02, colour, { yaw });
}
function patron(k, c, coat, i) {
    const { x, z, yaw } = c,
        dx = Math.sin(yaw),
        dz = Math.cos(yaw),
        sx = Math.cos(yaw),
        sz = -Math.sin(yaw);
    k.put(cyl(0.18, 0.21, 0.46, 9), x, 0.88, z, coat);
    k.put(new T.SphereGeometry(0.145, 10, 8).scale(0.9, 1.15, 0.9), x, 1.26, z, i % 2 ? 0xaa7960 : 0xe4c3a3);
    k.put(cyl(0.138, 0.15, 0.075, 10), x, 1.38, z, 0x504948);
    for (const side of [-1, 1]) {
        const a = x + sx * side * 0.115,
            b = z + sz * side * 0.115;
        k.rod([a, 0.56, b], [a + dx * 0.34, 0.49, b + dz * 0.34], 0.09, 0x596168);
        k.rod([a + dx * 0.34, 0.49, b + dz * 0.34], [a + dx * 0.38, 0.09, b + dz * 0.38], 0.078, 0x596168);
        k.rod([x + sx * side * 0.2, 1.03, z + sz * side * 0.2], [a + dx * 0.31, 0.84, b + dz * 0.31], 0.066, coat);
    }
}
export function streetDining(k) {
    const [midX, midZ] = diningApron.center;
    k.block(midX, 0.005, midZ, 16.4, 0.01, 30.72, 0x82a39b, 2.8);
    k.block(midX, 0.012, midZ, diningApron.width, 0.008, diningApron.depth, 0xdfd1bb, diningApron.radius, {
        pavers: true,
    });
    const end = midX + 8.02,
        start = cafeMass.doorBack;
    for (const dz of [-1.36, 1.36])
        k.block((start + end) / 2, 0.019, cafeMass.doorZ + dz, end - start, 0.005, 0.09, 0x8baaa0);
    tables.forEach((t, i) => {
        k.put(cyl(0.11, 0.29, 0.12, 12), t.x, 0.07, t.z, p.metal);
        k.put(cyl(0.073, 0.09, 0.64, 10), t.x, 0.43, t.z, p.metal);
        k.put(cyl(0.58, 0.56, 0.085, 24), t.x, 0.775, t.z, p.brass);
        k.put(cyl(0.573, 0.577, 0.047, 24), t.x, 0.831, t.z, p.cap);
        if (t.parasol) parasol(k, t.x, t.z, i % 3 === 0 ? coral : p.gallery);
        t.chairs.forEach((c, j) => {
            chair(k, c, i % 2 ? p.gallery : coral);
            if ((i + j * 3) % 5 === 0) patron(k, c, [0x718da0, 0xaf7863, 0x638878][i % 3], i);
        });
    });
    for (const [x, z, w, d] of patioBeds) {
        k.block(x, 0.27, z, w, 0.53, d, p.stone, 0.29);
        k.block(x, 0.55, z, w + 0.06, 0.12, d + 0.06, p.cap, 0.29);
        for (let t = -d / 2 + 0.42; t < d / 2; t += 0.52)
            k.put(new T.IcosahedronGeometry(1, 0).scale(0.39, 0.38, 0.48), x, 0.77, z + t, 0x769279);
    }
}
