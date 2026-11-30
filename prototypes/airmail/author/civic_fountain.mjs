// bun civic_fountain.mjs <original testbed/src> <store/testbed-art/civic-fountain> <output.glb>
// Rebuild the body from the testbed recipe and the original Blender sculpture.
// UV2 tags let three gold orbits move independently in the same draw as the basin.
import { readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [source, art, output] = process.argv.slice(2);
const { buildFountainGeometry } = await import(pathToFileURL(resolve(source, "fountain-geometry.js")));
const { fountainSpec } = await import(pathToFileURL(resolve(source, "fountain-spec.js")));
const chunks = [], accessors = [], views = [], meshes = [], nodes = [];
let binaryLength = 0;

function accessor(array, components, positions = false) {
    const bytes = Buffer.from(array.buffer, array.byteOffset, array.byteLength);
    const padding = (4 - bytes.length % 4) % 4;
    const bufferView = views.push({ buffer: 0, byteOffset: binaryLength, byteLength: bytes.length }) - 1;
    chunks.push(bytes, Buffer.alloc(padding));
    binaryLength += bytes.length + padding;
    const entry = {
        bufferView,
        componentType: array instanceof Float32Array ? 5126 : 5123,
        count: array.length / components,
        type: ["", "SCALAR", "VEC2", "VEC3"][components],
    };
    if (positions) {
        entry.min = [Infinity, Infinity, Infinity];
        entry.max = [-Infinity, -Infinity, -Infinity];
        for (let i = 0; i < array.length; i++) {
            const axis = i % 3;
            entry.min[axis] = Math.min(entry.min[axis], array[i]);
            entry.max[axis] = Math.max(entry.max[axis], array[i]);
        }
    }
    return accessors.push(entry) - 1;
}

function surface() {
    return { positions: [], normals: [], uvs: [], tags: [], indices: [] };
}

function append(target, positions, normals, uvs, indices, tag, offset = [0, 0, 0], flipUV = false) {
    const base = target.positions.length / 3;
    for (let i = 0; i < positions.length / 3; i++) {
        for (let axis = 0; axis < 3; axis++) {
            target.positions.push(positions[3 * i + axis] + offset[axis]);
            target.normals.push(normals[3 * i + axis]);
        }
        const v = uvs?.[2 * i + 1] ?? 0;
        target.uvs.push(uvs?.[2 * i] ?? 0, flipUV ? 1 - v : v);
        target.tags.push(tag, 0);
    }
    for (const index of indices) target.indices.push(index + base);
}

function emit(name, part) {
    if (part.positions.length / 3 > 65535) throw Error("Fountain exceeds its 16-bit index budget");
    const attributes = {
        POSITION: accessor(Float32Array.from(part.positions), 3, true),
        NORMAL: accessor(Float32Array.from(part.normals), 3),
        TEXCOORD_0: accessor(Float32Array.from(part.uvs), 2),
        TEXCOORD_1: accessor(Float32Array.from(part.tags), 2),
    };
    const indices = accessor(Uint16Array.from(part.indices), 1);
    meshes.push({ name, primitives: [{ attributes, indices, mode: 4 }] });
    nodes.push({ name, mesh: meshes.length - 1 });
    console.log(name, part.indices.length / 3, "triangles");
}

function sculpture(level, body) {
    const raw = readFileSync(join(art, "sculpture", "atom-" + level + "-v1.glb"));
    const jsonSize = raw.readUInt32LE(12);
    const gltf = JSON.parse(raw.toString("utf8", 20, 20 + jsonSize));
    const binary = raw.subarray(28 + jsonSize);

    function values(id) {
        if (id === undefined) return null;
        const entry = gltf.accessors[id];
        const view = gltf.bufferViews[entry.bufferView];
        const components = { SCALAR: 1, VEC2: 2, VEC3: 3 }[entry.type];
        const [size, read] = {
            5123: [2, "readUInt16LE"], 5125: [4, "readUInt32LE"], 5126: [4, "readFloatLE"],
        }[entry.componentType];
        const offset = (view.byteOffset || 0) + (entry.byteOffset || 0);
        const stride = view.byteStride || components * size;
        return Array.from({ length: entry.count * components }, (_, i) => {
            const address = offset + Math.floor(i / components) * stride + i % components * size;
            return binary[read](address);
        });
    }

    for (const node of gltf.nodes.filter(node => node.mesh !== undefined)) {
        if (node.matrix || node.rotation || node.scale) throw Error("Unexpected source transform " + node.name);
        const orbit = /Gold orbit (\d)/.exec(node.name);
        if (!orbit && !node.name.startsWith("Silver globe")) throw Error("Unexpected sculpture " + node.name);
        // Low three bits store the material. Higher bits select the orbit's angular velocity.
        const tag = orbit ? 2 + 8 * (1 + Number(orbit[1])) : 3;
        for (const primitive of gltf.meshes[node.mesh].primitives) {
            const attributes = primitive.attributes;
            append(body, values(attributes.POSITION), values(attributes.NORMAL), values(attributes.TEXCOORD_0),
                values(primitive.indices), tag, node.translation);
        }
    }
}

const materialTags = { stone: 0, teal: 1, champagne: 2, light: 4, jets: 0, foam: 1 };
for (const level of ["near", "gameplay"]) {
    const parts = buildFountainGeometry(level, fountainSpec, {
        includeSculpture: false, waterContactRadius: .546001283211071,
    });
    const body = surface(), jets = surface();
    for (const [kind, geometry] of Object.entries(parts)) {
        if (kind === "water") continue; // The city batch owns the pool and its reflection material.
        const tag = materialTags[kind];
        if (tag === undefined) throw Error("Unexpected basin material " + kind);
        const target = kind === "jets" || kind === "foam" ? jets : body;
        const attributes = geometry.attributes;
        const indices = geometry.index?.array || Array.from({ length: attributes.position.count }, (_, i) => i);
        append(target, attributes.position.array, attributes.normal.array, attributes.uv?.array,
            indices, tag, [0, 0, 0], true);
    }
    sculpture(level, body);
    emit(level === "near" ? "BodyNear" : "BodyPlay", body);
    if (level === "gameplay") emit("Streams", jets);
}

const document = {
    asset: { version: "2.0", generator: "Suborned Civic Records fountain" },
    buffers: [{ byteLength: binaryLength }], bufferViews: views, accessors, meshes, nodes,
    scenes: [{ nodes: nodes.map((_, i) => i) }], scene: 0,
};
const json = Buffer.from(JSON.stringify(document));
const padded = Buffer.alloc(Math.ceil(json.length / 4) * 4, 32);
json.copy(padded);
const header = Buffer.alloc(20);
header.write("glTF");
header.writeUInt32LE(2, 4);
header.writeUInt32LE(28 + padded.length + binaryLength, 8);
header.writeUInt32LE(padded.length, 12);
header.write("JSON", 16);
const chunk = Buffer.alloc(8);
chunk.writeUInt32LE(binaryLength);
chunk.write("BIN\0", 4);
writeFileSync(output, Buffer.concat([header, padded, chunk, ...chunks]));
