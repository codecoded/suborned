// The surveyed perimeter carries the enamel brow, the lamps and the shadow they cast.
import * as T from "three";
import { paint as p } from "./kit.js";
import { lettering } from "./garden-forms.js";
import plan from "./lyric-plan.json";
import { projectionRoof } from "./lyric-projection.js";

export function lyricEnvelope(k,x,z) {
    projectionRoof(k,x,z);
    const rows = plan.brow;
    const faces = [];
    for (const [i, a] of rows.slice(0,-1).entries()) {
        const b=rows[i+1];
        const point=(row,offset,y)=>[row[0]+row[2]*offset,y,row[1]+row[3]*offset];
        const section = row => [point(row,-1.8,row[4]+.03),point(row,row[5],row[4]),
            point(row,row[5]+.1,row[4]+.36),point(row,row[5],row[4]+row[6]),
            point(row,-1.8,row[4]+row[6]-.08)];
        const aa=section(a),bb=section(b);
        for (let n=0;n<4;n++) faces.push(...aa[n],...aa[n+1],...bb[n+1],...aa[n],...bb[n+1],...bb[n]);
    }
    const skin=new T.BufferGeometry();
    skin.setAttribute("position",new T.Float32BufferAttribute(faces,3));
    skin.computeVertexNormals();
    k.put(skin,x,0,z,0xa21e28);
    const b=plan.blade, [cx,cz]=b.centre, h=b.height-b.base;
    k.block(x+cx,b.base+h/2,z+cz,b.depth,h,b.width,0xffdfac,.12);
    for (const side of [-1,1]) {
        k.block(x+cx+side*b.depth*.51,b.base+h*.50,z+cz,.032,h-.54,b.width-.24,0x7b1727);
        lettering(k,"LYRIC",x+cx+side*(b.depth/2+.045),b.height-2.3,z+cz,1.34,0xffdd9b,side*Math.PI/2,true);
    }
    k.block(x-5.28,1.05,z-.10,1.05,2.10,3.74,0xa1282a,.44);
    k.block(x-5.28,3.25,z-.10,1.24,.33,3.86,p.brass,.44);
}
