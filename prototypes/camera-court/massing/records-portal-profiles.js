import * as T from "three";

// The exporter merges equal vertices after the opaque sector is assembled. Separate
// cap normals and the two sides of a carved crease can therefore share a position.
function profileMesh() {
    const positions = [], normals = [], uvs = [], indices = [];
    function vertex(x, y, z, nx, ny, nz, u, v) {
        positions.push(x,y,z); normals.push(nx,ny,nz); uvs.push(u,v);
        return positions.length/3-1;
    }
    function quad(a,b,c,d) { indices.push(a,b,c,a,c,d); }
    function cap(points,y,up,uv) {
        const outline = points.map(p => new T.Vector2(p.x,p.z));
        const ids = points.map(p => vertex(p.x,y,p.z,0,up,0,...uv(p)));
        for (const [a,b,c] of T.ShapeUtils.triangulateShape(outline,[])) {
            if (up>0) indices.push(ids[c],ids[b],ids[a]);
            else indices.push(ids[a],ids[b],ids[c]);
        }
    }
    function finish() {
        const mesh = new T.BufferGeometry();
        mesh.setAttribute("position",new T.Float32BufferAttribute(positions,3));
        mesh.setAttribute("normal",new T.Float32BufferAttribute(normals,3));
        mesh.setAttribute("uv",new T.Float32BufferAttribute(uvs,2));
        mesh.setIndex(indices);
        return mesh;
    }
    return {vertex,quad,cap,finish};
}

// Viewed from above, the two street corners carry most of the contour. The
// shorter, partly embedded returns close the casting on the building side.
function canopyOutline(w,d,r,frontSteps) {
    const cx=w/2-r, cz=d/2-r;
    const corners=[[-cx,-cz,2,2],[-cx,cz,3,frontSteps],[cx,cz,0,frontSteps],[cx,-cz,1,2]];
    const points=[];
    let u=0;
    for (const [x,z,quarter,steps] of corners) {
        for(let j=0;j<=steps;j++) {
            const angle=(quarter+j/steps)*Math.PI/2;
            const nx=Math.sin(angle), nz=Math.cos(angle);
            const p={x:x+r*nx,z:z+r*nz,nx,nz,u:0};
            const last=points.at(-1);
            if(j) u+=r*Math.PI/(2*steps);
            else if(last) u+=Math.hypot(p.x-last.x,p.z-last.z);
            p.u=u;
            points.push(p);
        }
    }
    return points;
}

export function canopyBand(w,h,d,r,layer) {
    const silver=layer==="silver", lip=silver ? .027 : 0;
    const path=canopyOutline(w,d,r,silver ? 8 : 7);
    const mesh=profileMesh();
    function at(p,y,inset,vertical,u) {
        const rise = y+h/2;
        const acrossFace = rise+Math.min(rise,lip)*(Math.SQRT2-1);
        return mesh.vertex(p.x-p.nx*inset,y,p.z-p.nz*inset,
            vertical ? 0 : p.nx, vertical, vertical ? 0 : p.nz,u,32+acrossFace);
    }
    const floor=-h/2, top=h/2;
    for(let i=0;i<path.length;i++) {
        const a=path[i], b=path[(i+1)%path.length];
        const end=i===path.length-1 ? a.u+Math.hypot(a.x-b.x,a.z-b.z) : b.u;
        const sideA=at(a,floor+lip,0,0,a.u), sideB=at(b,floor+lip,0,0,end);
        mesh.quad(sideA,sideB,at(b,top,0,0,end),at(a,top,0,0,a.u));
        if(lip) mesh.quad(at(a,floor,lip,-1,a.u),at(b,floor,lip,-1,end),sideB,sideA);
    }
    const planar=p=>[p.x+w/2,40+p.z+d/2];
    // The brass top and lapis underside are completely inside the silver casting.
    if(layer!=="lapis") mesh.cap(path.map(p=>({x:p.x-lip*p.nx,z:p.z-lip*p.nz})),floor,-1,planar);
    if(layer!=="brass") mesh.cap(path,top,1,planar);
    return mesh.finish();
}

// A narrow reed is carved into the inboard edge of each outer shaft. The two
// lobes meet with distinct tangents at the groove, so it casts a crease.
function shaftSegments(divided) {
    const edges=[];
    function sample(steps,at) {
        let a=at(0);
        for(let j=1;j<=steps;j++) { const b=at(j/steps); edges.push([a,b]); a=b; }
    }
    if(divided) {
        const curves=[
            [4,[[-.91,-.45],[-1.10,.21],[-.88,.86],[-.57,.86]]],
            [2,[[-.57,.86],[-.41,.86],[-.31,.71],[-.25,.54]]],
            [2,[[-.25,.54],[-.15,.76],[.03,.985],[.31,.985]]],
            [4,[[.31,.985],[.79,.985],[1.16,.27],[.92,-.45]]],
        ];
        for(const [steps,points] of curves) {
            const curve=new T.CubicBezierCurve(...points.map(([x,z])=>new T.Vector2(x,z)));
            sample(steps,t=>{
                const p=curve.getPoint(t), tangent=curve.getTangent(t);
                return {x:p.x,z:p.y,nx:-tangent.y,nz:tangent.x};
            });
        }
    } else {
        sample(10,t=>{
            const angle=(t-.5)*Math.PI*1.30, x=Math.sin(angle), z=Math.cos(angle);
            const len=Math.hypot(x*.90,z);
            return {x,z:z*.90,nx:x*.90/len,nz:z/len};
        });
    }
    const first=edges[0][0],last=edges.at(-1)[1];
    edges.push([{...last,nx:0,nz:-1},{...first,nx:0,nz:-1}]);
    return edges;
}

export function carvedShaft(height,cut,side,divided) {
    const edges=shaftSegments(divided);
    // Keep U following the world-space tangent on the mirrored jamb, too.
    if(side<0) edges.reverse().forEach(e=>e.reverse());
    const mesh=profileMesh();
    const head=.21,foot=.23;
    function at(p,y,radius,u) {
        const ny=(foot-head)*(p.nx*p.x+p.nz*p.z)/height;
        const inv=1/Math.hypot(1,ny);
        return mesh.vertex(side*p.x*radius,y,p.z*radius,side*p.nx*inv,ny*inv,p.nz*inv,
            cut*2+u*radius,16+y+height/2);
    }
    let u=0;
    for(const [a,b] of edges) {
        const end=u+Math.hypot(b.x-a.x,b.z-a.z);
        mesh.quad(at(a,-height/2,foot,u),at(b,-height/2,foot,end),
            at(b,height/2,head,end),at(a,height/2,head,u));
        u=end;
    }
    for(const [dir,radius] of [[-1,foot],[1,head]]) {
        const outline=edges.map(([p])=>({x:side*p.x*radius,z:p.z*radius}));
        mesh.cap(outline,dir*height/2,dir,()=>[0,-1]);
    }
    return mesh.finish();
}
