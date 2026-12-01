// Each tier uses the same surveyed coach length, cab profile and door travel.
import * as T from "three";
import { palette as p, coat as f, patch, pigment, mix, slab, mergeParts, roundLoop } from "./railway-loft.js";
import { half, section, coachHull, coachBow } from "./skytrain-body.js";
export { palette as railPaint } from "./railway-loft.js";

function seatBack(parts, x, z) {
    const loops = [
        [0.76, 0.69, 0.12, -0.102],
        [0.83, 0.76, 0.135, -0.064],
        [0.835, 0.755, 0.132, 0.024],
        [0.78, 0.71, 0.115, 0.068],
    ];
    function at(dx, y, d) {
        return [x + dx, y + 0.99, z - 0.25 + d - 0.14 * y];
    }
    for (let i = 0; i < 3; i++) {
        const a = loops[i],
            b = loops[i + 1],
            paths = [a, b].map(([w, h, r]) => roundLoop(w, h, r, 3)),
            n = paths[0].length;
        pigment(
            parts,
            patch(
                n,
                1,
                (u, v) => {
                    const [dx, y] = paths[v][Math.round(n * u) % n];
                    return at(dx, y, v ? b[3] : a[3]);
                },
                true,
            ),
            i === 2 ? 0xd29a51 : 0x945e31,
            f.soft,
        );
    }
    for (const front of [true, false]) {
        const row = front ? loops[3] : loops[0],
            outline = roundLoop(...row.slice(0, 3), 3),
            n = outline.length;
        pigment(
            parts,
            patch(
                n,
                1,
                (u, v) => {
                    const [dx, y] = outline[Math.round(n * u) % n];
                    return at(dx * (1 - v), y * (1 - v), row[3]);
                },
                !front,
            ),
            front ? p.leather : 0x986b40,
            f.soft,
        );
    }
    for (const dx of [-0.204, 0, 0.204])
        pigment(
            parts,
            patch(1, 1, (u, v) => at(dx + 0.011 * u, mix(-0.247, 0.273, v), 0.07)),
            0x9a6b39,
            f.soft,
        );
}
function interior(parts) {
    slab(parts, 0, 0.023, 0, 2.92, 0.11, 6.97, 0x574738, f.soft);
    slab(parts, 0, 2.41, 0, 2.53, 0.16, 6.92, 0xbd9c69, f.enamel);
    for (const side of [-1, 1]) {
        slab(parts, side * 0.96, 2.249, 0, 0.12, 0.043, 6.55, 0xffc783, f.lens);
        slab(parts, side * 0.96, 2.282, 0, 0.2, 0.047, 6.74, p.bronze, f.nickel);
        for (const z of [-2.94, -1.66, 1.66, 2.94]) {
            // The back rises above the sill. Its rolled crown and vertical stitch lines
            // are visible through the saloon, even from the opposite platform.
            const x = side * 0.89;
            pigment(
                parts,
                new T.SphereGeometry(1, 12, 6).scale(0.41, 0.12, 0.32).translate(x, 0.58, z),
                0xa5723d,
                f.soft,
            );
            seatBack(parts, x, z);
            slab(parts, x - side * 0.382, 0.759, z + 0.011, 0.061, 0.068, 0.415, 0x8c653c, f.soft);
        }
        for (const z of [-3.25, 3.25]) {
            slab(parts, side * 0.972, 1.14, z, 0.57, 1.92, 0.074, 0x705239, f.soft);
            slab(parts, side * 0.67, 1.14, z, 0.043, 1.99, 0.088, p.brass, f.nickel);
        }
    }
    for (const z of [-2.43, 0, 2.43]) {
        const cap = new T.SphereGeometry(1, 14, 7).scale(0.228, 0.079, 0.228).translate(0, 2.205, z);
        pigment(parts, cap, 0xffcf87, f.lens);
        slab(parts, 0, 2.31, z, 0.14, 0.15, 0.14, p.brass, f.nickel);
    }
}
function leaf(parts, mid, windows) {
    // Build the external pressing around an actual opening with four connecting
    // panels. The outer face and window frame follow the lean of the body side.
    const loop = (w, h, r, y) => roundLoop(w, h, r, mid ? 2 : 4).map(([z, dy]) => [z, y + dy]);
    const rows = [
        [loop(0.787, 2.6, 0.045, 0.861), -0.011, p.bronze, f.nickel],
        [loop(0.765, 2.579, 0.043, 0.861), 0.006, p.chrome, f.nickel],
        [loop(0.733, 2.547, 0.05, 0.861), 0.018, 0xc3ae8e, f.nickel],
        [loop(0.472, 1.273, 0.099, 1.365), 0.018, 0xcab697, f.nickel],
        [loop(0.445, 1.245, 0.089, 1.365), 0.006, p.bronze, f.nickel],
        [loop(0.413, 1.214, 0.075, 1.365), -0.008, p.gasket, f.soft],
    ];
    function point(z, y, out) {
        return [1.54 - section(y)[0] - out, y, z];
    }
    const count = rows[0][0].length;
    for (let i = 1; i < rows.length; i++) {
        const outside = rows[i - 1],
            inside = rows[i];
        const g = patch(count, i === 3 ? (mid ? 2 : 4) : 1, (u, v) => {
            const k = Math.round(u * count) % count,
                a = outside[0][k],
                b = inside[0][k];
            return point(mix(a[0], b[0], v), mix(a[1], b[1], v), mix(outside[1], inside[1], v));
        });
        if (i === 3) {
            const pos = g.attributes.position,
                norm = g.attributes.normal;
            for (let j = 0; j < pos.count; j++) {
                const y = pos.getY(j),
                    t = (section(y + 0.004)[0] - section(y - 0.004)[0]) / 0.008,
                    inv = 1 / Math.hypot(1, t);
                norm.setXYZ(j, -inv, -t * inv, 0);
                g.attributes.uv.setXY(j, pos.getZ(j) * 1.8, y * 0.9);
            }
        }
        pigment(parts, g, inside[2], inside[3]);
    }
    const pane = rows.at(-1)[0];
    const paneMesh = patch(count, 1, (u, v) => {
        const [z, y] = pane[Math.round(u * count) % count];
        return point(z * (1 - v), mix(y, 1.365, v), -0.011);
    });
    if (mid) pigment(parts, paneMesh, 0x4c4c49, f.smoked);
    else {
        for (const z of [-0.4, 0.4]) {
            // Hinges and the fixed offside have distinct vertex tags in the same glass draw.
            pigment(windows, paneMesh.clone().translate(-1.54, 0, z), 0xffffff, f.stripe);
            pigment(windows, paneMesh.clone().rotateY(Math.PI).translate(1.54, 0, z), 0xffffff, f.smoked);
        }
        paneMesh.dispose();
    }
    if (!mid) {
        for (const z of [-0.336, 0.336]) {
            pigment(
                parts,
                patch(
                    1,
                    4,
                    (u, v) => {
                        const y = 0.11 + 1.96 * v;
                        return point(z + 0.011 * u, y, 0.022);
                    },
                    false,
                ),
                p.nickel,
                f.nickel,
            );
        }
        slab(parts, -0.034, 0.642, 0.269, 0.018, 0.125, 0.041, p.bronze, f.nickel);
    }
}
function bellows(parts, mid) {
    const divisions = mid ? 14 : 24,
        ribs = mid ? 5 : 8,
        folds = mid ? 2 : 3;
    const g = patch(divisions, ribs * folds, (u, v) => {
        const a = 2 * Math.PI * u,
            variation = 0.04 * Math.cos(2 * Math.PI * v * ribs);
        const bend = (n) => Math.sign(n) * Math.pow(Math.abs(n), 0.61);
        return [
            (1.452 + variation) * bend(Math.cos(a)),
            0.94 + (1.803 + variation) * bend(Math.sin(a)),
            0.91 * (v - 0.5),
        ];
    });
    pigment(parts, g, p.rubber, f.soft);
}
function farSet() {
    const car = [],
        nose = [];
    const belts = [
        [-0.91, -0.51, 0x6b6357, f.nickel],
        [-0.51, 0.2, p.nickel, f.nickel],
        [0.2, 0.435, 0x34435b, f.enamel],
        [0.435, 0.946, p.ivory, f.enamel],
        [0.946, 2.18, 0x3b464f, f.smoked],
        [2.18, 2.48, p.cobalt, f.enamel],
        [2.48, 2.7, p.nickel, f.nickel],
        [2.7, 2.837, p.nickel, f.nickel],
    ];
    for (const [lo, hi, c, grade] of belts) {
        for (const side of [-1, 1])
            pigment(
                car,
                patch(
                    1,
                    1,
                    (u, v) => {
                        const y = mix(lo, hi, v);
                        return [side * section(y)[0], y, mix(-3.77, 3.77, u)];
                    },
                    side > 0,
                ),
                lo === 2.18 ? 0x39444f : c,
                lo === 2.18 ? f.smoked : grade,
            );
        pigment(
            nose,
            patch(8, 1, (u, v) => {
                const y = mix(lo, hi, v),
                    [w, d] = section(y),
                    a = (u - 0.5) * Math.PI;
                return [w * Math.sin(a), y, half + d * Math.cos(a)];
            }),
            c,
            grade,
        );
    }
    slab(car, 0, -0.875, 0, 1.62, 0.069, 6.96, p.rubber, f.soft);
    return { farCar: mergeParts(car), farNose: mergeParts(nose) };
}
export function rollingStock() {
    const stock = farSet();
    for (const mid of [false, true]) {
        const parts = { car: [], nose: [], door: [], joint: [], windows: [], windshield: [] };
        coachHull(parts, mid);
        coachBow(parts, mid);
        leaf(parts.door, mid, parts.windows);
        bellows(parts.joint, mid);
        if (!mid) interior(parts.car);
        const door = mergeParts(parts.door);
        for (const z of [-0.4, 0.4]) parts.car.push(door.clone().rotateY(Math.PI).translate(1.54, 0, z));
        parts.door = [door];
        for (const [name, items] of Object.entries(parts)) {
            if (!items.length) continue;
            const id = mid ? "mid" + name[0].toUpperCase() + name.slice(1) : name;
            stock[id] = mergeParts(items);
        }
    }
    for (const [name, g] of Object.entries(stock)) g.name = name;
    return stock;
}
