import { shell } from "./sections.js";
import { cyl, sleeve, paint as p } from "./kit.js";

// Build the three occupied floors on the original café's curved plan. Sections
// are measured from its back wall; the street door stays beneath the gallery.
export function cornerCafe(k, site) {
    const {
        cx,
        cz,
        front,
        doorZ,
        outline,
        rect: [, , w, d],
        h,
    } = site;
    function storey(y0, y1, width, depth, dx, colour, finish) {
        k.put(
            shell(outline, [
                [y0, width, depth, dx],
                [y1, width, depth, dx],
            ]),
            cx,
            0,
            cz,
            colour,
            finish,
        );
    }
    function perimeter(width, depth, dx) {
        return outline.map(([x, z]) => [cx + dx + (x * width) / 2, cz + (z * depth) / 2]);
    }
    // Space the mullions by real bay width rather than at the polygon corners.
    function bays(width, depth, dx, spacing, fn) {
        const pts = perimeter(width, depth, dx),
            sides = pts.map(([x, z], i) => {
                const [bx, bz] = pts[(i + 1) % pts.length],
                    len = Math.hypot(bx - x, bz - z);
                return { x, z, len, nx: (bx - x) / len, nz: (bz - z) / len };
            });
        const length = sides.reduce((total, s) => total + s.len, 0),
            count = Math.round(length / spacing);
        let j = 0,
            start = 0;
        for (let i = 0; i < count; i++) {
            const along = ((i + 0.5) * length) / count;
            while (along > start + sides[j].len) {
                start += sides[j++].len;
            }
            const s = sides[j],
                t = along - start;
            fn(s.x + s.nx * t, s.z + s.nz * t, Math.atan2(s.nx, s.nz), i);
        }
    }
    function windows(y0, y1, width, depth, dx, colour) {
        storey(y0, y1, width, depth, dx, colour, { window: true });
        bays(width + 0.055, depth + 0.055, dx, 2.08, (x, z, yaw, i) => {
            k.block(x, (y0 + y1) / 2, z, 0.14, y1 - y0, i % 3 === 0 ? 0.21 : 0.1, p.plaster, 0, { yaw });
        });
    }
    storey(0, 0.12, w, d, 0, p.stone);
    // Café floor and loggia. Both public leaves are set back a full person
    // behind the colonnade. The kitchen front wraps around the other end.
    const groundW = w - 2.78,
        groundD = d - 1.48,
        recess = -1.22;
    storey(0.12, 0.81, groundW, groundD, recess, p.stone);
    windows(0.81, 4.06, groundW, groundD, recess, p.glazing);
    storey(4.06, 4.55, groundW, groundD, recess, p.plaster);
    const doorX = front - 2.55;
    k.block(doorX, 1.53, doorZ, 0.1, 3.04, 2.4, p.recess);
    for (const z of [doorZ - 1.19, doorZ, doorZ + 1.19]) k.block(doorX + 0.083, 1.5, z, 0.13, 3.0, 0.105, p.metal);
    k.block(doorX + 0.16, 3.1, doorZ, 0.32, 0.22, 2.63, p.cap);
    // The shopfront beside the entrance has a deep sill and a warm interior
    // return. The glass picks up the sky as the player walks around the court.
    const shopZ = cz + 0.5;
    k.block(front - 2.5, 2.29, shopZ, 0.12, 2.87, 4.65, p.dining);
    k.block(front - 2.35, 1.28, shopZ, 0.32, 0.4, 4.32, p.plaster);
    k.block(front - 2.1, 2.34, shopZ, 0.04, 2.94, 4.77, p.glazing, 0, { glass: true });
    for (const z of [-2.39, 0, 2.39])
        k.block(front - 2.07, 2.34, shopZ + z, 0.1, 2.99, 0.068, p.brass);
    bays(w - 1.04, d - 1.04, 0, 3.8, (x, z) => {
        if (x > front - 2.15 && Math.abs(z - doorZ) < 2.68) return;
        k.put(cyl(0.24, 0.29, 4.48, 12), x, 2.32, z, p.plaster);
        k.put(cyl(0.48, 0.24, 0.38, 12), x, 4.43, z, p.cap);
    });
    // The first dining room curves around both corners under a continuous
    // eave. Its floor bands and setbacks are architectural depths even in clay.
    storey(4.53, 4.91, w, d, 0, p.cap);
    storey(4.91, 5.53, w - 0.12, d - 0.14, -0.025, p.plaster);
    storey(5.53, 5.78, w - 0.09, d - 0.1, -0.015, p.gallery);
    windows(5.78, 8.91, w - 3.25, d - 1.0, -1.36, p.glazing);
    const bowX = front - 3.65,
        bowR = 3.02;
    for (const z of [cz - 5.48, cz + 5.48]) {
        k.put(sleeve(bowR, 3.13, 0, Math.PI), bowX, 7.345, z, p.glazing, { glass: true });
        k.block(bowX + 0.76, 7.345, z, 0.14, 3.13, 5.35, p.dining);
        k.block(bowX + 1.02, 6.34, z, 0.47, 1.04, 3.64, p.gallery, 0.12);
        k.block(bowX + 1.35, 6.04, z, 0.66, 0.29, 3.59, p.stone, 0.12);
        for (const t of [-1.02, 1.02]) {
            k.put(cyl(0.07, 0.16, 0.68, 8), bowX + 1.96, 6.12, z + t, p.brass);
            k.put(cyl(0.45, 0.43, 0.1, 16), bowX + 1.96, 6.5, z + t, p.cap);
            k.put(cyl(0.032, 0.032, 0.49, 8), bowX + 1.64, 8.68, z + t, p.brass);
            k.put(cyl(0.31, 0.14, 0.21, 16), bowX + 1.64, 8.35, z + t, p.cap);
        }
        for (let i = 0; i < 14; i++) {
            const a = (i * Math.PI) / 7;
            k.put(cyl(0.065, 0.07, 3.13, 8), bowX + bowR * Math.cos(a), 7.345, z + bowR * Math.sin(a), p.plaster);
        }
    }
    for (const side of [-1, 1]) {
        k.block(front - 0.52, 6.25, cz + side * 2.7, 0.12, 0.94, 0.12, p.metal);
    }
    k.rod([front - 0.52, 6.73, cz - 2.76], [front - 0.52, 6.73, cz + 2.76], 0.068, p.metal);
    k.rod([front - 0.52, 6.01, cz - 2.76], [front - 0.52, 6.01, cz + 2.76], 0.044, p.plaster);
    storey(8.91, 9.12, w - 0.14, d - 0.15, -0.035, p.gallery);
    storey(9.12, 9.51, w, d, 0, p.cap);
    // A terrace separates the upper lounge from the public gallery level.
    // The rail follows the two inhabited bows around to their meeting point.
    const rail = perimeter(w - 0.34, d - 0.4, -0.03);
    for (let i = 0; i < rail.length; i++) {
        const [x, z] = rail[i],
            [bx, bz] = rail[(i + 1) % rail.length];
        if (Math.max(x, bx) < cx - 2.6) continue;
        k.rod([x, 10.53, z], [bx, 10.53, bz], 0.061, p.metal);
        k.rod([x, 9.77, z], [bx, 9.77, bz], 0.047, p.plaster);
    }
    bays(w - 0.34, d - 0.4, -0.03, 2.0, (x, z) => {
        if (x >= cx - 2.7) k.block(x, 10.02, z, 0.082, 1.02, 0.082, p.metal);
    });
    const upperW = w - 2.62,
        upperD = d - 3.7,
        back = -0.91;
    storey(9.5, 10.16, upperW, upperD, back, p.plaster);
    windows(10.16, 14.39, upperW - 0.18, upperD - 0.2, back - 0.03, p.glazing);
    storey(14.39, 14.88, upperW + 0.32, upperD + 0.36, back, p.cap);
    storey(14.88, 15.3, upperW + 0.07, upperD + 0.08, back, p.plaster);
    windows(15.3, 16.24, upperW - 1.56, upperD - 1.78, back - 0.21, p.gallery);
    storey(16.24, h, upperW - 0.92, upperD - 1.21, back - 0.2, p.cap);

    // Tables give the terrace a scale cue from the concourse. The public
    // door and its approach stay free, including beneath the canopy.
    for (const [x, z, y] of [
        [front - 1.35, cz + 2.3, 0.12],
        [front - 1.37, cz + 4.35, 0.12],
        [front - 1.47, cz, 5.78],
        [front - 1.32, cz + 0.1, 9.51],
        [front - 1.52, cz + 3.48, 9.51],
    ]) {
        k.put(cyl(0.11, 0.19, 0.64, 10), x, y + 0.32, z, p.metal);
        k.put(cyl(0.49, 0.46, 0.095, 16), x, y + 0.69, z, p.cap);
        if (y === 9.51) {
            k.put(cyl(0.032, 0.04, 2.0, 8), x, y + 1.54, z, p.metal);
            k.put(cyl(0.13, 0.94, 0.29, 12), x, y + 2.59, z, p.cap);
            k.put(cyl(0.94, 0.94, 0.075, 12), x, y + 2.41, z, p.gallery);
        }
        for (const side of [-1, 1]) {
            k.block(x, y + 0.22, z + side * 0.76, 0.42, 0.42, 0.39, p.stone, 0.1);
            k.block(x, y + 0.6, z + side * 0.92, 0.44, 0.42, 0.095, p.gallery, 0.04);
        }
    }
}
