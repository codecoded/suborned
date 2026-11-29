import { mkdir, readFile } from "node:fs/promises";
import { createHash } from "node:crypto";
import { resolve, join } from "node:path";
import { spawnSync } from "node:child_process";

const base = import.meta.dir;
const cdn = process.argv.includes("--cdn");
const out = resolve(process.argv[2] || join(base, "../../out/build/review/Parcel Court/Camera playground"));
const work = resolve(base, "../../out/scratch/aster/airmail/browser-camera");
const web = join(out, "web"),
    files = join(web, "files");
await Promise.all([mkdir(files, { recursive: true }), mkdir(work, { recursive: true })]);
const pack = join(work, "assets.json");
const result = spawnSync("python3", [join(base, "assets.py"), pack], { stdio: "inherit" });
if (result.status !== 0) throw new Error("Unable to prepare the city kit");
const built = await Bun.build({
    entrypoints: [join(base, "src/main.js")],
    target: "browser",
    format: "iife",
    minify: true,
});
if (!built.success) throw new AggregateError(built.logs, "Camera study build failed");
const [template, style, assets, js, license] = await Promise.all([
    readFile(join(base, "index.html"), "utf8"),
    readFile(join(base, "style.css"), "utf8"),
    readFile(pack, "utf8"),
    built.outputs[0].text(),
    readFile(join(base, "node_modules/three/LICENSE"), "utf8"),
]);
const shell = template.replace("/*STYLE*/", () => style).replace("THREE_LICENSE", () => license);
const bundle = js.replace(/<\/script/gi, "<\\/script");
const output = join(out, "Parcel Court Camera.html");
await Bun.write(
    output,
    shell.replace("/*ASSETS*/", () => assets).replace("/*GAME*/", () => bundle),
);

async function asset(bytes: Uint8Array, ext: string) {
    const name = createHash("sha256").update(bytes).digest("hex").slice(0, 16) + "." + ext;
    await Bun.write(join(files, name), bytes);
    return (cdn ? "/files/" : "/parcel-court-camera.html/files/") + name;
}
const full: { models: Record<string, string>; images: Record<string, string>; audio: Record<string, string>; tuning: Record<string, number> } = JSON.parse(assets);
const manifest = { models: {} as Record<string, string>, images: {} as Record<string, string>, audio: {} as Record<string, string>, tuning: full.tuning };
for (const [key, value] of Object.entries(full.models))
    manifest.models[key] = await asset(Buffer.from(value, "base64"), "bin");
for (const [key, value] of Object.entries(full.images)) {
    const [kind, data] = value.split(",");
    manifest.images[key] = await asset(Buffer.from(data, "base64"), kind.includes("png") ? "png" : "jpg");
}
for (const [key, value] of Object.entries(full.audio))
    manifest.audio[key] = await asset(Buffer.from(value.split(",")[1], "base64"), "wav");
const script = await asset(Buffer.from(bundle), "js");
if (!cdn) await Bun.write(join(files, script.split("/").pop() + ".gz"), Bun.gzipSync(bundle));
const hosted = shell
    .replace("/*ASSETS*/", () => JSON.stringify(manifest))
    .replace("<script>/*GAME*/</script>", () => '<script defer src="' + script + '"></script>');
await Bun.write(join(web, "index.html"), hosted);
if (cdn) {
    const zip = spawnSync("python3", ["-m", "zipfile", "-c", join(web, "offline.zip"), output], { stdio: "inherit" });
    if (zip.status !== 0) throw new Error("Could not prepare offline download");
    await Bun.write(
        join(web, "_headers"),
        "/*\n  X-Robots-Tag: noindex\n/files/*\n  Cache-Control: public, max-age=31536000, immutable\n",
    );
}
console.log(output, (Buffer.byteLength(assets) / 1048576).toFixed(2) + " MiB of embedded art");
