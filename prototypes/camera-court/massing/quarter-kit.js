import * as T from "three";
import { paint as p, cyl, floorFinish } from "./kit.js";
import { shell, oval } from "./sections.js";
export function localKit(k, d) {
    const [ox, oz] = d.origin;
    return {
        put: (g, x, y, z, ...v) => k.put(g, ox + x, y, oz + z, ...v),
        block: (x, y, z, ...v) => k.block(ox + x, y, oz + z, ...v),
        rod: ([x, y, z], [u, v, w], ...rest) => k.rod([ox + x, y, oz + z], [ox + u, v, oz + w], ...rest),
    };
}
function path(points) {
    const s = new T.Shape();
    s.moveTo(points[0][0], -points[0][1]);
    for (const [x, z] of points.slice(1)) s.lineTo(x, -z);
    s.closePath();
    return s;
}
export function paving(outline, holes = []) {
    const s = path(outline);
    s.holes = holes.map(path);
    return new T.ShapeGeometry(s).rotateX(-Math.PI / 2);
}
export function scaled(points, cx, cz, f) {
    return points.map(([x, z]) => [cx + (x - cx) * f, cz + (z - cz) * f]);
}
// A cut kerb follows the actual perimeter, including concave corners. The
// course coordinate measures the whole loop so the last stone meets the first.
export function perimeterKerb(k, outline, top) {
    outline=outline.filter(([x,z],i)=>{
        const previous=outline[(i+outline.length-1)%outline.length];
        return Math.hypot(x-previous[0],z-previous[1])>.001;
    });
    const edges=outline.map(([x,z],i)=>{
        const [u,v]=outline[(i+1)%outline.length], len=Math.hypot(u-x,v-z);
        return { length:len, nx:(v-z)/len, nz:(x-u)/len };
    });
    const sign=Math.sign(outline.reduce((a,[x,z],i)=>{
        const [u,v]=outline[(i+1)%outline.length]; return a+x*v-u*z;
    },0));
    const rim=outline.map(([x,z],i)=>{
        const a=edges[(i+edges.length-1)%edges.length], b=edges[i];
        const scale=sign/Math.max(.44,1+a.nx*b.nx+a.nz*b.nz);
        const nx=(a.nx+b.nx)*scale, nz=(a.nz+b.nz)*scale;
        return [[x-.025*nx,top+.003,z-.025*nz],[x+.21*nx,top+.003,z+.21*nz],[x+.21*nx,-.47,z+.21*nz]];
    });
    const length=edges.reduce((a,b)=>a+b.length,0), units=Math.round(length/.91)/length;
    const vertices=[], uv=[];
    let along=0;
    for (let i=0;i<rim.length;i++) {
        const j=(i+1)%rim.length, next=along+edges[i].length*units;
        for (let row=0;row<2;row++) {
            const corners=[rim[i][row],rim[j][row],rim[j][row+1],rim[i][row+1]];
            for (const c of sign>0 ? [0,1,2,0,2,3] : [0,2,1,0,3,2]) {
                vertices.push(...corners[c]); uv.push(c===1||c===2 ? next : along,0);
            }
        }
        along=next;
    }
    const geo=new T.BufferGeometry();
    geo.setAttribute("position",new T.Float32BufferAttribute(vertices,3));
    geo.setAttribute("uv",new T.Float32BufferAttribute(uv,2));
    geo.computeVertexNormals();
    k.put(geo,0,0,0,0xd4c2a6,{...floorFinish.coping,course:true});
}
export function band(outline, cx, cz, scale, other = 1) {
    const outer = scaled(outline,cx,cz,scale), inner = scaled(outline,cx,cz,other);
    const points = [], uv = [], lengths = [0];
    for (let i=0; i<outer.length; i++) {
        const next = outer[(i+1)%outer.length];
        lengths.push(lengths[i]+Math.hypot(next[0]-outer[i][0],next[1]-outer[i][1]));
    }
    const metre = Math.round(lengths.at(-1)/.76) / lengths.at(-1);
    for (let i=0; i<outer.length; i++) {
        const j=(i+1)%outer.length;
        const corners = [outer[i],inner[i],outer[j],inner[j]];
        const winding = (inner[i][1]-outer[i][1])*(outer[j][0]-outer[i][0]) -
            (inner[i][0]-outer[i][0])*(outer[j][1]-outer[i][1]);
        for (const v of winding>0 ? [0,1,2,2,1,3] : [0,2,1,2,3,1]) {
            points.push(corners[v][0],0,corners[v][1]);
            uv.push(lengths[i+(v>=2 ? 1 : 0)]*metre,v%2);
        }
    }
    const mesh = new T.BufferGeometry();
    mesh.setAttribute("position",new T.Float32BufferAttribute(points,3));
    mesh.setAttribute("uv",new T.Float32BufferAttribute(uv,2));
    mesh.computeVertexNormals();
    return mesh;
}
export function ribbon(k, pts, width, y, color, finish = floorFinish.metal) {
    const v = [],
        indices = [];
    for (let i = 0; i < pts.length; i++) {
        const a = pts[Math.max(0, i - 1)],
            b = pts[Math.min(i + 1, pts.length - 1)],
            len = Math.hypot(b[0] - a[0], b[1] - a[1]);
        const nx = ((b[1] - a[1]) * width) / (2 * len),
            nz = ((a[0] - b[0]) * width) / (2 * len);
        v.push(pts[i][0] + nx, y, pts[i][1] + nz, pts[i][0] - nx, y, pts[i][1] - nz);
        if (i) {
            const j = 2 * i;
            indices.push(j - 2, j - 1, j, j - 1, j + 1, j);
        }
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(v, 3));
    g.setIndex(indices);
    g.computeVertexNormals();
    k.put(g, 0, 0, 0, color, finish);
}
export function lamp(k, x, z, h = 3.5) {
    k.put(cyl(0.08, 0.17, h, 8), x, h / 2, z, p.gallery);
    k.put(cyl(0.28, 0.15, 0.22, 10), x, h, z, p.brass);
    k.put(new T.SphereGeometry(0.29, 10, 6), x, h + 0.19, z, 0xffdfab, { opal: true });
}
export function cypress(k, x, z, h = 4) {
    k.put(cyl(0.11, 0.16, h * 0.46, 7), x, h * 0.23, z, 0x95816b);
    k.put(
        shell(
            oval.filter((_, i) => i % 3 === 0),
            [
                [0, 0.54, 0.58],
                [h * 0.23, 1.1, 1.03],
                [h * 0.52, 0.75, 0.7],
                [h * 0.78, 0.07, 0.08],
            ],
        ),
        x,
        h * 0.26,
        z,
        0x537f68,
    );
}
export function palm(k, x, z, h = 6, turn = 0) {
    k.rod([x, 0, z], [x + 0.32, h, z], h * 0.032, 0xa19473);
    for (let j = 0; j < 8; j++) {
        const a = turn + j * Math.PI * 0.25,
            l = h * (0.48 + (j % 3) * 0.045),
            dir = [Math.cos(a), Math.sin(a)],
            half = h * 0.067;
        const pos = [];
        for (let i = 0; i < 7; i++) {
            const t = i / 6,
                spread = Math.sin(t * Math.PI) * half;
            const vx = dir[0] * l * t,
                vz = dir[1] * l * t,
                vy = h * (0.25 * Math.sin(t * Math.PI) - 0.17 * t * t);
            pos.push(
                vx + dir[1] * spread,
                vy - 0.22 * spread,
                vz - dir[0] * spread,
                vx,
                vy + 0.26 * spread,
                vz,
                vx - dir[1] * spread,
                vy - 0.22 * spread,
                vz + dir[0] * spread,
            );
        }
        const idx = [];
        for (let i = 0; i < 6; i++)
            for (let j = 0; j < 2; j++) {
                const a = i * 3 + j;
                idx.push(a, a + 1, a + 3, a + 1, a + 4, a + 3);
            }
        const g = new T.BufferGeometry();
        g.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
        g.setIndex(idx);
        const leaf = g.toNonIndexed();
        g.dispose();
        const rev = leaf.clone();
        const pts = rev.attributes.position;
        for (let t = 0; t < pts.count; t += 3) {
            const tmp = new T.Vector3().fromBufferAttribute(pts, t);
            pts.setXYZ(t, pts.getX(t + 1), pts.getY(t + 1), pts.getZ(t + 1));
            pts.setXYZ(t + 1, tmp.x, tmp.y, tmp.z);
        }
        rev.computeVertexNormals();
        leaf.computeVertexNormals();
        k.put(rev, x + 0.32, h, z, 0x507960);
        k.put(leaf, x + 0.32, h, z, j % 2 ? 0x467d68 : 0x6c9372);
    }
}
export function shopFront(k, x, z, w, h, color = p.gallery) {
    k.block(x, h * 0.5, z, w, h, 1.65, p.recess, 0.44);
    k.block(x, h * 0.51, z + 0.84, w - 0.7, h * 0.65, 0.12, p.glazing, 0.04, { window: true });
    for (let u = 1; u < w - 0.7; u += 2.42) k.block(x - w / 2 + u, h * 0.53, z + 0.95, 0.095, h * 0.76, 0.13, p.metal);
    k.block(x, h - 0.14, z + 0.62, w + 0.8, 0.38, 2.7, p.cap, 0.6);
    k.block(x, h - 0.12, z + 1.86, w + 0.35, 0.14, 0.2, color, 0.05);
}
