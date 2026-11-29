import * as T from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

async function unpack(text) {
    let stream;
    if (text.startsWith("/")) {
        const response = await fetch(text);
        if (!response.ok) throw new Error("City mesh unavailable (" + response.status + ").");
        stream = response.body;
    } else {
        const bytes = Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
        stream = new Blob([bytes]).stream();
    }
    return new Response(stream.pipeThrough(new DecompressionStream("gzip"))).arrayBuffer();
}
export async function loadLibrary() {
    const data = JSON.parse(document.querySelector("#assets").textContent);
    document.querySelector("#assets").remove();
    const loader = new GLTFLoader(),
        models = {},
        images = {};
    const tex = new T.TextureLoader(),
        textures = ["stone", "wardrobe", "lantern", "market", "palm", "poses"];
    const total = Object.keys(data.models).length + textures.length;
    let loaded = 0;
    const progress = () => {
        document.querySelector("#loading").textContent = "Opening Parcel Court… " + ++loaded + " / " + total;
    };
    const geometry = Object.entries(data.models).map(async ([key, value]) => {
        models[key] = await loader.parseAsync(await unpack(value), "");
        progress();
    });
    const surfaces = textures.map(async (key) => {
        const t = await tex.loadAsync(data.images[key]);
        t.flipY = false;
        if (key === "poses") {
            t.generateMipmaps = false;
            t.minFilter = T.LinearFilter;
            t.magFilter = T.LinearFilter;
        } else {
            t.colorSpace = T.SRGBColorSpace;
            t.anisotropy = 4;
        }
        images[key] = t;
        progress();
    });
    await Promise.all([...geometry, ...surfaces]);
    for (const role of ["scout", "fixer", "tech", "enforcer"])
        document.querySelector('[data-role="' + role + '"] img').src = data.images[role];
    const meshes = {};
    for (const name of ["meridian", "sky", "trades", "people", "palms"])
        models[name].scene.traverse((obj) => {
            if (obj.isMesh) meshes[obj.name.replace(/_L1$/, "")] = obj.geometry;
        });
    return { models, images, meshes, audio: data.audio, tuning: data.tuning };
}
