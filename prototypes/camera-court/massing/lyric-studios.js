// The rehearsal wing closes the blank north side of the Lyric parcel at the end of Pylon Row.
import plan from "./lyric-plan.json";
import { paint as p } from "./kit.js";

export function rehearsalWing(k) {
    k.section("lyric_studios");
    const [left,back,w,d] = plan.studios;
    const x=left+w/2,z=back+d/2, bronze=0x927656, sandstone=0xd9bd99, glass=0x63574a;
    // A quieter buff-stone street wall. Inset strip windows show real parallax above the dark plinth.
    k.block(x,8.96,z,w-.6,17.92,d-.6,sandstone,.85);
    for (const [y,h] of [[2.38,2.84],[7.00,2.02],[10.65,2.02],[14.26,2.20]]) {
        k.block(x,y,z,w-.16,h,d-.16,glass,.96,{window:true});
        k.block(x,y-h/2-.095,z,w+.05,.21,d+.05,p.cap,1.);
        for(let i=0;i<7;i++) {
            const along=back+2.03+i*2.90;
            k.block(left+.018,y,along,.14,h+.22,.12,bronze,.024);
            if ((i+Math.round(y))%3===0)
                for (let slat=0;slat<4;slat++)
                    k.block(left-.018,y+h*.41-slat*.105,along+1.30,.115,.087,2.38,0xa88259,.024);
        }
    }
    for (const [y,h,expand,c] of [[.28,.53,.12,0xb9aa98],[4.30,.43,.19,p.cap],
        [4.57,.10,.21,bronze],[15.87,.46,.26,p.cap],[18.48,.34,.20,p.cap]])
        k.block(x,y,z,w+expand,h,d+expand,c,1.10);
    // Tapered returns and shadow recesses form a pylon at the intersection.
    for(const at of [back+1.0,back+d-1.0]) {
        k.block(left-.065,8.7,at,.68,17.40,.65,p.stone,.12);
        k.block(left-.35,8.65,at,.116,16.82,.145,bronze,.04);
    }
    for (const at of [back+5.0,back+10.7,back+16.5]) {
        k.block(left-.19,3.78,at,.74,.18,4.55,bronze,.09);
        k.block(left-.35,3.68,at,.95,.10,4.50,0xb46041,.10);
    }
}
