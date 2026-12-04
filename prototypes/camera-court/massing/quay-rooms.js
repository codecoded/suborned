// Public-facing fittings at the three gilt cornices. The operator's window has
// a clear lower pane, amber reeding above it and a real switchboard behind it.
import * as T from "three";
import { cyl } from "./kit.js";
import { section } from "./sections.js";
import { timberBoard } from "./surface-uv.js";
import { finish } from "./architectural-finishes.js";
import { relayFittings, stairLight, westWindow } from "./quay-bays.js";

const lapis=0x173858, blue=0x324756, walnut=0x684033, bronze=0x765134, gold=0xd8ab62, ivory=0xead4a3;
export function classifyBay(t, level, x, z) {
    const [,south,west] = t, bow=t[6];
    const court = Math.abs(x-west)<.0001;
    if (!level) {
        if (court && z> -3.9 && z<.52) return {opening:[.05,5.42]};
        if ((court && z>.84) || (z>south-bow && x<.54)) return {opening:[.42,7.91], glazed:true};
    } else {
        const [a,b,lo,hi]=westWindow(t,level);
        if (court && z>a && z<b) return {opening:[lo,hi], glazed:true, inset:level===1?.29:.20};
        if (level===1 && Math.abs(x-t[3])<.0001) {
            if (z>stairLight[0] && z<stairLight[1]) return {opening:[t[4]+.07,t[5]-.20], glazed:true, inset:.12};
            return {plain:true};
        }
    }
    return {plain:x<west+.22 || (z>south-bow && x<1.36)};
}

export function quayRooms(k,x,z,tiers) {
    const put = (g, across, y, along, colour, stock) => k.put(g.translate(across,y,along),x,0,z,colour,{surface:stock});
    function box(a,b, c,d, lo,hi, tint, stock=finish.enamel) {
        const dims=[d-c,hi-lo,b-a], g=new T.BoxGeometry(...dims);
        if (stock===finish.walnut) {
            timberBoard(g,dims,(c+d)/2,(a+b)/2);
            g.translate((c+d)/2,(lo+hi)/2,(a+b)/2);
            k.put(g,x,0,z,tint,{surface:stock, surfaceUV:true});
        } else put(g,(c+d)/2,(lo+hi)/2,(a+b)/2,tint,stock);
    }
    function bar(a,b,r,tint,stock=finish.bronze, reed=false) {
        const va=new T.Vector3(a[1],a[2],a[0]), vb=new T.Vector3(b[1],b[2],b[0]);
        const dir=vb.clone().sub(va), g=new T.CylinderGeometry(r,r,dir.length(),reed?5:8,1,reed);
        g.applyQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),dir.normalize()));
        const centre=va.add(vb).multiplyScalar(.5);
        put(g,centre.x,centre.y,centre.z,tint,stock);
    }
    // A transfer is one face in the same opaque batch as the clay. Its pigment
    // comes from the lettering and instruments printed for the full-scale model.
    function print(a,b,across,lo,hi,slot) {
        const g=new T.PlaneGeometry(b-a,hi-lo).rotateY(-Math.PI/2), uv=g.attributes.uv;
        const [u0,v0,u1,v1]=slot;
        for(let i=0;i<uv.count;i++) uv.setXY(i,4*T.MathUtils.lerp(u0,u1,uv.getX(i)),2*T.MathUtils.lerp(v0,v1,1-uv.getY(i)));
        k.put(g.translate(across,(lo+hi)/2,(a+b)/2),x,0,z,lapis,{tower:true,floors:true,surface:finish.enamel});
    }
    const publicWest=tiers[0][2];
    const apron=[];
    for(let j=0;j<=14;j++) {
        const along=-3.91+4.57*j/14, f=(along+3.91)/5.70;
        apron.push([-along,5.38+2.62*f*f*(3-2*f)-.083]);
    }
    apron.push([-.66,5.30],[3.91,5.30]);
    put(section(apron,.072).rotateY(Math.PI/2),publicWest-.015,0,0,lapis,finish.enamel);
    box(-3.90,.52,publicWest+.53,publicWest+.67,.05,5.43,lapis);
    for (const a of [-3.90,.42]) box(a,a+.10,publicWest-.02,publicWest+.61,.05,5.43,lapis);
    box(-3.90,.52,publicWest-.02,publicWest+.61,5.26,5.43,lapis);
    box(-3.75,.38,publicWest-.06,publicWest+.55,3.22,3.87,lapis);
    print(-3.71,.34,publicWest-.071,3.26,3.83,[.004,.008,.996,.242]);
    box(-2.25,-.64,publicWest+.46,publicWest+.53,.06,3.10,bronze,finish.bronze);
    box(-2.14,-.75,publicWest+.438,publicWest+.46,.22,2.98,blue);
    box(-2.13,-.76,publicWest+.425,publicWest+.44,.23,.67,walnut,finish.walnut);
    bar([-.91,publicWest+.39,1.03],[-.91,publicWest+.39,1.51],.027,gold);
    box(-3.63,-2.50,publicWest+.39,publicWest+.53,1.02,1.09,walnut,finish.walnut);
    box(-3.28,-2.80,publicWest+.43,publicWest+.50,1.09,1.71,blue);

    // Window head, sill and back return continue around the public corner.
    const bow=tiers[0][6], centre=tiers[0][1]-bow, across=publicWest+bow;
    const trace=[[.84,publicWest],[1.67,publicWest],[2.46,publicWest]];
    for(let i=0;i<=10;i++) {
        const a=(i/10-1)*Math.PI/2;
        trace.push([centre+bow*Math.cos(a),across+bow*Math.sin(a)]);
    }
    trace.push([tiers[0][1],.54]);
    for(let i=0;i<trace.length;i++){
        const [a,c]=trace[i];
        if(i===0||i===1||i===2||i===3||i===8||i===13||i===trace.length-1)
            bar([a,c,.42],[a,c,3.32],.027,bronze);
        if(!i) continue;
        const [b,d]=trace[i-1];
        for(const y of [.45,3.30,7.88]) bar([a,c,y],[b,d,y],.037,gold);
        // The warm acoustic screen is opaque behind the reeded upper pane.
        const va=new T.Vector3(d,0,b), vb=new T.Vector3(c,0,a), dir=vb.clone().sub(va);
        const g=new T.BoxGeometry(.053,4.70,dir.length()+.002).rotateY(Math.atan2(dir.x,dir.z));
        const mid=va.add(vb).multiplyScalar(.5), inward=new T.Vector3(dir.z,0,-dir.x).normalize().multiplyScalar(.12);
        put(g,mid.x+inward.x,5.64,mid.z+inward.z,0xa97948,finish.bronze);
        const count=Math.ceil(dir.length()/.19);
        for(let j=0;j<count;j++) {
            const at=(j+.5)/count, s=b+(a-b)*at+inward.z*.7, t=d+(c-d)*at+inward.x*.7;
            bar([s,t,3.41],[s,t,7.81],.014,gold,finish.bronze,true);
        }
    }
    // Close the room against the back of the curved window, including the two
    // reveals. Oblique views through the glass must terminate inside the exchange.
    box(.76,.86,publicWest-.004,.79,.25,8.04,0xa98b6c,finish.render);
    box(.76,4.374,.53,.79,.25,8.04,0xa58767,finish.render);
    const roomPlan=new T.Shape(trace.map(([s,c])=>new T.Vector2(c,-s)));
    roomPlan.lineTo(.54,-.84);
    roomPlan.closePath();
    const tile=new T.ShapeGeometry(roomPlan).rotateX(-Math.PI/2);
    put(tile,.0,.415,0,0x8a7b65,finish.limestone);
    const ceiling=new T.ShapeGeometry(roomPlan).rotateX(-Math.PI/2);
    const ceilingIndices=ceiling.index.array;
    for(let i=0;i<ceilingIndices.length;i+=3) [ceilingIndices[i],ceilingIndices[i+2]]=[ceilingIndices[i+2],ceilingIndices[i]];
    ceiling.computeVertexNormals();
    // The folded head closes the top reveal behind the inset reeded screen.
    put(ceiling.clone(),0,7.91,0,bronze,finish.bronze);
    put(ceiling,0,3.36,0,0xd8bc8f,finish.porcelain);
    box(.98,3.55,-.22,.55,.18,1.08,walnut,finish.walnut);
    box(1.13,3.40,.10,.39,1.08,2.24,blue);
    for(let bank=0;bank<3;bank++) {
        const start=1.21+bank*.73;
        box(start,start+.64,.052,.108,1.19,2.09,0x333c3c);
        for(let row=0;row<3;row++) {
            box(start+.045,start+.595,.037,.057,1.37+row*.245,1.39+row*.245,gold,finish.bronze);
            for(let col=0;col<4;col++) {
                const socket=cyl(.031,.036,.026,6).rotateZ(Math.PI/2);
                put(socket,.027,1.33+row*.245,start+.087+col*.15,col===bank?ivory:bronze,finish.bronze);
            }
        }
        const lead=start+.087+bank*.15;
        bar([lead,.002,1.58],[lead-.09,-.031,1.19],.014,0x8e342c,finish.enamel,true);
        bar([lead-.09,-.031,1.19],[lead+.15,.005,1.32],.014,0x8e342c,finish.enamel,true);
    }
    for(const s of [1.35,2.95]) {
        bar([s,-.49,3.31],[s,-.49,2.94],.023,bronze);
        put(cyl(.13,.24,.115,12),-.49,2.92,s,gold,finish.bronze);
    }

    relayFittings(put,box,bar);
    for(const [i,t] of tiers.entries()) {
        if(!i)continue;
        const [n,s,w,e]=t, [a,b,lo,hi]=westWindow(t,i);
        if(i===1) {
            // The relay room runs right through to the east stair light. The half landing
            // and last flight need that depth, including the return behind the west jamb.
            for (const u of [n+.08,s-.18]) box(u,u+.10,w+.09,e-.06,t[4],t[5]-.12,0xba9977,finish.render);
            const [left,right]=stairLight, sill=t[4]+.07, head=t[5]-.20;
            for (const [u,v] of [[n+.09,left],[right,s-.08]]) box(u,v,e-.14,e-.05,t[4],t[5]-.12,0xc4a583,finish.render);
            for (const u of [left,right-.065]) box(u,u+.065,e-.14,e+.018,sill,head,bronze,finish.bronze);
            for (const h of [sill,13.206,head-.07]) box(left,right,e-.14,e+.018,h,h+.07,bronze,finish.bronze);
            for (const u of [left+.57,right-.55]) bar([u,e-.10,sill],[u,e-.10,head],.025,gold);
            // The pair of landing lamps sits behind the nickel blind, above the clear view.
            for(const fraction of [.34,.74]) {
                const u=a+(b-a)*fraction;
                box(u-.39,u+.39,w+.84,w+1.05,lo+.13,lo+.92,walnut,finish.walnut);
                bar([u,w+.89,hi-.30],[u,w+.89,hi-.73],.022,bronze);
                put(cyl(.085,.19,.12,12),w+.89,hi-.77,u,gold,finish.bronze);
                put(cyl(.17,.135,.05,12),w+.89,hi-.85,u,ivory,finish.porcelain);
            }
            continue;
        }
        box(a,b,w+.08,w+1.57,lo,lo+.11,walnut,finish.walnut);
        box(a,b,w+.08,w+1.57,hi-.11,hi,0xd4bda0,finish.porcelain);
        box(a,b,w+1.54,w+1.64,lo,hi,0x9d8971,finish.render);
        for(const u of [a,b-.09]) box(u,u+.09,w+.10,w+1.56,lo,hi,0xb09e84,finish.render);
        // Back wall instruments sit above the real slab on the control level.
        box(a+.29,b-.32,w+.57,w+1.46,lo+.12,lo+1.00,walnut,finish.walnut);
        box(a+.28,b-.30,w+.54,w+1.50,lo+1.00,lo+1.10,gold,finish.bronze);
        box(a+.31,b-.32,w+1.35,w+1.54,lo+1.07,hi-.34,lapis);
        const split=a+(b-a)*.61;
        print(a+.40,split-.07,w+1.33,lo+1.16,hi-.43,[.005,.268,.639,.992]);
        print(split+.04,b-.39,w+1.33,lo+1.32,hi-.52,[.666,.28,.985,.975]);
        const mid=(split+.04+b-.39)/2;
        bar([mid,w+1.305,lo+1.37],[mid+.20,w+1.305,hi-.82],.023,0x9f322a,finish.enamel);
        box(a+.73,a+1.17,w+.27,w+.61,lo+.39,lo+.52,walnut,finish.walnut);
        box(a+.73,a+1.17,w+.22,w+.28,lo+.49,lo+1.04,bronze,finish.bronze);
    }
}
