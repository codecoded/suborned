"""Prepare the single-thread Godot export for static hosting with a 25 MiB file limit."""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import shutil

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("export", type=Path)
cli.add_argument("publish", type=Path)
cli.add_argument("--poster", type=Path)
args = cli.parse_args()
args.publish.mkdir(parents=True, exist_ok=True)
assets = {}
for f in sorted(args.export.iterdir()):
    if f.suffix in {".wasm", ".pck"}:
        raw = f.read_bytes()
        encoded = gzip.compress(raw, compresslevel=8, mtime=0)
        count = math.ceil(len(encoded)/(24*1024*1024))
        part_size = math.ceil(len(encoded)/count)
        revision = hashlib.sha256(encoded).hexdigest()[:14]
        parts = []
        for i in range(count):
            name = f"{f.name}.{revision}.{i:02}.gz.bin"
            parts.append(name)
            (args.publish/name).write_bytes(encoded[i*part_size:(i+1)*part_size])
        assets[f.name] = {"files":parts, "rawBytes":len(raw),"gzipBytes":len(encoded),"sha256":hashlib.sha256(raw).hexdigest()}
    elif f.is_file():
        shutil.copy2(f,args.publish/f.name)
(args.publish/"asset-map.json").write_text(json.dumps(assets,separators=(",",":")))
# Stream-decompress on the client. A static host can serve the bytes as octet-stream
# without a content-encoding override. Godot still compiles the WASM as it arrives.
js = args.publish/"index.js"
text = js.read_text()
call = "return fetch(file).then(function (response)"
if text.count(call) != 1:
    raise SystemExit("The Godot web loader changed")
parts = {name: asset["files"] for name,asset in assets.items()}
loader = "const officeParts = " + json.dumps(parts) + ";\n" + """async function fetchOfficeAsset(file) {
    const url = new URL(file, document.baseURI);
    const names = officeParts[url.pathname.split('/').pop()];
    if (!names) return fetch(file);
    let part = 0, reader;
    const stream = new ReadableStream({
        async pull(controller) {
            while (true) {
                if (!reader) {
                    if (part === names.length) { controller.close(); return; }
                    const response = await fetch(new URL(names[part++],url));
                    if (!response.ok) throw new Error('Game download returned HTTP '+response.status);
                    reader = response.body.getReader();
                }
                const chunk = await reader.read();
                if (!chunk.done) { controller.enqueue(chunk.value); return; }
                reader.releaseLock();
                reader = null;
            }
        },
        async cancel(reason) { if (reader) await reader.cancel(reason); }
    });
    return new Response(stream.pipeThrough(new DecompressionStream('gzip')), {
        headers: {'Content-Type': url.pathname.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream'}
    });
}
"""
# The shell already supplies the game's icon. Keep its static URL when Godot resets
# the display on exit or Chromium can request an icon blob after it was revoked.
icon = 'let link=document.getElementById("-gd-engine-icon");const old_icon='
if text.count(icon) != 1:
    raise SystemExit("The Godot web icon setter changed")
text = text.replace(icon, 'let link=document.getElementById("-gd-engine-icon");if(link && link.getAttribute("href")==="index.icon.png")return;const old_icon=')
js.write_text(loader + text.replace(call,"return fetchOfficeAsset(file).then(function (response)"))
page = args.publish/"index.html"
html = page.read_text().replace("<title>The Suborned - The Handover</title>","<title>The Handover · The Suborned</title>")
engine_start = "const engine = new Engine(GODOT_CONFIG);"
if html.count(engine_start) != 1:
    raise SystemExit("The Godot web engine bootstrap changed")
html = html.replace(engine_start, """const outlook = new URLSearchParams(location.search).get("look");
if (outlook && /^[a-z]+(?:-[a-z]+)*$/.test(outlook)) GODOT_CONFIG.args.push("--", "--outlook=" + outlook);
""" + engine_start)
if args.poster:
    shutil.copyfile(args.poster,args.publish/"civic-records.jpg")
    html = html.replace('src="index.png" alt=""','src="civic-records.jpg" alt="Loading the Civic Records Office"')
page.write_text(html)
(args.publish/"_headers").write_text('''/*
  X-Content-Type-Options: nosniff
/
  Cache-Control: no-cache
/index.html
  Cache-Control: no-cache
/index.js
  Cache-Control: no-cache
/asset-map.json
  Cache-Control: no-cache
/*.gz.bin
  Cache-Control: public, max-age=31536000, immutable
''')
