// The kerb, asphalt and unfinished parcels have different levels. Use the actual
// top faces placed by streets() to seat the small paving courses on their host.
import { BufferGeometry, Float32BufferAttribute } from "three";

const cell = 18;
export function groundSurvey() {
    const cells = new Map();
    const key = (x,z) => Math.floor(x/cell)+","+Math.floor(z/cell);
    function record(geometry) {
        const p = geometry.attributes.position, normal = geometry.attributes.normal;
        for (let i=0; i<p.count; i+=3) {
            if (normal.getY(i)<.99) continue;
            const ax=p.getX(i), az=p.getZ(i), bx=p.getX(i+1)-ax, bz=p.getZ(i+1)-az;
            const cx=p.getX(i+2)-ax, cz=p.getZ(i+2)-az, det=bx*cz-bz*cx;
            if (Math.abs(det)<1e-8) continue;
            const face = {ax,az,bx,bz,cx,cz,det,height:p.getY(i)};
            const x0=Math.floor((ax+Math.min(0,bx,cx))/cell), x1=Math.floor((ax+Math.max(0,bx,cx))/cell);
            const z0=Math.floor((az+Math.min(0,bz,cz))/cell), z1=Math.floor((az+Math.max(0,bz,cz))/cell);
            for (let x=x0; x<=x1; x++) for (let z=z0; z<=z1; z++) {
                const bucket=x+","+z;
                if (!cells.has(bucket)) cells.set(bucket,[]);
                cells.get(bucket).push(face);
            }
        }
    }
    function heightAt(x,z) {
        let height=-.49; // streets() lays one continuous gravel plane at this datum.
        for (const f of cells.get(key(x,z)) ?? []) {
            const u=((x-f.ax)*f.cz-(z-f.az)*f.cx)/f.det;
            const v=(f.bx*(z-f.az)-f.bz*(x-f.ax))/f.det;
            if (u>=-1e-7 && v>=-1e-7 && u+v<=1.0000001) height=Math.max(height,f.height);
        }
        return height;
    }
    return {record, heightAt};
}

export function footing(put, ground, x, z, points, top, options={}) {
    // Closed clockwise outlines. Meet the adjacent offsets on their angle bisector.
    const edges=points.map(([px,pz],i)=>{
        const [qx,qz]=points[(i+1)%points.length], len=Math.hypot(qx-px,qz-pz);
        return [-(qz-pz)/len,(qx-px)/len];
    });
    const corners=points.map(([px,pz],i)=>{
        const [ax,az]=edges.at(i-1), [bx,bz]=edges[i];
        const scale=1/Math.max(.25,1+ax*bx+az*bz);
        return [px,pz,(ax+bx)*scale,(az+bz)*scale];
    });
    const pos=[], uv=[], indices=[];
    function loop(points, rows, stock=-10.25) {
        const first=pos.length/3, n=points.length;
        for (const [height,out,shade] of rows) for (const [px,pz,nx,nz] of points) {
            pos.push(px+nx*out,height,pz+nz*out);
            uv.push(shade,stock);
        }
        for (let r=0; r+1<rows.length; r++) for (let i=0; i<(n===2 ? 1 : n); i++) {
            const a=first+n*r+i, b=first+n*r+(i+1)%n;
            indices.push(a,b,b+n,a,b+n,a+n);
        }
    }
    // The chamfered water table closes the building all the way down to the lowest street datum.
    loop(corners,[[-.535,.056,.54],[top-.034,.056,.16],[top,.027,.04],[top,-.005,.18]]);
    for (let i=0; i<corners.length; i++) {
        const a=corners[i], b=corners[(i+1)%corners.length];
        const at=t=>a.map((v,j)=>v+(b[j]-v)*t);
        const height=(q,d)=>ground(x+q[0]+d*q[2],z+q[1]+d*q[3]);
        // A course stops on either side of a kerb. Never float an inclined strip between two levels.
        function bed(lo,hi) {
            const start=at(lo), end=at(hi), mid=at((lo+hi)/2);
            const grade=height(mid,.105);
            if ([start,mid,end].some(q=>Math.abs(height(q,.07)-grade)>.025 || Math.abs(height(q,.155)-grade)>.025)) {
                if ((hi-lo)*Math.hypot(a[0]-b[0],a[1]-b[1])>.12) {
                    bed(lo,(lo+hi)/2); bed((lo+hi)/2,hi);
                }
                return;
            }
            // Outside to inside gives upward winding. The narrow rebate under the face is the movement joint.
            const stock = grade<-.30 ? -10.40 : grade<-.06 ? -10.50 : -10.60;
            loop([start,end],[[grade-.008,.160,.26],[grade+.009,.146,.21],
                [grade+.015,.097,.32],[grade+.010,.070,.81],[grade+.015,.048,.92]],stock);
        }
        bed(0,1);
    }
    const mesh=new BufferGeometry();
    mesh.setAttribute("position",new Float32BufferAttribute(pos,3));
    mesh.setAttribute("uv",new Float32BufferAttribute(uv,2));
    mesh.setIndex(indices);
    mesh.computeVertexNormals();
    put(mesh,x,0,z,0xc9b9a0,{...options,footing:true,surface:1});
}
