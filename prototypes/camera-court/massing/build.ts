import { createHash } from "node:crypto";
import { join, resolve } from "node:path";
import { mkdir, readFile } from "node:fs/promises";
import { spawnSync } from "node:child_process";
const base = import.meta.dir;
const out = resolve(process.argv[2] || join(base, "../../../out/build/review/Civic Records Massing"));
const web = join(out, "web");
await mkdir(web, { recursive: true });
const coachArt = spawnSync("python3", [
    "-c",
    [
        "from PIL import Image",
        "import sys",
        "art=Image.open(sys.argv[1]).convert('RGB').resize((512,512),Image.Resampling.LANCZOS)",
        "art.save(sys.stdout.buffer,'JPEG',quality=91,subsampling=0)",
    ].join("\n"),
    join(base, "../../airmail/game/records/skytrain_coachwork.png"),
]);
if (coachArt.status !== 0) throw Error("Could not prepare the coach paint");
const built = await Bun.build({
    define: { SKYTRAIN_SIGNWRITING: JSON.stringify("data:image/jpeg;base64," + coachArt.stdout.toString("base64")) },
    entrypoints: [join(base, "main.js")],
    target: "browser",
    format: "iife",
    minify: true,
});
if (!built.success) throw new AggregateError(built.logs, "Could not build the district study");
const [js, html, css, license] = await Promise.all([
    built.outputs[0].text(),
    readFile(join(base, "index.html"), "utf8"),
    readFile(join(base, "style.css"), "utf8"),
    readFile(join(base, "../node_modules/three/LICENSE"), "utf8"),
]);
const shell = html.replace("/*STYLE*/", () => css).replace("THREE_LICENSE", () => license);
const script = "district-" + createHash("sha256").update(js).digest("hex").slice(0, 12) + ".js";
const name = "Civic Records Greybox.html";
await Bun.write(
    join(out, name),
    shell.replace("/*GAME*/", () => js.replace(/<\/script/gi, "<\\/script")),
);
await Bun.write(join(web, script), js);
await Bun.write(
    join(web, "index.html"),
    shell.replace("<script>/*GAME*/</script>", () => '<script defer src="./' + script + '"></script>'),
);
await Bun.write(
    join(web, "_headers"),
    "/*\n X-Robots-Tag: noindex\n/district-*\n Cache-Control: public, max-age=31536000, immutable\n",
);
const result = spawnSync("python3", ["-m", "zipfile", "-c", join(web, "offline.zip"), name], {
    cwd: out,
    stdio: "inherit",
});
if (result.status !== 0) throw Error("Offline download could not be packed");
console.log(out, script, (Bun.gzipSync(js).byteLength / 1024).toFixed(0) + " KiB gzip");
