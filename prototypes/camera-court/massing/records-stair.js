import { BufferGeometry, Float32BufferAttribute } from "three";
import { finish } from "./architectural-finishes.js";
import { paint } from "./kit.js";
import { timberBoard } from "./surface-uv.js";

const thickness = .044;
const overhang = .020;
const wood = [0x92694a, 0x896448, 0x916b4c, 0x966d4e];

// The bronze insert is part of the nose profile. Its two edges meet the wood
// exactly, including in the distant mesh and when seen sideways from the street.
function treadSection(length, depth) {
    const front = depth / 2 + overhang, back = -depth / 2;
    const top = thickness / 2, bottom = -top;
    const section = [[back,top],[front-.008,top],[front,top-.008],
        [front,top-.016],[front,top-.024],[front,bottom+.005],[front-.005,bottom],[back,bottom]];
    const timber = [], bronze = [];
    const at = (i, side) => [side * length / 2, section[i][1], section[i][0]];
    function triangle(dst, a, b, c) { dst.push(...a,...b,...c); }
    for (let i=0; i<section.length; i++) {
        const next = (i+1)%section.length;
        const dst = i === 3 ? bronze : timber;
        triangle(dst,at(i,-1),at(next,-1),at(next,1));
        triangle(dst,at(i,-1),at(next,1),at(i,1));
    }
    for (let i=1; i<section.length-1; i++) {
        triangle(timber,at(0,1),at(i,1),at(i+1,1));
        triangle(timber,at(0,-1),at(i+1,-1),at(i,-1));
    }
    function mesh(positions) {
        const g = new BufferGeometry();
        g.setAttribute("position",new Float32BufferAttribute(positions,3));
        g.setAttribute("uv",new Float32BufferAttribute(new Float32Array(positions.length/3*2),2));
        g.computeVertexNormals();
        return g;
    }
    return [mesh(timber), mesh(bronze)];
}

export function recordsTreads(k, terrace) {
    for (const [row, tread] of terrace.treads.entries()) {
        const [left, back, span, depth] = tread.rect;
        const z = back + depth / 2;
        const support = tread.h - thickness;
        k.block(left+span/2,support/2,z,span,support,depth,paint.stone,0,{pavers:true});
        // The long sections can be replaced individually. Alternate the butt
        // joints between risers and let the outside ends show their crosscut.
        const breaks = row%2 ? [0,.28,.65,1] : [0,.38,.73,1];
        for (let j=0; j<3; j++) {
            const width = (breaks[j+1]-breaks[j])*span - .003;
            const x = left + (breaks[j]+breaks[j+1])*span/2;
            const y = tread.h - thickness/2;
            const [board, edging] = treadSection(width,depth);
            timberBoard(board,[width,thickness,depth+overhang],x,z);
            k.put(board,x,y,z,wood[(row*3+j)%wood.length],{surface:finish.walnut,surfaceUV:true});
            k.put(edging,x,y,z,0xa98b60,{surface:finish.bronze});
        }
    }
}
