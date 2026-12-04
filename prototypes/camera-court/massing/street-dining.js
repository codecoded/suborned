import * as T from "three";
import { canvasIvory, finish } from "./architectural-finishes.js";
import { parasolGore } from "./surface-uv.js";
import { paint as p, cyl } from "./kit.js";
import { liftFinish } from "./transit-trim.js";
import { cafeBorder, diningApron, edgeLights, tables, patioBeds } from "./cafe-plan.js";

const coral = 0xdc8a77;
function parasol(k, x, z, colour) {
    k.put(cyl(0.037, 0.048, 2.35, 8), x, 1.22, z, p.brass);
    for (let i = 0; i < 8; i++) {
        const segment = new T.CylinderGeometry(0.09, 1.18, 0.41, 3, 1, true, (i * Math.PI) / 4, Math.PI / 4);
        k.put(parasolGore(segment), x, 2.26, z, i % 2 ? canvasIvory : colour, { surface: finish.canvas, surfaceUV:true });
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
function terraceEdge(k) {
    const [cx,cz]=diningApron.center, vertices=[], sockets=[], strip=[], tex=[];
    for (const path of cafeBorder.paths) {
        const sides=path.map(([x,z],i)=>{
            const before=path[Math.max(i-1,0)], after=path[Math.min(i+1,path.length-1)];
            const dx=after[0]-before[0], dz=after[1]-before[1];
            const scale=cafeBorder.width/(2*Math.hypot(dx,dz));
            return [-1,1].map(sign=>[x-cx-sign*dz*scale,.004,z-cz+sign*dx*scale]);
        });
        let metres=0;
        for (let i=1;i<path.length;i++) {
            const length=Math.hypot(path[i][0]-path[i-1][0],path[i][1]-path[i-1][1]);
            for (let a=0;a<length-1e-7;) {
                const board=Math.floor((metres+a+1e-7)/2.68);
                const b=Math.min(length,(board+1)*2.68-metres);
                for (const [t,v] of [[a,0],[b,1],[b,0],[a,0],[a,1],[b,1]]) {
                    const start=sides[i-1][v], end=sides[i][v];
                    strip.push(...start.map((n,j)=>n+(end[j]-n)*t/length));
                    tex.push((2+1020*((metres+t)/2.68-board))/1024, ((board%4)*128+4+v*120)/512);
                }
                a=b;
            }
            metres+=length;
        }
    }
    const timber = new T.BufferGeometry();
    timber.setAttribute("position",new T.Float32BufferAttribute(strip,3));
    timber.setAttribute("uv",new T.Float32BufferAttribute(tex,2));
    timber.computeVertexNormals();
    k.put(timber,cx,0,cz,0x593823,{walnut:true});
    // Warm opal lenses share one emissive draw. The timber has one physical
    // material across the entire site, independent of the street texture.
    for (const {x,z,dx,dz} of edgeLights) {
        const points=[];
        for (const side of [1,-1]) for (let i=0;i<=8;i++) {
            const a=(i/8-.5)*Math.PI+(side<0?Math.PI:0);
            const along=side*.114+.042*Math.cos(a), across=.042*Math.sin(a);
            points.push([x-cx+dx*along-dz*across,.009,z-cz+dz*along+dx*across]);
        }
        // The metal lip has an even width through both half-round ends.
        const outer=points.map(([px,,pz])=>{
            const hx=px-x+cx, hz=pz-z+cz;
            const spine=Math.max(-.114,Math.min(.114,hx*dx+hz*dz));
            return [px+.25*(hx-spine*dx),.007,pz+.25*(hz-spine*dz)];
        });
        for (let i=0;i<points.length;i++) {
            const j=(i+1)%points.length;
            sockets.push(...outer[i],...points[j],...outer[j],...outer[i],...points[i],...points[j]);
        }
        for (let i=0;i<points.length;i++)
            vertices.push(x-cx,.014,z-cz,...points[(i+1)%points.length],...points[i]);
    }
    const bezels=new T.BufferGeometry();
    bezels.setAttribute("position",new T.Float32BufferAttribute(sockets,3));
    bezels.setAttribute("uv",new T.BufferAttribute(new Float32Array(sockets.length/3*2).fill(.50),2));
    bezels.computeVertexNormals();
    k.put(bezels,cx,0,cz,p.brass,liftFinish.rib);
    const lenses=new T.BufferGeometry();
    lenses.setAttribute("position",new T.Float32BufferAttribute(vertices,3));
    lenses.computeVertexNormals();
    k.section?.("cafe_edge");
    k.put(lenses,cx,0,cz,0xffdfa7,{opal:true});
    k.section?.("");
}
export function streetDining(k, furnished = false) {
    terraceEdge(k);
    tables.forEach((t, i) => {
        if (!furnished) {
            k.put(cyl(0.11, 0.29, 0.12, 12), t.x, 0.07, t.z, p.metal);
            k.put(cyl(0.073, 0.09, 0.64, 10), t.x, 0.43, t.z, p.metal);
            k.put(cyl(0.58, 0.56, 0.085, 24), t.x, 0.775, t.z, p.brass);
            k.put(cyl(0.573, 0.577, 0.047, 24), t.x, 0.831, t.z, p.cap);
            if (t.parasol) parasol(k, t.x, t.z, i % 3 === 0 ? coral : p.gallery);
        }
        t.chairs.forEach((c, j) => {
            if (!furnished) chair(k, c, i % 2 ? p.gallery : coral);
            if ((i + j * 3) % 5 === 0) patron(k, c, [0x718da0, 0xaf7863, 0x638878][i % 3], i);
        });
    });
    for (const [x, z, w, d] of patioBeds) {
        k.block(x, 0.27, z, w, 0.53, d, p.stone, 0.29);
        k.block(x, 0.55, z, w + 0.06, 0.12, d + 0.06, p.cap, 0.29);
        // The furnished player installs the glazed frieze and its myrtle planting together.
        if (furnished) continue;
        for (let t = -d / 2 + 0.42; t < d / 2; t += 0.52)
            k.put(new T.IcosahedronGeometry(1, 0).scale(0.39, 0.38, 0.48), x, 0.77, z + t, 0x769279);
    }
}
