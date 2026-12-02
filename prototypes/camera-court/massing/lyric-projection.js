// Shadow and survey geometry for the roof. The player imports the ribbed lantern from the same section table.
import * as T from "three";
import plan from "./lyric-plan.json";

export function projectionRoof(k,x,z) {
    const s=plan.lantern, [tx,tz]=s.throat, co=Math.cos(s.turn), si=Math.sin(s.turn);
    function course(size,centre,y,angle=0) {
        const [w,d,r]=size, cs=Math.cos(angle), sn=Math.sin(angle), points=[];
        for (let quadrant=0;quadrant<4;quadrant++) {
            const sx=[1,-1,-1,1][quadrant], sz=[1,1,-1,-1][quadrant];
            for (let step=0;step<=4;step++) {
                const a=(quadrant+step/4)*Math.PI/2;
                const u=sx*(w/2-r)+r*Math.cos(a), v=sz*(d/2-r)+r*Math.sin(a);
                points.push([centre[0]+u*cs-v*sn,y,centre[1]+u*sn+v*cs]);
            }
        }
        return points;
    }
    const rim=course(s.eave,s.centre,s.sill), sill=course(s.eave,s.centre,s.sill+.39);
    const head=course(s.waist,s.centre,s.glassTop);
    const neck=course(s.neck,s.throat,s.neckHeight,s.turn);
    const faces=[];
    for (const [a,b] of [[rim,sill],[sill,head],[head,neck]]) {
        for (let i=0;i<a.length;i++) {
            const j=(i+1)%a.length;
            faces.push(...a[i],...b[i],...b[j],...a[i],...b[j],...a[j]);
        }
    }
    for(let i=1;i<neck.length-1;i++) faces.push(...neck[0],...neck[i+1],...neck[i]);
    const g=new T.BufferGeometry();
    g.setAttribute("position",new T.Float32BufferAttribute(faces,3));g.computeVertexNormals();
    k.put(g,x,0,z,0xc89c64);
    for(const [u,w,top] of s.blades) {
        const foot=s.neckHeight-.36, h=top-foot;
        const mesh=new T.BoxGeometry(w,h,.95);
        mesh.rotateY(-s.turn);
        k.put(mesh,x+tx+u*co,foot+h/2,z+tz+u*si,0xd2ad74);
    }
}
