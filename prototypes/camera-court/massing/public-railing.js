// A die-pressed nickel standard. The through-eye and flared shoe stay in the
// silhouette at squad distance. Both sides and the return share one trim sample.
import * as T from "three";
import { paint } from "./kit.js";
import { stanchion } from "./transit-trim.js";

const shape = new T.Shape([
    [-.082,0], [.088,0], [.045,.09], [.040,.63],
    [.134,.982], [-.076,.982], [-.043,.62], [-.052,.09]
].map(([x,y]) => new T.Vector2(x,y)));
shape.holes.push(new T.Path([
    [-.021,.930], [.088,.950], [-.005,.748]
].map(([x,y]) => new T.Vector2(x,y))));
const pressing = new T.ExtrudeGeometry(shape,{depth:.072,bevelEnabled:false}).translate(0,0,-.036);
const {position,uv,normal} = pressing.attributes;
for (let i=0;i<position.count;i++) {
    const cross = Math.abs(normal.getZ(i)) > .8 ? (position.getX(i)+.12)/.27 : .08;
    uv.setXY(i,T.MathUtils.clamp(cross,0,1),position.getY(i));
}
export function railPost(k, x, base, z, height, dx, dz) {
    const post = pressing.clone().scale(1,height,1);
    k.put(post,x,base,z,paint.metal,{...stanchion,yaw:-Math.atan2(dz,dx)});
}
