// bun massing/godot-export.js <scratch directory>. pack_harbour.gd turns these buffers into a native scene.
import * as T from "three";
import { mergeVertices } from "three/addons/utils/BufferGeometryUtils.js";
import { openSync, closeSync, writeSync, mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { execFileSync } from "node:child_process";
import { buildDistrict } from "./district.js";
import { districtInterests } from "./quarter-interests.js";
import { facadeMaterial } from "./facade.js";
import { skytrainCars } from "./skytrain-model.js";
import { liftCar } from "./lift-fittings.js";
import { trimTexture } from "./transit-trim.js";
import { coloured } from "./life.js";
import { writeLayout } from "./godot-layout.js";

const dir = process.argv[2];
if (!dir) throw Error("Supply a scratch directory");
mkdirSync(dir, { recursive: true });
const scene = new T.Scene();
buildDistrict(scene, true, { furnishedCafe: true, originalFountain: true, encodeFinishes: true });
districtInterests(scene);
scene.updateMatrixWorld(true);
const buildings = scene.children.filter((n) => n.isMesh && !n.material.isShaderMaterial);
const train = [];
const parts = ["stripe", "car", "nose", "door", "joint", "farCar", "farNose"];
skytrainCars([{ line: { id: "civic" } }], {
    coloured,
    pool(geometry) {
        const mesh = new T.Mesh(geometry, new T.MeshStandardMaterial());
        mesh.name = "solid__train__" + parts[train.length];
        train.push(mesh);
        return mesh;
    },
});
const file = openSync(join(dir, "city.meshes"), "w");
function count(n) {
    const b = Buffer.alloc(4);
    b.writeUInt32LE(n);
    writeSync(file, b);
}
function array(a) {
    const b = Buffer.from(a.buffer, a.byteOffset, a.byteLength);
    count(b.length);
    writeSync(file, b);
}
const car = liftCar();
count(buildings.length + train.length + 1);
let triangles = 0;
for (const [i, mesh] of [...buildings, ...train, car].entries()) {
    array(Buffer.from(mesh.name || "solid__city__interest" + i));
    const input = mesh.geometry;
    input.applyMatrix4(mesh.matrixWorld);
    const g = mergeVertices(input, 0.00005);
    array(g.attributes.position.array);
    array(g.attributes.normal.array);
    const tint = new Float32Array(g.attributes.position.count * 4);
    const c = new T.Color();
    const finish = g.attributes.finish;
    for (let j = 0; j < g.attributes.position.count; j++) {
        if (g.attributes.color) c.fromBufferAttribute(g.attributes.color, j);
        else c.copy(mesh.material.color);
        c.convertLinearToSRGB().toArray(tint, j * 4);
        // Only tagged architecture consumes alpha. Other materials may use opacity.
        const tag = finish?.getX(j) ?? 0;
        tint[j * 4 + 3] = tag ? tag / 8 : 1;
    }
    array(tint);
    array(g.attributes.uv?.array ?? new Float32Array());
    const index = Int32Array.from(g.index.array);
    // Godot's front face is clockwise in the same Y-up coordinate system.
    for (let j = 0; j < index.length; j += 3) [index[j + 1], index[j + 2]] = [index[j + 2], index[j + 1]];
    array(index);
    triangles += index.length / 3;
}
closeSync(file);
const lighting = fileURLToPath(new URL("../../airmail/author/architectural_occlusion.py", import.meta.url));
execFileSync("uv", ["run","--python","3.12","--script",lighting,join(dir,"city.meshes")], {stdio:"inherit"});
const atlas = facadeMaterial().map.image;
writeFileSync(join(dir, "facade.rgba"), atlas.data);
writeFileSync(join(dir, "facade.json"), JSON.stringify([atlas.width, atlas.height]));
const trim = trimTexture().image;
writeFileSync(join(dir, "transit-trim.rgba"), trim.data);
writeFileSync(join(dir, "transit-trim.json"), JSON.stringify([trim.width, trim.height]));
writeLayout(join(dir, "harbour_plan.json"));
console.log(buildings.length, "city batches,", triangles, "source triangles");
