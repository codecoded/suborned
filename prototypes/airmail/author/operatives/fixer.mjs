// bun fixer.mjs <preferred HML v158.glb> <fixer_atlas.py output> <runtime fixer.glb>
import {readFile} from 'node:fs/promises';
import {join} from 'node:path';
import {NodeIO} from '@gltf-transform/core';
import {dedup, joinPrimitives, prune, resample, simplifyPrimitive, weld} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';

const [source, maps, dest] = process.argv.slice(2);
const io = new NodeIO();
const doc = await io.read(source), root = doc.getRoot();
const materials = root.listMaterials().slice();
const tiles = JSON.parse(await readFile(join(maps,'tiles.json')));
await doc.transform(prune({keepAttributes:true}), weld());
const stock = doc.createMaterial('Fixer, fitted game wardrobe');
for (const [key,name] of [['colour','fixer_body_albedo'],['normal','normal'],['orm','orm']]) {
    const tex = doc.createTexture(name).setImage(await readFile(join(maps,key+'.jpg'))).setMimeType('image/jpeg');
    if (key === 'colour') stock.setBaseColorTexture(tex);
    if (key === 'normal') stock.setNormalTexture(tex);
    if (key === 'orm') stock.setMetallicRoughnessTexture(tex).setOcclusionTexture(tex);
}
const motions = new Map(Object.entries({
    'Catwalk Idle':'idle','Standard Walk':'walk','W1 Walk Aim F Loop IPC':'walk_armed',
    'W1 Stand Aim Idle IPC':'aim','W1 Stand Fire Single':'fire','Drawing Gun':'draw',
    'Pistol To Idle':'holster','Falling Forward Death':'down'
}));
for (const a of root.listAnimations()) {
    if (!motions.has(a.getName())) {
        for (const channel of a.listChannels()) channel.dispose();
        for (const sampler of a.listSamplers()) sampler.dispose();
        a.dispose();
        continue;
    }
    a.setName(motions.get(a.getName()));
    // Locomotion is driven by the pavement navigator. Keep the source's vertical stride.
    if (a.getName().includes('walk')) for (const c of a.listChannels()) {
        if (c.getTargetNode().getName() !== 'Hips' || c.getTargetPath() !== 'translation') continue;
        const samples = c.getSampler().getOutput().getArray();
        for (let i=3;i<samples.length;i+=3) { samples[i]=samples[0]; samples[i+2]=samples[2]; }
    }
}
await MeshoptSimplifier.ready;
const body = [], weapon = [];
let bodyNode;
for (const node of root.listNodes()) {
    const mesh = node.getMesh();
    if (!mesh) continue;
    const name = node.getName();
    if (!name.endsWith('LOD0')) throw new Error('Unexpected extra detail level '+name);
    for (const p of mesh.listPrimitives()) {
        const slot = materials.indexOf(p.getMaterial());
        if (slot<0) throw new Error('Unmapped outfit material '+name);
        const protectedFace = slot===4;
        if (!protectedFace) simplifyPrimitive(p,{simplifier:MeshoptSimplifier,ratio:slot===2?.7:.50,error:.008});
        const uv = p.getAttribute('TEXCOORD_0').clone();
        p.setAttribute('TEXCOORD_0',uv);
        const values = uv.getArray().slice(), [x,y,w] = tiles[slot];
        for (let i=0;i<values.length;i+=2) {
            values[i] = (x+4+values[i]*(w-8))/2048;
            values[i+1] = (y+4+values[i+1]*(w-8))/2048;
        }
        uv.setArray(values);
        p.setMaterial(stock);
        if (slot===2) weapon.push(node);
        else if (slot!==1) { body.push(p); bodyNode ??= node; }
    }
}
// These four pieces share the same skinned coordinate system and bind matrices.
const joined = joinPrimitives(body);
for (const node of root.listNodes()) {
    if (node.getMesh()?.listPrimitives().some(p=>body.includes(p))) node.setMesh(null);
}
bodyNode.setMesh(doc.createMesh('Fixer uniform and protected face').addPrimitive(joined));
for (const [i,node] of weapon.entries()) node.setName('CellWeapon'+i);
for (const n of root.listNodes()) if (n.getName().includes('BunLongPonytail_Attachment_LOD0')) n.setName('FixerPonytail');
await doc.transform(resample(),dedup(),prune());
for (const accessor of root.listAccessors()) {
    if (accessor.listParents().every(p=>p===root)) accessor.dispose();
}
console.log('Fixer takes',root.listAnimations().map(a=>a.getName()).join(', '));
console.log('Triangles',root.listMeshes().map(m=>[m.getName(),m.listPrimitives().reduce((sum,p)=>sum+p.getIndices().getCount()/3,0)]));
await io.write(dest,doc);
