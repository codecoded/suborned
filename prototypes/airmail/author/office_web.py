"""Prepare the single-thread Godot export for static hosting with a 25 MiB file limit."""
import argparse
import gzip
from pathlib import Path
import shutil

cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("export", type=Path)
cli.add_argument("publish", type=Path)
cli.add_argument("--poster", type=Path)
args = cli.parse_args()
args.publish.mkdir(parents=True, exist_ok=True)
for f in args.export.iterdir():
    if f.suffix in {".wasm", ".pck"}:
        dest = args.publish/(f.name + ".gz.bin")
        dest.write_bytes(gzip.compress(f.read_bytes(), compresslevel=8, mtime=0))
        if dest.stat().st_size >= 25*1024*1024:
            raise SystemExit("Asset exceeds static hosting limit: " + str(dest))
    elif f.is_file():
        shutil.copy2(f,args.publish/f.name)
# Stream-decompress on the client. A static host can serve the bytes as octet-stream
# without a content-encoding override. Godot still compiles the WASM as it arrives.
js = args.publish/"index.js"
text = js.read_text()
call = "return fetch(file).then(function (response)"
if text.count(call) != 1:
    raise SystemExit("The Godot web loader changed")
loader = '''async function fetchOfficeAsset(file) {
    if (!/\\.(?:pck|wasm)$/.test(file)) return fetch(file);
    const encoded = await fetch(file + '.gz.bin');
    if (!encoded.ok) return encoded;
    return new Response(encoded.body.pipeThrough(new DecompressionStream('gzip')), {
        headers: {'Content-Type': file.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream'}
    });
}
'''
# The shell already supplies the game's icon. Keep its static URL when Godot resets
# the display on exit or Chromium can request an icon blob after it was revoked.
icon = 'let link=document.getElementById("-gd-engine-icon");const old_icon='
if text.count(icon) != 1:
    raise SystemExit("The Godot web icon setter changed")
text = text.replace(icon, 'let link=document.getElementById("-gd-engine-icon");if(link && link.getAttribute("href")==="index.icon.png")return;const old_icon=')
js.write_text(loader + text.replace(call,"return fetchOfficeAsset(file).then(function (response)"))
page = args.publish/"index.html"
html = page.read_text().replace("<title>The Suborned - The Handover</title>","<title>The Handover · The Suborned</title>")
if args.poster:
    shutil.copyfile(args.poster,args.publish/"civic-records.jpg")
    html = html.replace('src="index.png" alt=""','src="civic-records.jpg" alt="Loading the Civic Records Office"')
page.write_text(html)
(args.publish/"_headers").write_text('''/*
  X-Content-Type-Options: nosniff
/index.html
  Cache-Control: no-cache
/*.gz.bin
  Cache-Control: public, max-age=0, must-revalidate
''')
