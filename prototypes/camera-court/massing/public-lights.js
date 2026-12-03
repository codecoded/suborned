import * as T from "three";
import { fittingFaces } from "./luminaire-profiles.js";

const templates = new Map();
const colours = {face:0xffe2aa, reed:0xead0a7, bronze:0x9a7048, nickel:0xabaaa0, seal:0x39332d};

export function fitting(k, type, x, y, z, radius) {
    if (!templates.has(type)) {
        const cuts = new Map();
        for (const {stock,vertices} of fittingFaces(type)) {
            if (!cuts.has(stock)) cuts.set(stock, {pos:[],norm:[],uv:[]});
            const cut=cuts.get(stock);
            for (const i of (vertices.length===3 ? [0,1,2] : [0,1,2,0,2,3])) {
                const v=vertices[i];
                cut.pos.push(...v.slice(0,3)); cut.norm.push(...v.slice(3,6)); cut.uv.push(...v.slice(6));
            }
        }
        const meshes=[];
        for (const [stock,cut] of cuts) {
            const geo=new T.BufferGeometry();
            geo.setAttribute("position",new T.Float32BufferAttribute(cut.pos,3));
            geo.setAttribute("normal",new T.Float32BufferAttribute(cut.norm,3));
            geo.setAttribute("uv",new T.Float32BufferAttribute(cut.uv,2));
            meshes.push([geo,colours[stock]]);
        }
        templates.set(type,meshes);
    }
    for (const [geo,colour] of templates.get(type))
        k.put(geo.clone().scale(radius,radius,radius),x,y,z,colour,{opal:true, fixture:true});
}
