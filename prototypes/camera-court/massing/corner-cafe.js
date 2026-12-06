import * as T from "three";
import { cyl, paint as p } from "./kit.js";
import { canvasIvory, finish } from "./architectural-finishes.js";

// Dyed canvas on the shopfront picks up the red of the terrace parasols.
const awningRed = 0xb6352f;
const diningFloors = [
    [4.96, 10.32, 4.16, 20.8, 0],
    [10.32, 15.86, 3.68, 13.6, -0.9],
];
function parallel(points, offset) {
    const normal = (a, b) => {
        const x = b[0] - a[0],
            z = b[1] - a[1],
            length = Math.hypot(x, z);
        return [z / length, -x / length];
    };
    return points.map((b, i) => {
        const a = points[(i + points.length - 1) % points.length],
            c = points[(i + 1) % points.length];
        const n = normal(a, b),
            m = normal(b, c),
            d = 1 + n[0] * m[0] + n[1] * m[1];
        return [b[0] + (offset * (n[0] + m[0])) / d, b[1] + (offset * (n[1] + m[1])) / d];
    });
}
function ccw(points) {
    const area = points.reduce((sum, [x, z], i) => {
        const [a, b] = points[(i + 1) % points.length];
        return sum + x * b - z * a;
    }, 0);
    return area < 0 ? [...points].reverse() : points;
}

// The long café wing and its short return leave the dining court open to the sky.
// Bake horizontal bands from the same roof outline the player sees. Coalesce
// the straight runs so sight tests use only a few boxes around each rounded end.
function roofCover(outline, bottom, top) {
    const depths = outline.map(p => p[1]);
    const lo = Math.min(...depths), hi = Math.max(...depths);
    const boxes = [];
    for (let z = lo; z < hi; z += 1) {
        const end = Math.min(z + 1, hi), xs = [];
        for (let i = 0; i < outline.length; i++) {
            const [ax, az] = outline[i], [bx, bz] = outline[(i + 1) % outline.length];
            if (az >= z && az <= end) xs.push(ax);
            for (const cut of [z, end]) {
                if ((az < cut && bz > cut) || (az > cut && bz < cut))
                    xs.push(ax + (bx - ax) * ((cut - az) / (bz - az)));
            }
        }
        const x = Math.min(...xs), width = Math.max(...xs) - x;
        const last = boxes.at(-1);
        if (last && Math.abs(last[0] - x) < .005 && Math.abs(last[3] - width) < .005)
            last[5] = end - last[2];
        else boxes.push([x, bottom, z, width, top - bottom, end - z]);
    }
    return boxes;
}

export function cafeSightBoxes(site) {
    const [left, north, , depth] = site.rect;
    const ring = ccw(site.outline);
    const boxes = roofCover(ring, 3.58, 4.96);
    boxes.push(...roofCover(parallel(ring, 1.05), 3.88, 4.42));
    for (const [bottom, top, w, d, shift] of [...diningFloors, [15.86, site.h, 3.32, 13, -.9]])
        boxes.push([left + 2.22 - w / 2, bottom, north + (depth - d) / 2 + shift, w, top - bottom, d]);
    boxes.push([left, 0, north, .22, 3.58, depth]);
    return boxes;
}
function body(k, ring, y0, y1, colour, opt) {
    // ExtrudeGeometry triangulates the re-entrant corner. A triangle fan
    // would cap the open dining court when viewed from the gallery.
    const [x, z] = ring[0];
    const shape = new T.Shape(ring.map(([px, pz]) => new T.Vector2(px - x, z - pz)));
    const g = new T.ExtrudeGeometry(shape, { depth: y1 - y0, bevelEnabled: false }).rotateX(-Math.PI / 2);
    k.put(g, x, y0, z, colour, opt);
}
function awning(k, outline) {
    const inner = parallel(outline, 0.05),
        outer = parallel(outline, 1.05),
        faces = [[], []], clothUV = [[], []];
    const [cx, cz] = outline[0];
    let length = 0, hem = 0;
    for (let i = 0; i < inner.length; i++) {
        const j = (i + 1) % inner.length,
            a = inner[i],
            b = inner[j],
            c = outer[i],
            d = outer[j];
        const span = Math.hypot(b[0] - a[0], b[1] - a[1]);
        const tx = (b[0] - a[0]) / span, tz = (b[1] - a[1]) / span;
        // Unfold this cut along its actual outer hem. Both parallel edges of the
        // trapezium keep their own length, including at the concave corners.
        const across = Math.hypot((c[0]-a[0])*tz - (c[1]-a[1])*tx, 4.42-4.05);
        const along = point => hem + (point[0]+cx-c[0])*tx + (point[2]+cz-c[1])*tz;
        const end = length + span;
        for (let u = length; u < end - 1e-7; ) {
            const stripe = Math.floor((u + 1e-7) / 0.51);
            const v = Math.min(end, (stripe + 1) * 0.51),
                t = (u - length) / span,
                s = (v - length) / span;
            const xyz = (a, b, r, y) => [a[0] + (b[0] - a[0]) * r - cx, y, a[1] + (b[1] - a[1]) * r - cz];
            const A = xyz(a, b, t, 4.42),
                B = xyz(a, b, s, 4.42),
                C = xyz(c, d, s, 4.05),
                D = xyz(c, d, t, 4.05);
            const E = xyz(c, d, t, 3.88),
                F = xyz(c, d, s, 3.88);
            faces[stripe % 2].push(...A, ...B, ...C, ...A, ...C, ...D, ...E, ...D, ...C, ...E, ...C, ...F);
            const ua=along(A), ub=along(B), uc=along(C), ud=along(D);
            // The valance stores metres up from its free edge in a separate UV band.
            // This lets one material sample the needlework only where it was sewn.
            const bottom=-.875, fold=bottom+.17;
            clothUV[stripe % 2].push(ua,0, ub,0, uc,across, ua,0, uc,across, ud,across,
                ud,bottom, ud,fold, uc,fold, ud,bottom, uc,fold, uc,bottom);
            u = v;
        }
        length = end;
        hem += (d[0]-c[0])*tx + (d[1]-c[1])*tz;
    }
    for (let i = 0; i < 2; i++) {
        const g = new T.BufferGeometry();
        g.setAttribute("position", new T.Float32BufferAttribute(faces[i], 3));
        g.setAttribute("uv", new T.Float32BufferAttribute(clothUV[i], 2));
        g.computeVertexNormals();
        k.put(g, cx, 0, cz, i ? awningRed : canvasIvory, { surface: finish.canvas, surfaceUV: true });
    }
}
function frames(k, ring, y0, y1, spacing, colour) {
    let carried = spacing / 2;
    for (let i = 0; i < ring.length; i++) {
        const [ax, az] = ring[i],
            [bx, bz] = ring[(i + 1) % ring.length],
            len = Math.hypot(bx - ax, bz - az);
        for (; carried < len; carried += spacing) {
            const t = carried / len;
            k.block(ax + (bx - ax) * t, (y0 + y1) / 2, az + (bz - az) * t, 0.105, y1 - y0, 0.105, colour);
        }
        carried -= len;
    }
}
export function cornerCafe(k, site, furnished = false) {
    const ring = ccw(site.outline),
        ground = ccw(site.polygon),
        { doorX, doorZ, doorBack, h } = site;
    const [left, north, w, d] = site.rect;
    // The Godot player installs the original curved room, windows and floor as
    // two shared heritage meshes. The survey has its own simple window wall.
    if (!furnished) {
        body(k,ground,0,.085,p.stone);
        const panels=[];
        for (let i=0;i<ground.length;i++) {
            const [ax,az]=ground[i], [bx,bz]=ground[(i+1)%ground.length];
            if (ax===doorBack && bx===doorBack) continue;
            panels.push(ax,.085,az, ax,3.58,az, bx,3.58,bz, ax,.085,az, bx,3.58,bz, bx,.085,bz);
        }
        const glass=new T.BufferGeometry();
        glass.setAttribute("position",new T.Float32BufferAttribute(panels,3));
        glass.computeVertexNormals();
        k.put(glass,0,0,0,p.glazing,{glass:true});
        frames(k,ring,.085,3.58,1.67,p.brass);
    }
    body(k, furnished ? ring : ground, 3.58, 4.47, p.plaster);
    body(k, parallel(ring, 0.1), 4.47, 4.66, p.gallery);
    body(k, ring, 4.66, 4.84, p.cap);
    body(k, parallel(ring, -0.15), 4.84, 4.96, p.gallery);
    awning(k, ring);
    const entry = furnished ? doorX : doorBack;
    for (const dz of [-1.32,1.32])
        k.block(entry,1.79,doorZ+dz,.102,3.58,.074,p.brass);
    k.block(entry,3.55,doorZ,.102,.064,2.71,p.brass);
    // The upper dining rooms sit on the long wing. From the gallery the
    // lower roof describes the whole hook and the sky stays open over the tables.
    const x = left + 2.22,
        z = north + d * 0.5;
    for (const [lo, hi, width, depth, shift] of diningFloors) {
        k.block(x, lo + 0.59, z + shift, width, 1.18, depth, p.plaster, width * 0.49);
        const sill = lo + 1.18,
            head = hi - 1.06;
        k.block(
            x,
            (head + sill) / 2,
            z + shift,
            width - 0.2,
            head - sill,
            depth - 0.3,
            p.glazing,
            (width - 0.2) * 0.49,
            { window: true },
        );
        for (let pos = -depth / 2 + 2.1; pos < depth / 2 - 1; pos += 1.86)
            k.block(x + width / 2 - 0.07, (sill + head) / 2, z + shift + pos, 0.13, head - sill, 0.09, p.metal);
        k.block(x, hi - 0.6, z + shift, width, 0.92, depth, p.plaster, width * 0.49);
        k.block(x, hi - 0.42, z + shift, width + 0.1, 0.19, depth + 0.1, p.gallery, width * 0.49);
        k.block(x, hi - 0.14, z + shift, width + 0.18, 0.31, depth + 0.18, p.cap, width * 0.49);
    }
    k.block(x, (15.86 + h) / 2, z - 0.9, 3.32, h - 15.86, 13.0, p.plaster, 1.62);
    for (const end of [z - 9.05, z + 8.55]) {
        k.block(x, 10.55, end, 2.86, 0.44, 1.38, p.stone, 0.49);
        for (const offset of [-0.81, 0, 0.81])
            k.put(new T.IcosahedronGeometry(1, 0).scale(0.62, 0.63, 0.52), x + offset, 10.94, end, 0x79967c);
    }
    // Slim rooflights leave the short return visible from above.
    k.block(left + w * 0.66, 5.13, north + d - 2.2, 4.65, 0.34, 1.06, p.metal, 0.36);
    k.block(left + w * 0.66, 5.34, north + d - 2.2, 4.45, 0.18, 0.88, p.glazing, 0.35, { window: true });
}
