import { recordsShell } from "./records-shell.js";
import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { section, vault, shell, chamfer } from "./sections.js";
import { recordsPortal } from "./records-flagship.js";
import { cornerCafe } from "./corner-cafe.js";
import { masses, ticketHall } from "./plan.js";
import { quayHouse } from "./quay-exchange.js";
import { terraces } from "./terraces.js";
import { finish } from "./architectural-finishes.js";

// All positions below are relative to the existing parcel. The visible walls
// can recede within it; the front door always addresses its original pavement.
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
        k.put(section(lunette, 0.12), x, spring, front, p.glazing, { window: true });
        for (const t of [-0.3, -0.15, 0, 0.15, 0.3]) {
            const top = rise * 0.84 * Math.sqrt(1 - (t / 0.425) ** 2);
            k.block(x + t * w, spring + top / 2, front + s * 0.09, 0.12, top, 0.15, p.plaster);
        }
        k.block(x, spring - 0.17, front, w - 0.68, 0.34, 0.5, p.cap);
    }
    k.put(vault(w - 0.4, rise - 0.2, 0.25, d - 0.44), x, spring, z, p.gallery);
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
        k.block(start + span * 0.907, wall + roof * 0.48, z, 0.16, roof * 0.88, d - 0.57, p.glazing, 0, {
            window: true,
            roll: -0.08,
        });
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
        // The flared printing-bay piers carry the street frieze. Ease out of the angled stem
        // into a capstone with a bed joint and a drip projecting beyond the masonry face.
        const bearing = wall*.82;
        k.put(shell(chamfer,[
            [bearing-.64,.91,.76],[bearing-.42,1.01,.86,.035,.025],
            [bearing-.26,1.21,1.02,.065,.055],[bearing-.16,1.41,1.19,.085,.077],
            [bearing-.12,1.45,1.20,.09,.08],[bearing-.101,1.39,1.16,.09,.08],
            [bearing-.072,1.57,1.31,.095,.10],[bearing+.07,1.57,1.31,.095,.10]
        ]),start+1.02,0,front-.395,p.stone);
        k.block(start + span * 0.5, 1.96, front - 1.45, span * 0.68, 3.92, 0.17, p.recess, 0.1);
        k.block(start + span * 0.56, 4.28, front - 1.06, span * 0.88, 0.36, 1.08, p.cap, 0.08);
        k.block(start + span * 0.55, wall * 0.67, front - 1.38, span * 0.64, 1.67, 0.15, p.glazing, 0, {
            window: true,
        });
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
        k.put(cyl(radius, radius, 0.2, 36).rotateX(Math.PI / 2), x, cy, cz, p.gallery);
        k.put(new T.TorusGeometry(radius, 0.115, 6, 36), x, cy, cz + side * 0.12, p.brass);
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

function records(k, x, z, w, d, h, interior) {
    const front = z + d / 2;
    // Successive portals have real returns and shadowed soffits. The public
    // entrance sits at the back of a tall reveal on the original front axis.
    if (interior) recordsShell(k, x, z, w, d, h);
    else {
        k.block(x, h / 2, z - 1.76, w, h, d - 3.52, p.stone, 0.62);
        k.block(x, 3.6, front - 3.47, 5.4, 7.2, 0.24, p.recess, 0.08);
    }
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
    recordsPortal(k,x,front,w,interior);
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
// The drain shoes turn back into the wall. Each saddle and the enamel board
// shares the corresponding building's opaque batch and visibility.
function serviceFront(k, id, left, top, w, d) {
    const annex = id === "records_annex";
    const face = left + (annex ? .105*w : 0);
    const z = top + d*(annex ? .25 : .77), x = face-.108;
    const crown = annex ? 4.65 : 2.97;
    k.rod([face+.01,crown,z],[x,crown-.16,z],.057,p.metal);
    k.rod([x,crown-.16,z],[x,.37,z],.057,p.metal);
    k.rod([x,.37,z],[face+.045,.19,z],.075,p.metal);
    for (const y of [.53,1.68,crown-.40]) {
        k.block(face-.045,y,z,.10,.062,.21,p.brass,.012);
        k.rod([x,y-.035,z],[x,y+.035,z],.071,p.metal);
    }
    if (annex) {
        const mid = top+d*.65;
        k.block(face-.055,2.16,mid,.11,.97,2.81,p.brass,.04);
        k.put(new T.PlaneGeometry(2.75,.91).rotateY(-Math.PI/2),
            face-.112,2.16,mid,p.upper,{surface:finish.enamel,surfaceUV:true});
    }
}
export function frontages(k, plots = masses, furnishedCafe = false, originalLandmarks = false) {
    const cafe = plots.find((m) => m.id === "cafe");
    if (cafe) {
        k.section?.("cafe");
        cornerCafe(k, cafe, furnishedCafe);
    }
    for (const {
        id,
        rect: [left, top, w, d],
        h,
    } of plots) {
        k.section?.(id);
        const x = left + w / 2,
            z = top + d / 2;
        if (id === "exchange" || id === "records") {
            const base = id === "records" ? terraces[0].h : terraces[1].h;
            k.block(x, (base - 0.03) / 2, z, w + 0.15, base - 0.03, d + 0.15, p.stone, 0.12);
            const raised = {
                section: (name) => k.section(name),
                block: (px, y, pz, ...args) => k.block(px, y + base, pz, ...args),
                put: (g, px, y, pz, ...args) => k.put(g, px, y + base, pz, ...args),
            };
            const build = id === "records" ? records : exchange;
            build(raised, x, z, w, d, h - base, originalLandmarks);
        } else if (id === "newsroom") newsroom(k, x, z, w, d, h);
        else if (id === "clock_hall") clockHall(k, x, z, w, d, h);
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
            // Envelope for the layout study and offline light bake. Godot supplies the
            // textured ticket-office mesh on this parcel when it instantiates the district.
            const [, top, , depth] = ticketHall.rect;
            const cz = top + depth/2;
            for (const [name,[dx,dz,fw,fd,fh]] of Object.entries(ticketHall.fixtures)) {
                const cx=left+dx+fw/2, zc=top+dz+fd/2;
                const colour = name==="clockMast" ? 0xaa503b : name==="desk" ? 0x6d4935 : p.plaster;
                k.block(cx,fh/2,zc,fw,fh,fd,colour,.07);
                if (name==="desk") k.block(cx,fh,zc,fw+.035,.045,fd+.035,p.metal,.07);
            }
            for (const [dx,dz] of ticketHall.posts) k.put(cyl(.12,.19,2.98,14),left+dx,1.49,top+dz,p.metal);
            k.block(x,3.01,cz,w,.09,depth,p.cap,.70);
            k.block(x,3.21,cz,w+.03,.32,depth+.02,p.cap,.85);
            k.block(x+.17,3.53,cz-.05,w-.49,.36,depth-.55,0x802f2c,.79);
            k.put(vault(1.60,.57,.07,6.44).rotateY(Math.PI/2),x+.42,3.82,cz-.22,0xbb7534);
        } else if (id === "records_control" && !originalLandmarks) {
            // The street study uses the same footprint as the working Godot cabinet.
            k.block(x,.085,z,w,.17,d,p.stone,.065);
            k.block(x,.87,z,w-.11,1.40,d-.10,0x344b5b,.12);
            k.block(left+.42,.82,z,.73,1.29,d-.13,0x86a5b0,.09);
            k.block(x,h-.11,z,w-.05,.22,d-.04,p.cap,.14);
            k.block(left+.055,.88,z+.35,.035,1.12,.36,p.plaster,.02);
        }
        if (id === "records_annex" || id === "dispatch") serviceFront(k,id,left,top,w,d);
    }
    k.section?.("");
}
