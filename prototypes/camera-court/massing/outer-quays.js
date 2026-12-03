import { paving } from "./quarter-kit.js";
import { chamfer, rounded, shell } from "./sections.js";
import { cyl } from "./kit.js";

// Plan metres. Keep the channel open at the liner berth, with the northern cities
// on land and an uninterrupted embankment along each side of the inlet.
const near = [[-1480,-330],[-790,-358],[-596,-384],[-440,-358],[-306,-372],[-203,-391],
    [-118,-405],[-46,-382],[146,-344],[285,-302],[580,-334],[910,-284],[1290,-238]];
const far = [[-1480,-615],[-816,-610],[-684,-548],[-469,-604],[-333,-571],[-203,-536],
    [-145,-551],[-23,-653],[191,-643],[353,-545],[552,-541],[727,-630],[1084,-597],[1290,-551]];
const finish = { distant:true };
const glazed = { distant:true, floors:true };

function warehouses(k, x, z, count, yaw, roof) {
    const ux=Math.cos(yaw), uz=-Math.sin(yaw);
    for (let i=0;i<count;i++) {
        const px=x+ux*i*34, pz=z+uz*i*34, w=24+(i%3)*2, h=12+(i%3)*2.8;
        k.put(shell(rounded, [[0,w,38],[h-2,w,38],[h,w-2,36]]),px,0,pz,0xded1ad,{...glazed,yaw});
        k.put(shell(rounded, [[h,w,36],[h+1.3,w-2,34],[h+2,w-4,32]]),px,0,pz,roof,{...finish,yaw});
        // Monitor lights break the long roof as viewed from the raised railway.
        k.put(shell(rounded, [[h+1.5,10,28],[h+4.6,7,25],[h+5,5,24]]),px,0,pz,0x8dacae,{...finish,yaw});
    }
}

// At skyline range, a roof, a cool window course and the street that serves it
// do more for scale than another solitary tower. Each row runs on a real bank.
function avenue(k,x,z,dx,dz,width) {
    const len=Math.hypot(dx,dz), a=-dz/len*width*.5, b=dx/len*width*.5;
    const path=[[x+a,z+b],[x+dx+a,z+dz+b],[x+dx-a,z+dz-b],[x-a,z-b]];
    k.put(paving(path),0,-.34,0,0x65747a,finish);
}

function portBlocks(k,x,z,count,heading,style) {
    const ux=Math.cos(heading), uz=-Math.sin(heading);
    const roofs=[0x876350,0x6c8488,0xcbb891,0x995d4b,0x77918e];
    const offset = style==="gardens" ? 29 : 23;
    avenue(k,x-ux*24-uz*offset,z-uz*24+ux*offset,ux*(count*57-9),uz*(count*57-9),10);
    for (let i=0;i<count;i++) {
        const px=x+ux*57*i, pz=z+uz*57*i, rot={...finish,yaw:heading};
        const h=[24,15,31,18,22][i%5]*(style==="bluffs" ? 1.6 : 1);
        const w=38+i%3*3, depth=style==="gardens" ? 32 : 24;
        const verge=style==="gardens" ? 0x81937b : style==="bluffs" ? 0x939e8a : 0xb9b09c;
        k.put(shell(chamfer,[[-.47,53,depth+17],[.12,53,depth+17]]),px,0,pz,verge,rot);
        const profile=i%3===0 ? rounded : chamfer;
        k.put(shell(chamfer,[[0,w+7,depth+6],[1.25,w+7,depth+6]]),px,-.38,pz,0xb5ac95,rot);
        k.put(shell(profile,[[0,w,depth],[h,w,depth]]),px,0,pz,0xe7d8b9,{...rot,floors:true});
        k.put(shell(profile,[[h-.5,w+.9,depth+.9],[h+.6,w+.9,depth+.9]]),px,0,pz,roofs[i%5],rot);
        if(i%2===0) {
            k.put(shell(profile,[[h+.5,w*.62,depth*.65],[h+6,w*.62,depth*.65],
                [h+7,w*.57,depth*.60]]),px,0,pz,0xc9c3ab,{...rot,floors:true});
        }
        if(style==="gardens") {
            const curb=offset-8;
            for(const along of [-14,0,14]) {
                const tx=px-uz*curb+ux*along, tz=pz+ux*curb+uz*along;
                k.put(cyl(.35,.55,3.6,6),tx,1.5,tz,0x88795d,finish);
                k.put(shell(chamfer,[[2.9,4.1,3.8],[4.8,7,5.8],[7.3,4.6,4],[8.3,1.7,1.9]]),
                    tx,0,tz,i%3===0 ? 0x698668 : 0x47745c,finish);
            }
        }
    }
}

function quayGardens(k) {
    // Two lawns frame a paved walk around the Sphere's lattice feet. Keep the
    // waterfront and Crown Avenue open; plant the spaces between the addresses.
    for(const [x,z,w,d,colour] of [[-436,24,152,65,0x82957a],[-417,-32,132,37,0x799077],
        [-500,-103,96,28,0x899a78],[-508,-241,93,29,0x839371],[-260,-345,110,18,0x8a9b7d]]) {
        k.put(shell(chamfer,[[-.45,w,d],[.20,w,d],[.46,w-1.2,d-1.2]]),x,0,z,colour,finish);
    }
    avenue(k,-505,0,174,0,8.5);
    avenue(k,-502,-109,0,161,8);
    avenue(k,-336,-128,0,186,10);
}

export function outerQuays(k) {
    k.section?.("harbour_inlet");
    k.put(paving([...near,...far.toReversed()]),0,-.39,0,0x427b91,{water:true});
    k.section?.("outer_quays");
    for (const bank of [near,far]) {
        for (let i=1;i<bank.length;i++) {
            const [a,b]=bank[i-1], [x,z]=bank[i], len=Math.hypot(x-a,z-b);
            k.block((x+a)/2,.59,(z+b)/2,4.3,1.97,len+.5,0xc6b592,0,{...finish,yaw:Math.atan2(x-a,z-b)});
        }
    }
    // The launch jetty meets the east side of the liner. The other piers
    // terminate at different depths and keep the channel between them open.
    for (const [x,z,len,w] of [[-183,-414,76,15],[-156,-435,24,45],[-271,-396,55,18],
        [-355,-390,55,21],[65,-385,46,18],[160,-365,54,23],[-482,-584,44,19],[-545,-578,59,24]]) {
        k.block(x,1.24,z,w,3.0,len,0xcabca0,1.8,finish);
    }
    warehouses(k,-352,-333,4,-.14,0x9e6652);
    warehouses(k,37,-331,4,-.15,0x53767c);
    warehouses(k,-533,-646,5,-.12,0xb48a67);
    warehouses(k,32,-686,5,.07,0x557f88);
    warehouses(k,-617,-217,3,Math.PI*.51,0x97765d);
    // Crown Avenue and its two terraces stop at the foot of the terminal.
    avenue(k,-541,-174,239,0,18);
    portBlocks(k,-574,-276,5,.035,"gardens");
    portBlocks(k,-575,-68,5,-.035,"gardens");
    portBlocks(k,-624,96,5,-.03,"gardens");
    portBlocks(k,-752,-306,3,-.09,"bluffs");
    portBlocks(k,-742,-267,4,-1.53,"bluffs");
    portBlocks(k,246,-255,5,.025,"gardens");
    portBlocks(k,278,-205,6,-.058,"bluffs");
    portBlocks(k,-575,-710,6,-.07,"bluffs");
    portBlocks(k,-319,-680,4,.045,"gardens");
    portBlocks(k,78,-709,5,-.035,"bluffs");
    portBlocks(k,-322,-300,4,.10,"yards");
    quayGardens(k);
    k.section?.("");
}
