// Quay Exchange is surveyed along the street (local Z) and across the court (local X).
// Both the architectural maquette and the district mesh use these formed metal profiles.
import * as T from "three";
import { paint, cyl } from "./kit.js";
import { finish } from "./architectural-finishes.js";
import { section } from "./sections.js";
import { quayRooms, classifyBay } from "./quay-rooms.js";
import { stairLight, westWindow } from "./quay-bays.js";
import { heights } from "./plan.js";
import { stairSection } from "./stair-plan.js";

const stocks = {
    gilt: [0xdbb57a, finish.bronze], shadow: [0x574034, finish.bronze],
    porcelain: [0xc78660, finish.porcelain], underside: [0x976a52, finish.render],
    roof: [0xbbab94, finish.limestone],
};
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
function ease(x) { const t = clamp(x, 0, 1); return t * t * (3 - 2 * t); }

export function quayTiers(width, length, height) {
    const n = -length / 2, s = length / 2, w = -width / 2, e = width / 2;
    return [
        [n, s, w, e, 0, height * .46, 1.29, .92, .83],
        [n + .175, s - 1.255, w + .685, e, height * .46, height * .78, .72, .86, .78],
        [n + .335, s - 2.475, w + 1.415, e, height * .78, height, .53, .78, .71],
    ];
}

// Roll the whole end in elevation. The foot of the next tier follows this curve.
function roofY(t, z) {
    const [north, , , , , top, , reach, drop] = t;
    const s = clamp(1 - (z - north) / reach, 0, 1);
    return top - drop * (1 - Math.sqrt(1 - s * s));
}

function stations(t, extra = []) {
    const [north, south, , , , , bow, reach] = t;
    const zs = [north, south, ...extra];
    // Six chords describe the large bow. Include the tangency of the smaller
    // corner on the opposite side rather than tracing it again at every station.
    for (const [end, radius, direction] of [[north, reach, 1], [south, bow, -1]]) {
        zs.push(end + direction * .42);
        for (let i = 1; i <= 6; i++) zs.push(end + direction * radius * (1 - Math.cos(Math.PI * i / 12)));
    }
    return [...new Set(zs.map(z => Math.round(z * 1e5) / 1e5))].sort((a, b) => a - b);
}

function border(t, z, east) {
    const [n, s, w, e, , , bow] = t;
    const rS = east ? .42 : bow;
    const nz = z <= n + .42 ? clamp((z - n - .42) / .42, -1, 0)
        : z >= s - rS ? clamp((z - s + rS) / rS, 0, 1) : 0;
    const r = nz > 0 ? rS : .42;
    const nx = (east ? 1 : -1) * Math.sqrt(Math.max(0, 1 - nz * nz));
    return { x: (east ? e - r : w + r) + nx * r, z, nx, nz };
}

function geometry(vertices, indices, uvs, normals) {
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
    g.setAttribute("uv", new T.Float32BufferAttribute(uvs, 2));
    g.setIndex(indices);
    if (normals) g.setAttribute("normal", new T.Float32BufferAttribute(normals, 3));
    else g.computeVertexNormals();
    return g;
}

// The tracing follows the court towards the bow, then returns along the road.
// End caps have equal endpoint normals and close smoothly against the straight end faces.
function perimeter(t, extra = [], southCut = false) {
    const zs = stations(t, extra);
    const west = zs.map(z => border(t, z, false));
    const south = southCut ? [{ x: .54, z: t[1], nx: 0, nz: 1 }] : [];
    return [...west, ...south, ...zs.reverse().map(z => border(t, z, true))];
}

// Each profile edge uses physically developed UVs. Differentiating around the path
// includes the falling roofline in the normals of the gold; a plan-only normal does not.
function sweep(out, path, profile, closed) {
    const n = path.length, steps = closed ? n : n - 1;
    function point(p, [reach, dy]) {
        return new T.Vector3(p.x + p.nx * reach * p.scale, p.y + dy, p.z + p.nz * reach * p.scale);
    }
    const profiles = profile.map(row => path.map(p => point(p, row)));
    let v = 0;
    for (let j = 0; j < profile.length - 1; j++) {
        const lo = profiles[j], hi = profiles[j + 1];
        const stock = profile[j][2], span = Math.hypot(profile[j + 1][0] - profile[j][0], profile[j + 1][1] - profile[j][1]);
        const vs = [], ns = [], uv = [], ids = [];
        let u = 0;
        for (let i = 0; i <= steps; i++) {
            const k = i % n;
            if (i) u += lo[k].distanceTo(lo[i - 1]);
            for (const [edge, ring] of [[j, lo], [j + 1, hi]]) {
                const prev = closed ? (k + n - 1) % n : Math.max(0, k - 1);
                const next = closed ? (k + 1) % n : Math.min(n - 1, k + 1);
                const tangent = ring[next].clone().sub(ring[k]).normalize().add(ring[k].clone().sub(ring[prev]).normalize());
                // Porcelain and metal meet on the same tangent. Creases are cut only at rebates.
                const across = profile[edge][3] && edge > 0 && edge + 1 < profile.length
                    ? profiles[edge + 1][k].clone().sub(ring[k]).normalize().add(ring[k].clone().sub(profiles[edge - 1][k]).normalize())
                    : hi[k].clone().sub(lo[k]);
                vs.push(...ring[k].toArray());
                ns.push(...tangent.cross(across).normalize().toArray());
                uv.push(u, edge === j ? v : v + span);
            }
            if (i < steps) {
                const a = i * 2;
                ids.push(a, a + 2, a + 3, a, a + 3, a + 1);
            }
        }
        out(stock, geometry(vs, ids, uv, ns));
        v += span;
    }
    if (!closed) {
        for (const [k, reversed] of [[0, false], [n - 1, true]]) {
            const vs = [], uv = [], ids = [];
            for (let j = 0; j < profile.length; j++) {
                vs.push(...profiles[j][k].toArray()); uv.push(profile[j][0], profile[j][1]);
                if (j >= 2) ids.push(...(reversed ? [0, j, j - 1] : [0, j - 1, j]));
            }
            out("underside", geometry(vs, ids, uv));
        }
    }
}

// A shallow rolled fascia under the crown, built in cross section from bottom to top.
const cornice = [
    [-.035, -.245, "shadow"], [.030, -.234, "shadow"], [.043, -.194, "gilt"],
    [.095, -.179, "gilt", true], [.115, -.135, "gilt", true],
    [.112, -.104, "porcelain", true], [.092, -.076, "porcelain", true],
    [.059, -.042, "gilt", true], [.019, -.020, "gilt", true], [-.085, 0, "roof", true],
];

function roofDeck(t, out) {
    const zs = stations(t, [-3.83, .29]);
    const vs = [], ids = [], uv = [];
    function edge(z, east) {
        const p = border(t, z, east);
        return [p.x - .085 * p.nx, roofY(t, z, p.x), p.z - .085 * p.nz];
    }
    function strip(a, b, c, d) {
        const i = vs.length / 3;
        for (const p of [a, b, c, d]) { vs.push(...p); uv.push(p[0], p[2]); }
        ids.push(i, i + 1, i + 2, i, i + 2, i + 3);
    }
    for (let i = 1; i < zs.length; i++) {
        const a = zs[i - 1], b = zs[i];
        const aw = edge(a, false), bw = edge(b, false), ae = edge(a, true), be = edge(b, true);
        // Corresponding inner and outer rings can have different Z on an asymmetric bow.
        if (t[4] < 14 && a >= -3.83 && b <= .29) {
            for (const [low, high] of [[aw, bw], [ae, be]]) {
                const east = low === ae, x = east ? 1.80 : -.40;
                const ca = [x, roofY(t, a, x), a], cb = [x, roofY(t, b, x), b];
                if (east) strip(ca, cb, high, low); else strip(low, high, cb, ca);
            }
        } else strip(aw, bw, be, ae);
    }
    out("roof", geometry(vs, ids, uv));
}

function hood(out, high) {
    const path = [], west = high ? -3.91 : .71, cx = 4.375 - 1.29, cz = -2.075 + 1.29;
    function along(x, z, nx, nz, f) {
        path.push({ x, z, nx, nz, y: high ? 5.38 + 2.62 * ease((z + 3.91) / 5.70) : 3.32, scale: f });
    }
    for (let j = 0; j <= 16; j++) {
        const z = west + (cx - west) * j / 16;
        along(-2.075, z, -1, 0, high ? .23 + .48 * ease((z + 3.91) / 5.70) : .47 * (.36 + .64 * ease((z - .71) / 1.25)));
    }
    for (let j = 1; j <= 12; j++) {
        const a = Math.PI * (j / 12 - 1) / 2;
        along(cz + 1.29 * Math.sin(a), cx + 1.29 * Math.cos(a), Math.sin(a), Math.cos(a), high ? .71 : .47);
    }
    for (let j = 1; j <= 6; j++) along(cz + 1.61 * j / 6, 4.375, 0, 1, (high ? .71 : .47) * (1 - .72 * ease(j / 6)));
    sweep(out, path, [
        [-.065,-.14,"underside"], [.70,-.14,"shadow"], [.89,-.119,"gilt",true], [.97,-.080,"gilt",true],
        [1.,-.023,"gilt",true], [.991,.044,"gilt",true], [.946,.092,"gilt",true],
        [.85,.127,"porcelain",true], [.67,.14,"porcelain",true], [-.065,.14,"porcelain"],
    ], false);
}

export function quayMetalwork(tiers, out) {
    for (const t of tiers) {
        const path = perimeter(t).map(p => ({ ...p, y: roofY(t, p.z, p.x), scale: 1 }));
        sweep(out, path, cornice, true);
        roofDeck(t, out);
    }
    hood(out, true);
    hood(out, false);
}

function facade(out, t, previous, level) {
    // These stations are the jambs of the actual rooms. Their glazing is recessed
    // behind the modelled reveals and stays in one transparent building batch.
    const frontJambs = level ? westWindow(t,level).slice(0,2) : [-3.90, .52, .84, t[1] - t[6]];
    if (level===1) frontJambs.push(...stairLight);
    const path = perimeter(t, frontJambs, !level);
    const bins = new Map();
    function panel(stock, a, b, lowA, lowB, hiA, hiB, u, next, inset = 0) {
        if (!bins.has(stock)) bins.set(stock, { vs:[], ns:[], uv:[], ids:[] });
        const {vs, ns, uv, ids} = bins.get(stock), base = vs.length / 3;
        for (const [p,y,station] of [[a,lowA,u],[b,lowB,next],[b,hiB,next],[a,hiA,u]]) {
            vs.push(p.x - p.nx*inset, y, p.z - p.nz*inset);
            ns.push(p.nx, 0, p.nz); uv.push(station/3.05, y/3.75);
        }
        ids.push(base,base+1,base+2,base,base+2,base+3);
    }
    let u=0;
    for (let i=0; i<path.length; i++) {
        const a=path[i], b=path[(i+1)%path.length];
        const next=u+Math.hypot(b.x-a.x,b.z-a.z);
        const bay=classifyBay(t, level, (a.x+b.x)/2, (a.z+b.z)/2);
        const baseA=previous ? roofY(previous,a.z) : 0, baseB=previous ? roofY(previous,b.z) : 0;
        const topA=roofY(t,a.z)-.226, topB=roofY(t,b.z)-.226;
        if (bay.opening) {
            const [sill,head] = bay.opening;
            panel("clay",a,b,baseA,baseB,sill,sill,u,next);
            panel("clay",a,b,head,head,topA,topB,u,next);
            if (bay.glazed) panel("glass",a,b,sill,sill,head,head,u,next,bay.inset ?? .055);
        } else panel(bay.plain?"clay":"windows",a,b,baseA,baseB,topA,topB,u,next);
        u=next;
    }
    for (const [stock,{vs,ns,uv,ids}] of bins) out(stock,geometry(vs,ids,uv,ns));
    if (level) {
        const [left,right,low,high]=westWindow(t,level);
        const vs=[], ns=[], uv=[], ids=[];
        // Fill the four spandrels outside the .40 m curved frame in fired clay.
        // Use the same developed U as the adjacent ashlar and point the faces west.
        let startU=0;
        for(let i=1;i<path.length && path[i-1].z<left-.00001;i++) {
            startU+=Math.hypot(path[i].x-path[i-1].x,path[i].z-path[i-1].z);
        }
        function vertex(along,y) {
            vs.push(t[2],y,along);ns.push(-1,0,0);uv.push((startU+along-left)/3.05,y/3.75);
        }
        for(const [z,h,sz,sh] of [[left,low,1,1],[right,low,-1,1],[right,high,-1,-1],[left,high,1,-1]]) {
            const offset=vs.length/3;
            vertex(z,h);
            for(let j=0;j<=6;j++) {
                const angle=j*Math.PI/12;
                vertex(z+sz*.40*(1-Math.cos(angle)),h+sh*.40*(1-Math.sin(angle)));
                if(j) {
                    const a=offset+j,b=a+1;
                    ids.push(...(sz*sh>0?[offset,b,a]:[offset,a,b]));
                }
            }
        }
        out("clay",geometry(vs,ids,uv,ns));
    }
}

export function quayHouse(k, x, z, width, length, height) {
    const tiers = quayTiers(width, length, height);
    function put(stock, g) {
        const [colour, surface] = stocks[stock];
        if (stock === "gilt") {
            // The common metal shader unwraps this band in metres at V = -50.
            const uv = g.attributes.uv;
            for (let i=0;i<uv.count;i++) uv.setY(i,48 + uv.getY(i));
        }
        k.put(g,x,0,z,colour,{surface, surfaceUV:stock === "gilt"});
    }
    for (const [i,t] of tiers.entries()) facade((stock,g) => {
        if (stock === "glass") k.put(g,x,0,z,paint.glazing,{glass:true});
        else k.put(g,x,0,z,paint.stone,{tower:true, floors:true, surface:stock==="clay"?finish.porcelain:finish.limestone});
    }, t, tiers[i-1], i);
    quayRooms(k,x,z,tiers);
    quayMetalwork(tiers, put);

    // The two cast arms leave daylight between the roof and the concourse.
    // Both shoes terminate exactly on the underside of the existing bridge.
    const soffit = heights[2] - stairSection.deckDepth;
    for (const sign of [-1, 1]) {
        const outline = [], inside = [];
        for (let i = 0; i <= 8; i++) {
            const f = i / 8, centre = -1.425 + sign * (.16 + .845 * f ** 1.39);
            const w = .29 + .13 * f - .065 * Math.sin(Math.PI * f), y = height + 1.03 * f;
            outline.push([-(centre + sign * w), y]); inside.push([-(centre - sign * w), y]);
        }
        k.put(section(outline.concat(inside.reverse()), 1.22).rotateY(Math.PI / 2), x + .31, 0, z, paint.stone);
        const bearing = z - 1.425 + sign * 1.005;
        for (const [low, high, bottomR, topR, tint] of [
            [height+1.03, height+1.24, .44, .47, paint.shade],
            [height+1.24, height+1.33, .46, .38, stocks.gilt[0]],
            [height+1.33, soffit-.19, .35, .35, stocks.shadow[0]],
            [soffit-.19, soffit-.08, .39, .43, stocks.gilt[0]],
            [soffit-.08, soffit, .47, .47, paint.shade],
        ]) k.put(cyl(topR, bottomR, high-low, 16), x+.31, (low+high)/2, bearing, tint,
            tint === paint.shade ? {} : {surface: finish.bronze});
    }
}
