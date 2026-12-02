// The rehearsal wing closes the blank north side of the Lyric parcel at the end of Pylon Row.
import plan from "./lyric-plan.json";
import { paint as p } from "./kit.js";

export function rehearsalWing(k) {
    k.section("lyric_studios");
    const [left,back,w,d] = plan.studios;
    const x=left+w/2,z=back+d/2;
    // The recessed core supplies the back of real rooms. Daylight enters between the slabs.
    k.block(x,9.1,z,w-3.45,18.2,d-3.45,0x846449,1.05);
    let below=0;
    for (const [y,h] of plan.studioBays) {
        const sill=y-h/2, head=y+h/2;
        k.block(x,(below+sill)/2,z,w,sill-below,d,p.stone,1.35);
        k.block(x,sill-.075,z,w+.045,.15,d+.045,p.cap,1.36);
        below=head;
    }
    k.block(x,(below+18.5)/2,z,w,18.5-below,d,p.stone,1.35);
    k.block(x,18.52,z,w+.12,.26,d+.12,p.cap,1.38);
}
