// Produce a private, offline, double-clickable player using the camera study's pinned Three.
import { createHash } from "node:crypto";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";

const here = import.meta.dir;
const dir = resolve(process.argv[2] ?? "out/scratch/aster/scout-motion-lab/output");
const requireThree = createRequire(join(here, "../camera-court/package.json"));
const bundled = await Bun.build({
    entrypoints: [join(here, "player.js")], format: "iife", target: "browser", minify: true,
    plugins: [{ name: "camera-study-three", setup(builder) {
        builder.onResolve({ filter: /^three($|\/)/ }, ({ path }) => ({
            path: requireThree.resolve(path === "three" ? "three/src/Three.js" : path),
        }));
    } }],
});
if (!bundled.success) throw new AggregateError(bundled.logs, "Movement player could not be bundled");
const model = Buffer.from(await Bun.file(join(dir, "scout-vaults.glb")).arrayBuffer());
const study = await Bun.file(join(dir, "study.json")).json();
if (createHash("sha256").update(model).digest("hex") !== study.modelSHA256)
    throw new Error("Scout and the measurements came from different bakes.");
const font = await Bun.file(join(here, "../airmail/game/records/ui/jost-semibold.ttf")).arrayBuffer();
const assets = JSON.stringify({ study, glb: model.toString("base64") }).replace(/</g, "\\u003c");
const license = await Bun.file(resolve(requireThree.resolve("three/src/Three.js"), "../../LICENSE")).text();
const code = (await bundled.outputs[0].text()).replace(/<\/script/gi, "<\\/script");
const html = (await Bun.file(join(here, "index.html")).text())
    .replace("__FONT__", () => "data:font/ttf;base64," + Buffer.from(font).toString("base64"))
    .replace("__ASSETS__", () => assets)
    .replace("/*__PLAYER__*/", () => "/*\n" + license + "\n*/\n" + code);
await Bun.write(join(dir, "Scout movement lab.html"), html);
console.log(join(dir, "Scout movement lab.html"));
