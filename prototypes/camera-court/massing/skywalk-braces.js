import * as T from "three";
import { paint as p, cyl } from "./kit.js";
import { finish } from "./architectural-finishes.js";

// Lower bearing faces are surveyed at hinge height. The western girder spans the Arcade stair.
// The eastern return ties into the stone spine of Quay House.
export const bearings = [
    [-87.18,-19.8,-92.1,-19.8],
    [-85.7,5.23,-85.7,9.8], [-71,5.40,-71,9.8],
    [-37.813,-4.7,-41.8,-4.7],
    [-62.34,-27.89,-62.34,-24.6], [-51.35,-27.82,-51.35,-24.6], [-36.8,-27.80,-36.8,-24.6],
];

// Cast edges catch the low street light. The profile includes its return on both sides.
function casting(points, depth, bevel) {
    const shape=new T.Shape();
    points.forEach(([x,y],i)=>shape[i ? "lineTo" : "moveTo"](x,y));
    shape.closePath();
    return new T.ExtrudeGeometry(shape,{depth:depth-2*bevel,bevelEnabled:true,
        bevelSize:bevel,bevelThickness:bevel,bevelSegments:1}).translate(0,0,-depth/2+bevel);
}

function bearingStone(k,x,z,bx,bz,yaw,length) {
    // A rolled lower arris, a narrow web, and a swept shoulder that meets the soffit.
    const half=[[.235,-.167],[.271,-.142],[.293,-.095],[.293,-.012],
        [.311,.044],[.350,.095],[.408,.133],[.469,.145],[.469,.19]];
    const profile=[...half,...half.map(([u,v])=>[-u,v]).reverse()];
    k.put(casting(profile,length+.56,.018),(x+bx)/2,8.677,(z+bz)/2,
        0xc7b69c,{yaw:yaw+Math.PI/2,surface:finish.limestone});
    // The wall carries an actual corbel. Its concave belly widens into a projecting cap.
    const corbel=[[-.10,.054],[.88,.054],[.88,-.062],[.74,-.103],
        [.60,-.18],[.477,-.30],[.390,-.46],[.334,-.55],[-.10,-.55]];
    k.put(casting(corbel,.765,.030),x,8.50,z,0xd2c2a7,{yaw,surface:finish.limestone});
    const abacus=[[-.11,.105],[.93,.105],[.93,.025],[.874,-.005],[-.11,-.005]];
    k.put(casting(abacus,.88,.017),x,8.48,z,0xe0cdb0,{yaw,surface:finish.limestone});
}

export function skywalkBraces(k) {
    for (const [x,z,bx,bz] of bearings) {
        const length=Math.hypot(bx-x,bz-z), ux=(bx-x)/length, uz=(bz-z)/length;
        const yaw=-Math.atan2(uz,ux);
        const lower = [x+.24*ux,6.55,z+.24*uz], upper=[bx,8.28,bz];
        // Clevis plates hug the wall or column at one end and the underside of the girder at the other.
        const socket=(px,py,pz,ceiling)=>{
            const profile=[[-.065,-.32],[.06,-.32],[.32,-.155],[.375,0],[.32,.155],[.06,.32],[-.065,.32]];
            for (const side of [-1,1]) {
                const jaw=casting(profile,.072,.016).translate(0,0,side*.173);
                if (ceiling) jaw.rotateZ(-Math.PI/2);
                k.put(jaw,px,py,pz,0x88908b,{yaw,surface:finish.nickel});
            }
            const pinY=ceiling?py-.24:py, offset=ceiling?0:.24;
            const pin=cyl(.119,.119,.452,12).rotateX(Math.PI/2);
            k.put(pin,px+offset*ux,pinY,pz+offset*uz,p.metal,{yaw});
            const nut=cyl(.069,.076,.485,6).rotateX(Math.PI/2);
            k.put(nut,px+offset*ux,pinY,pz+offset*uz,0x997f61,{yaw,surface:finish.bronze});
        };
        // The back plate closes the gap between the twin cheeks. The upper end meets the beam.
        // An insulating gasket makes a small shadow line behind the plate, even under the arcade.
        k.block(x+.012*ux,6.55,z+.012*uz,.095,.72,.53,0x514e4a,.038,{yaw});
        k.block(x+.061*ux,6.55,z+.061*uz,.066,.66,.48,p.metal,.034,{yaw});
        k.block(bx,8.536,bz,.69,.095,.48,p.metal,.026,{yaw});
        socket(x,6.55,z,false);
        socket(bx,8.52,bz,true);
        const a=new T.Vector3(...lower), b=new T.Vector3(...upper);
        const direction=b.clone().sub(a), half=direction.length()/2;
        const strut=new T.LatheGeometry([[-half,.105],[-half+.22,.166],[-half+.37,.186],
            [half-.37,.186],[half-.22,.166],[half,.105]].map(([y,r])=>new T.Vector2(r,y)),12);
        const uv=strut.attributes.uv, pos=strut.attributes.position;
        for (let i=0;i<uv.count;i++) uv.setY(i,(pos.getY(i)+half)/(2*half));
        strut.applyQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),direction.normalize()));
        const mid=a.lerp(b,.5);
        k.put(strut,mid.x,mid.y,mid.z,p.metal,{pierStock:"brace",surface:finish.nickel});
        bearingStone(k,x,z,bx,bz,yaw,length);
    }
}
