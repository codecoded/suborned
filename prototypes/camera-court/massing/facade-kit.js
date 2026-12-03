import { paint } from "./kit.js";
import { bevel, rounded, shell } from "./sections.js";
import { finish } from "./architectural-finishes.js";

// Sunrooms and balcony rails fit the actual apartment setbacks. All parts share
// the shell's opaque sector. The sunlight can pass through the open rail.
export function apartmentTerrace(k, x, y, z, width, depth) {
    const frame = { tower: true, surface: finish.bronze };
    k.put(shell(rounded, [
        [y-.28,width+.16,depth+.16],[y-.19,width+.46,depth+.46],[y,width+.46,depth+.46],
    ]), x, 0, z, paint.cap, {tower:true});
    // The nosing and top rail follow the same surveyed outline.
    const edge = [14,15,0,1,2,3].map(i => [x+rounded[i][0]*width*.5, z+rounded[i][1]*depth*.5]);
    for (let i=1; i<edge.length; i++) {
        const [ax,az]=edge[i-1], [bx,bz]=edge[i];
        const count = Math.ceil(Math.hypot(bx-ax,bz-az)/2.75);
        for(let j=0; j<count; j++) {
            k.block(ax+(bx-ax)*j/count,y+.455,az+(bz-az)*j/count,.068,.91,.068,paint.brass,0,frame);
        }
        const length=Math.hypot(bx-ax,bz-az), yaw=Math.atan2(bx-ax,bz-az);
        for(const [height,thick] of [[.91,.075],[.42,.045]]) {
            k.block((ax+bx)/2,y+height,(az+bz)/2,thick,thick,length+.025,paint.brass,0,{...frame,yaw});
        }
    }
    const [endX,endZ]=edge.at(-1);
    k.block(endX,y+.455,endZ,.068,.91,.068,paint.brass,0,frame);
}

export function roofSunroom(k, x, y, z, width, depth, rise) {
    const top = y + rise;
    const room = shell(rounded, [[0, width, depth], [rise, width, depth]], rise);
    k.put(room, x, y, z, paint.stone, { tower: true, floors: true, bayUse: "dwelling" });
    // A pressed copper cap rolls over the rounded ends and into a bronze drip.
    k.put(shell(rounded, [
        [top - .12, width + .31, depth + .32], [top + .07, width + 1.05, depth + 1.15,0,.24],
        [top + .28, width + .87, depth + 1.02,0,.22], [top + .55, width - .08, depth - .05],
        [top + .66, width - .85, depth - .76],
    ]), x, 0, z, 0xa16548, { tower: true, surface: finish.bronze });
}

export function stairLantern(k, x, y, z, width, depth, rise) {
    // Smaller stair halls use a bank of bronze ventilation blades in a pale shell.
    k.put(shell(bevel, [[y,width,depth],[y+rise,width,depth]]),x,0,z,paint.plaster,{tower:true});
    for (const side of [-1,1]) {
        for (let i=0; i<3; i++) {
            k.block(x,y+rise*(.36+.20*i),z+side*depth*.5,width*.66,.11,.20,paint.brass,0,{tower:true});
        }
    }
    k.put(shell(bevel,[[y+rise-.08,width+.20,depth+.20],[y+rise+.14,width+.42,depth+.42]]),
        x,0,z,paint.cap,{tower:true});
}
