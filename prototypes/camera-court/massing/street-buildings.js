import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { section, vault, shell, rounded } from "./sections.js";
import { masses } from "./plan.js";

// All positions below are relative to the existing parcel. The visible walls
// can recede within it; the front door always addresses its original pavement.
function cafe(k, leg, bar) {
    const [x, z, w, d] = leg.rect,
        [, , backWidth, backDepth] = bar.rect;
    // One continuous L. The outside tips are round, the inside elbow sweeps
    // back to the bar. Insetting the same plan leaves a sheltered booth end.
    function outline(inset) {
        const a = inset,
            b = w - inset,
            end = d - inset,
            tip = backWidth - inset,
            lip = backDepth - inset;
        const r = (b - a) / 2,
            nose = (lip - a) / 2;
        const s = new T.Shape();
        s.moveTo(a + 0.68, -a);
        s.lineTo(tip - nose, -a);
        s.absarc(tip - nose, -a - nose, nose, Math.PI / 2, -Math.PI / 2, true);
        s.lineTo(b + 1.7, -lip);
        s.quadraticCurveTo(b, -lip, b, -lip - 1.7);
        s.lineTo(b, -end + r);
        s.absarc(a + r, -end + r, r, 0, -Math.PI, true);
        s.lineTo(a, -a - 0.68);
        s.quadraticCurveTo(a, -a, a + 0.68, -a);
        s.closePath();
        return s;
    }
    function slab(inset, bottom, thickness, color, wing = false) {
        const g = new T.ExtrudeGeometry(outline(inset), {
            depth: thickness,
            bevelEnabled: false,
            curveSegments: 8,
        }).rotateX(-Math.PI / 2);
        if (wing) {
            // The wing lifts at the two rounded tips; its underside follows
            // the same curve. The high crown is the booth's clerestory.
            const pos = g.attributes.position;
            for (let i = 0; i < pos.count; i++) {
                const end = Math.max(pos.getZ(i) / d, pos.getX(i) / backWidth);
                pos.setY(i, pos.getY(i) + 0.94 * end * end);
            }
            g.computeVertexNormals();
        }
        k.put(g, x, bottom, z, color);
    }
    slab(0.12, 0, 0.09, p.stone);
    // A tucked-away kitchen spine faces an open service loggia. The wing
    // runs from the two-storey rounded dining booth to the street counter.
    k.block(x + 0.82, 1.5, z + d * 0.49, 1.4, 3.0, d * 0.67, p.stone, 0.42);
    k.block(x + 1.72, 0.65, z + 7.9, 0.64, 1.22, 4.1, p.cap, 0.22);
    k.block(x + backWidth * 0.49, 1.42, z + 1.11, backWidth * 0.71, 2.82, 1.75, p.plaster, 0.6);
    k.block(x + backWidth * 0.75, 0.71, z + 2.12, backWidth * 0.33, 1.37, 1.3, p.stone, 0.53);
    for (const dz of [4.85, 9.2, 13.2]) {
        k.rod([x + 1.64, 0.09, z + dz], [x + 1.67, 2.07, z + dz], 0.12, p.cap);
        k.rod([x + 1.67, 2.07, z + dz], [x + w - 0.38, 3.16 + 0.9 * (dz / d) ** 2, z + dz], 0.1, p.cap);
    }
    slab(0.04, 2.99, 0.18, p.stone, true);
    slab(-0.35, 3.15, 0.22, p.cap, true);
    const cx = x + w / 2,
        cz = z + d - 2.68,
        rad = 1.82;
    k.put(cyl(rad, rad - 0.18, 0.66, 32), cx, 0.39, cz, p.stone);
    k.put(cyl(rad - 0.33, rad - 0.33, 2.53, 32), cx, 1.94, cz, p.shade);
    k.put(cyl(rad + 0.13, rad - 0.03, 0.3, 32), cx, 3.22, cz, p.cap);
    k.put(cyl(rad - 0.15, rad - 0.15, 1.73, 32), cx, 4.23, cz, p.shade);
    k.put(cyl(rad + 0.2, rad + 0.28, 0.27, 32), cx, 5.19, cz, p.cap);
    k.put(cyl(rad * 0.73, rad * 1.08, 0.31, 32), cx, 5.47, cz, p.plaster);
    for (let i = 0; i < 12; i++) {
        const a = (i * Math.PI) / 6,
            dx = Math.sin(a),
            dz = Math.cos(a);
        k.put(cyl(0.074, 0.087, 2.53, 8), cx + dx * (rad - 0.1), 1.94, cz + dz * (rad - 0.1), p.cap);
        k.put(cyl(0.068, 0.073, 1.65, 8), cx + dx * (rad - 0.08), 4.25, cz + dz * (rad - 0.08), p.cap);
    }
}

function exchange(k, x, z, w, d, h) {
    const spring = h * 0.67,
        rise = h - spring;
    // The first and last ribs stand clear of recessed glazed end walls.
    for (const s of [-1, 1]) {
        k.block(x + s * (w / 2 - 0.48), spring / 2, z, 0.9, spring, d - 0.18, p.stone);
        k.block(x + s * (w / 2 - 1.05), 1.63, z, 1.23, 3.26, d - 0.48, p.recess);
    }
    k.block(x, spring * 0.44, z - 0.5, w - 1.6, spring * 0.88, d - 3.1, p.stone, 0.18);
    const lunette = [
        [-w * 0.43, 0],
        [w * 0.43, 0],
    ];
    for (let i = 0; i <= 16; i++) {
        const a = (i * Math.PI) / 16;
        lunette.push([w * 0.425 * Math.cos(a), rise * 0.84 * Math.sin(a)]);
    }
    for (const s of [-1, 1]) {
        const front = z + s * (d / 2 - 0.92);
        k.put(section(lunette, 0.12), x, spring, front, p.recess);
        for (const t of [-0.3, -0.15, 0, 0.15, 0.3]) {
            const top = rise * 0.84 * Math.sqrt(1 - (t / 0.425) ** 2);
            k.block(x + t * w, spring + top / 2, front + s * 0.09, 0.12, top, 0.15, p.plaster);
        }
        k.block(x, spring - 0.17, front, w - 0.68, 0.34, 0.5, p.cap);
    }
    k.put(vault(w - 0.4, rise - 0.2, 0.25, d - 0.44), x, spring, z, p.stone);
    for (const t of [-0.48, -0.17, 0.17, 0.48]) {
        k.put(vault(w, rise, 0.4, 0.27), x, spring, z + d * t, p.cap);
        for (const s of [-1, 1]) k.block(x + s * (w / 2 - 0.23), spring / 2, z + d * t, 0.46, spring, 0.31, p.cap);
    }
    const end = z + d / 2,
        entrySpring = 4.2,
        clear = w * 0.81;
    for (const s of [-1, 1])
        k.block(x + s * (clear / 2 - 0.28), entrySpring / 2, end - 0.59, 0.56, entrySpring, 1.16, p.cap);
    k.put(vault(clear, 3.6, 0.46, 1.16), x, entrySpring, end - 0.59, p.cap);
    for (const t of [-0.25, 0, 0.25]) {
        const doorX = x + t * w;
        k.block(doorX, 1.8, end - 1.98, 2.54, 3.6, 0.18, p.recess, 0.12);
        k.block(doorX, 1.8, end - 1.86, 0.12, 3.6, 0.12, p.plaster);
    }
}

function newsroom(k, x, z, w, d, h) {
    const wall = h * 0.69,
        roof = h - wall,
        span = w / 3;
    k.block(x, wall * 0.42, z - 0.74, w - 0.42, wall * 0.84, d - 1.48, p.stone, 0.25);
    k.block(x, wall * 0.91, z, w, wall * 0.18, d, p.stone);
    // Long printing bays below a northlight roof. The tall side of each tooth
    // is a recessed clerestory; the sloping roof casts its own shadow on it.
    for (let i = 0; i < 3; i++) {
        const start = x - w / 2 + i * span;
        k.put(
            section(
                [
                    [0, 0],
                    [span * 0.89, roof],
                    [span, 0.18],
                    [span, 0],
                ],
                d - 0.48,
            ),
            start,
            wall,
            z,
            p.stone,
        );
        k.put(
            section(
                [
                    [-0.045, 0.11],
                    [span * 0.89, roof + 0.035],
                    [span * 0.895, roof - 0.2],
                    [0, -0.14],
                ],
                d,
            ),
            start,
            wall,
            z,
            p.cap,
        );
        k.block(start + span * 0.907, wall + roof * 0.48, z, 0.16, roof * 0.88, d - 0.57, p.recess, 0, { roll: -0.08 });
        for (const q of [-0.42, 0, 0.42])
            k.block(start + span * 0.912, wall + roof * 0.48, z + d * q, 0.18, roof * 0.91, 0.13, p.cap, 0, {
                roll: -0.08,
            });
        const front = z + d / 2;
        const pylon = [
            [0, 0],
            [0.47, 0],
            [1.32, wall * 0.7],
            [1.87, wall * 0.91],
            [0.63, wall * 0.91],
        ];
        k.put(section(pylon, 0.78), start, 0, front - 0.41, p.plaster);
        k.block(start + span * 0.5, 1.96, front - 1.45, span * 0.68, 3.92, 0.17, p.recess, 0.1);
        k.block(start + span * 0.56, 4.28, front - 1.06, span * 0.88, 0.36, 1.08, p.cap, 0.08);
        k.block(start + span * 0.55, wall * 0.67, front - 1.38, span * 0.64, 1.67, 0.15, p.shade);
    }
}

function clockHall(k, x, z, w, d, h) {
    // The central axis is also a public route at 24 m. Only the cheek walls
    // intersect the bridge section. The dial hangs ABOVE its headroom.
    const spring = h + 0.52,
        rise = w * 0.44,
        sill = 22.86;
    for (const s of [-1, 1]) {
        const pier = x + s * w * 0.399;
        k.block(pier, spring / 2, z, w * 0.19, spring, d, p.stone, 0.26);
        for (const q of [-1, 1])
            k.block(
                pier + s * w * 0.032,
                (spring + 1.25) / 2,
                z + q * d * 0.422,
                w * 0.075,
                spring + 1.25,
                0.68,
                p.cap,
                0.1,
            );
    }
    const entrySpring = 5.85,
        entryRise = 5.3,
        half = w * 0.316;
    const underside = [
        [-half, sill - 0.24],
        [half, sill - 0.24],
    ];
    for (let i = 0; i <= 20; i++) {
        const a = (i * Math.PI) / 20;
        underside.push([Math.cos(a) * half, entrySpring + Math.sin(a) * entryRise]);
    }
    k.put(section(underside, d - 0.94), x, 0, z, p.stone);
    for (const q of [-0.45, 0.45])
        k.put(vault(2 * half + 0.28, entryRise + 0.1, 0.38, 0.55), x, entrySpring, z + d * q, p.cap);
    for (const s of [-1, 1]) k.block(x + s * (half - 0.1), entrySpring / 2, z, 0.38, entrySpring, d, p.cap);

    k.block(x, sill - 0.18, z, w - 0.12, 0.36, d, p.cap);
    for (const q of [-0.44, 0.44]) k.put(vault(w * 1.01, rise, 0.62, 0.68), x, spring, z + d * q, p.cap);
    k.put(vault(w * 0.94, rise - 0.14, 0.32, d * 0.89), x, spring, z, p.stone);
    const radius = 1.63,
        cy = spring + rise - radius - 0.38;
    for (const side of [-1, 1]) {
        const cz = z + side * d * 0.423;
        k.put(cyl(radius, radius, 0.2, 36).rotateX(Math.PI / 2), x, cy, cz, p.shade);
        k.put(new T.TorusGeometry(radius, 0.115, 6, 36), x, cy, cz + side * 0.12, p.cap);
        const face = cz + side * 0.147;
        for (let i = 0; i < 12; i++) {
            const a = (i * Math.PI) / 6;
            k.block(
                x + Math.sin(a) * 1.3,
                cy + Math.cos(a) * 1.3,
                face,
                0.087,
                i % 3 === 0 ? 0.27 : 0.13,
                0.038,
                p.cap,
                0,
                { roll: -a },
            );
        }
        k.rod([x, cy, face], [x - 0.61, cy + 0.53, face], 0.095, p.plaster);
        k.rod([x, cy, face], [x + 0.71, cy + 0.83, face], 0.073, p.plaster);
    }
}

function records(k, x, z, w, d, h) {
    const front = z + d / 2;
    // Successive portals have real returns and shadowed soffits. The public
    // entrance sits at the back of a tall reveal on the original front axis.
    k.block(x, h / 2, z - 1.76, w, h, d - 3.52, p.stone, 0.62);
    k.block(x, 3.6, front - 3.47, 5.4, 7.2, 0.24, p.recess, 0.08);
    for (const s of [-1, 1]) {
        k.block(x + s * w * 0.379, h * 0.5, front - 1.81, w * 0.242, h, 3.61, p.plaster, 0.35);
        for (let i = 0; i < 3; i++) {
            const span = 9.15 - 1.53 * i,
                top = 14.05 - 1.87 * i,
                cz = front - 0.34 - i * 0.92;
            k.block(x + s * (span * 0.5 - 0.25), top / 2, cz, 0.51, top, 0.73, p.cap, 0.06);
            if (s === 1) k.block(x, top - 0.32, cz, span - 0.96, 0.64, 0.73, p.cap, 0.065);
        }
    }
    k.block(x, h - 0.85, front - 1.72, w - 1.8, 1.7, 3.41, p.plaster, 0.15);
}

function dispatch(k, x, z, w, d, h) {
    k.block(x - 0.54, h * 0.39, z, w - 1.08, h * 0.78, d, p.stone, 0.42);
    k.block(x + w * 0.26, 1.54, z, w * 0.15, 3.06, d - 0.67, p.recess, 0.19);
    for (const t of [-0.43, 0, 0.43]) k.block(x + w * 0.36, 1.58, z + d * t, 0.24, 3.16, 0.29, p.plaster);
    const hood = [
        [-w * 0.49, 2.82],
        [w * 0.49, 3.75],
        [w * 0.51, h],
        [-w * 0.49, 3.29],
    ];
    k.put(section(hood, d + 0.13), x, 0, z, p.cap);
}
function quayHouse(k, x, z, w, d, h) {
    const end = [
        [0, w, d],
        [h * 0.46, w, d],
        [h * 0.46, w * 0.82, d * 0.8, 0, -d * 0.08],
        [h * 0.78, w * 0.82, d * 0.8, 0, -d * 0.08],
        [h * 0.78, w * 0.59, d * 0.61, 0, -d * 0.16],
        [h, w * 0.59, d * 0.61, 0, -d * 0.16],
    ];
    k.put(shell(rounded, end), x, 0, z, p.stone, { tower: true, floors: true });
    k.block(x - w * 0.32, h * 0.51, z - d * 0.34, w * 0.27, h * 1.02, d * 0.21, p.plaster, 0.25);
    for (const [f, width, depth, offset] of [
        [0.46, 1, 1, 0],
        [0.78, 0.84, 0.84, -0.08],
    ])
        k.block(x, h * f, z + d * offset, w * width + 0.26, 0.39, d * depth + 0.28, p.cap, w * 0.35);
}

export function frontages(k, plots = masses) {
    const leg = plots.find((m) => m.id === "cafe");
    if (leg)
        cafe(
            k,
            leg,
            plots.find((m) => m.id === "cafe_return"),
        );
    for (const {
        id,
        rect: [left, top, w, d],
        h,
    } of plots) {
        const x = left + w / 2,
            z = top + d / 2;
        if (id === "exchange") exchange(k, x, z, w, d, h);
        else if (id === "newsroom") newsroom(k, x, z, w, d, h);
        else if (id === "clock_hall") clockHall(k, x, z, w, d, h);
        else if (id === "records") records(k, x, z, w, d, h);
        else if (id === "dispatch") dispatch(k, x, z, w, d, h);
        else if (id === "quay_house") quayHouse(k, x, z, w, d, h);
        else if (id === "records_wing" || id === "records_annex") {
            const side = id === "records_wing" ? Math.sign(x) : 1;
            k.block(x, h * 0.45, z, w * 0.79, h * 0.9, d * 0.86, p.stone, 0.34);
            for (const t of [-0.34, 0, 0.34]) {
                const top = h * (0.94 - 0.13 * Math.abs(t) + t * 0.21);
                k.block(x + side * w * 0.19, top / 2, z + t * d, w * 0.62, top, d * 0.16, p.cap, 0.12);
            }
            k.block(x - side * w * 0.25, h * 0.5, z - d * 0.12, w * 0.28, h, d * 0.43, p.plaster, 0.22);
        } else if (id === "tickets") {
            k.block(x, 1.39, z, w - 0.73, 2.78, d - 0.3, p.shade, 0.4);
            k.block(x, 0.52, z, w - 0.12, 0.98, d - 0.05, p.stone, 0.32);
            k.put(
                section(
                    [
                        [-w / 2, 2.66],
                        [-w * 0.23, 2.84],
                        [w * 0.47, 3.66],
                        [w / 2, h],
                        [w * 0.44, 3.32],
                        [-w / 2, 2.48],
                    ],
                    d + 0.42,
                ),
                x,
                0,
                z,
                p.cap,
            );
        } else if (id === "filing") {
            k.block(x, h * 0.46, z, w - 0.25, h * 0.92, d - 0.27, p.stone, 0.18);
            k.block(x, 1.72, z + d * 0.4, w - 1.0, 1.09, 0.16, p.recess);
            k.block(x, h - 0.18, z, w, 0.36, d + 0.38, p.cap, 0.12);
            for (const t of [-0.29, 0, 0.29]) k.block(x + w * t, 1.72, z + d * 0.46, 0.14, 1.15, 0.15, p.plaster);
        }
    }
}
