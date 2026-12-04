import { SphereGeometry } from "three";
import { paint as p, cyl } from "./kit.js";
import { terraces, marketColumns, marketHall } from "./terraces.js";
import { fascia, grip, joint } from "./transit-trim.js";
import { railPost } from "./public-railing.js";
import { vault } from "./sections.js";
import { finish } from "./architectural-finishes.js";
import { recordsTreads } from "./records-stair.js";

export function raisedEntrances(k) {
    for (const t of terraces) {
        const [x, z, w, d] = t.rect;
        const records = t === terraces[0];
        k.block(x + w / 2, t.h / 2, z + d / 2, w, t.h, d, p.stone, 0, { pavers: true });
        if (records) {
            recordsTreads(k,t);
        } else {
            k.block(x + w / 2, t.h - 0.07, z + d / 2, w + 0.035, 0.14, d + 0.035, p.cap, 0, { pavers: true });
            for (const s of t.treads) {
                const [a, b, c, e] = s.rect;
                k.block(a + c / 2, s.h / 2, b + e / 2, c, s.h, e, p.plaster, 0, { pavers: true });
                k.block(a + c / 2, s.h - 0.025, b + e / 2, c + 0.014, 0.046, e + 0.014, p.cap, 0, { pavers: true });
            }
        }
        for (const { ax, az, bx, bz, flight } of t.walls) {
            const len = Math.hypot(bx - ax, bz - az),
                cx = (ax + bx) / 2,
                cz = (az + bz) / 2;
            if (flight) {
                const shoulder = t.h + .89;
                k.rod([ax, .78, az], [bx, shoulder, bz], .065, p.metal, grip(Math.hypot(len, shoulder - .78)));
                k.put(new SphereGeometry(.071, 10, 6), bx, shoulder, bz, p.metal, joint);
                for (const fraction of [0.08, 0.92]) {
                    const xx = ax + (bx - ax) * fraction,
                        zz = az + (bz - az) * fraction,
                        hh = records ? t.treads[Math.floor(fraction*t.treads.length)].h : t.h * fraction,
                        post = .78 + (shoulder-.78)*fraction - hh;
                    railPost(k,xx,hh,zz,post,bx-ax,bz-az);
                }
            } else {
                const wide = Math.abs(bx - ax),
                    deep = Math.abs(bz - az);
                k.block(cx, t.h + 0.22, cz, wide || 0.32, 0.44, deep || 0.32, p.plaster);
                k.block(cx, t.h + 0.48, cz, wide || 0.39, 0.12, deep || 0.39,
                    records ? 0x344b60 : p.gallery, 0, records ? {surface:finish.enamel} : fascia(len));
                if (len > 1.6) {
                    k.rod([ax, t.h + 0.89, az], [bx, t.h + 0.89, bz], 0.063, p.metal, grip(len));
                    for (let i = 0; i < Math.ceil(len / 3); i++) {
                        const f = (i + 0.5) / Math.ceil(len / 3);
                        railPost(k,ax+(bx-ax)*f,t.h+.51,az+(bz-az)*f,.38,bx-ax,bz-az);
                    }
                }
            }
        }
    }
}
export function rocketMarket(k) {
    const [left, back, w, d] = marketHall.rect,
        x = left + w / 2,
        floor = terraces[2].h;
    // Shop counters line the back wall, leaving the full depth of the public loggia clear.
    k.block(x, (marketHall.h + floor) / 2, back + d / 2, w, marketHall.h - floor, d, p.stone, 0.35);
    k.block(x, 8.39, back - 0.04, w - 1.03, 1.45, 0.13, p.glazing, 0, { window: true });
    k.block(x, 8.98, back - 0.04, w + 0.12, 0.14, 0.52, p.cap, 0.16);
    for (const side of [-1, 1]) k.block(x + side * (w * 0.5 - 0.27), 7.88, back, 0.46, 3.51, 0.39, p.cap, 0.09);
    for (const [i, a] of [-80.7, -74.6, -68.5].entries()) {
        k.block(a, 3.62, back - 0.04, 5.12, 3.48, 0.14, p.glazing, 0, { window: true });
        k.block(a, 1.74, back - 0.17, 4.82, 0.91, 0.35, i === 1 ? p.upper : p.gallery, 0.07);
        k.block(a, 2.14, back - 0.31, 5.03, 0.18, 0.62, p.cap, 0.05);
        k.block(a, 4.94, back - 0.33, 5.36, 0.25, 0.84, i === 1 ? p.upper : p.gallery, 0.07);
        for (const side of [-1, 1]) {
            k.block(a + side * 1.58, 3.6, back - 0.145, 0.11, 3.4, 0.12, p.brass);
            k.block(a + side * 2.27, 8.39, back - 0.14, 0.13, 1.44, 0.18, p.plaster);
        }
    }
    for (const c of marketColumns) {
        k.put(cyl(0.23, 0.34, 4.9, 14), c.x, floor + 2.45, c.z, p.plaster);
        k.put(cyl(0.54, 0.23, 0.37, 14), c.x, 6.04, c.z, p.cap);
    }
    k.block(x, 6.29, 27.75, 20.69, 0.33, 6.37, p.cap, 0.71);
    k.block(x, 6.48, 27.75, 20.53, 0.16, 6.21, p.gallery, 0.69);
    // Three clerestory lights run across the sheltered stalls.
    for (const a of [-80.7, -74.6, -68.5]) {
        k.put(vault(4.8, 1.23, 0.21, 3.86), a, 6.52, 27.71, p.gallery);
        for (const end of [-1, 1]) k.put(vault(4.88, 1.29, 0.13, 0.1), a, 6.52, 27.71 + end * 1.93, p.cap);
    }
}
