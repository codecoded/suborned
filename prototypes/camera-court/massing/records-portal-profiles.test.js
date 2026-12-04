import { expect, test } from "bun:test";
import * as T from "three";
import { roundBlock } from "./kit.js";
import { canopyBand, carvedShaft } from "./records-portal-profiles.js";

const triangles = g => (g.index?.count ?? g.attributes.position.count) / 3;
const bands = [[11.8,.42,4.5,1.85,"silver"],[11.53,.16,4.28,1.79,"brass"],[11.49,.10,4.22,1.73,"lapis"]];

test("the curved canopy keeps its closed exterior, metric wraps and original triangle budget", () => {
    const newCount = bands.reduce((sum, args) => sum + triangles(canopyBand(...args)), 0);
    const oldCount = bands.reduce((sum, args) => sum + triangles(roundBlock(...args.slice(0,4))), 0);
    expect(newCount).toBeLessThanOrEqual(oldCount);
    const solid = new T.Mesh(canopyBand(...bands[0]),new T.MeshBasicMaterial());
    const down = new T.Vector3(0,-1,0);
    expect(new T.Raycaster(new T.Vector3(0,2,0),down).intersectObject(solid)).not.toHaveLength(0);
    const up = new T.Vector3(0,1,0);
    expect(new T.Raycaster(new T.Vector3(0,-2,0),up).intersectObject(solid)).not.toHaveLength(0);
    const {position,normal,uv} = solid.geometry.attributes;
    let roundEdges=0;
    // Each side quad starts with its two lower vertices and then the upper vertices.
    for (let i=0;i<position.count;) {
        if(uv.getY(i) >= 40) break;
        const du=uv.getX(i+1)-uv.getX(i);
        const chord=Math.hypot(position.getX(i+1)-position.getX(i),position.getZ(i+1)-position.getZ(i));
        expect(du).toBeGreaterThan(chord*.9999);
        expect(du).toBeLessThan(chord*1.027);
        const lipStart=new T.Vector3().fromBufferAttribute(position,i+4);
        const lipEnd=new T.Vector3().fromBufferAttribute(position,i);
        expect(uv.getY(i)-uv.getY(i+4)).toBeCloseTo(lipEnd.distanceTo(lipStart), 5);
        if(normal.getZ(i)>.01 && normal.getX(i)>.01) roundEdges++;
        i+=6;
    }
    expect(roundEdges).toBeGreaterThanOrEqual(6);
});

test("both outer jambs have a physical narrow reed beside the broad roll", () => {
    for (const side of [-1,1]) {
        const geo = carvedShaft(11.8,2,side,true);
        const {position} = geo.attributes;
        const points = new Map();
        for(let i=0;i<position.count;i++) {
            // The concealed back chord folds under each outside shoulder.
            if(position.getY(i)>0 || position.getZ(i)<0) continue;
            const x=side*position.getX(i);
            points.set(x,Math.max(points.get(x) ?? -Infinity,position.getZ(i)));
        }
        const front=[...points].sort((a,b)=>a[0]-b[0]);
        const peaks=front.filter((p,i)=>i>0 && i<front.length-1 && p[1]>front[i-1][1] && p[1]>front[i+1][1]);
        expect(peaks).toHaveLength(2);
        const groove=Math.min(...front.filter(([x])=>x>peaks[0][0] && x<peaks[1][0]).map(([,z])=>z));
        expect(peaks[0][1]-groove).toBeGreaterThan(.035);
        expect(peaks[1][1]-groove).toBeGreaterThan(.035);
        expect(triangles(geo)).toBeLessThanOrEqual(48);
    }
});
