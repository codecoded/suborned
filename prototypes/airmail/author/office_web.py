"""Prepare the single-thread Godot export for static hosting with a 25 MiB file limit."""
import argparse
import atexit
import gzip
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil


def lock_staging(site):
    # Serialize revisions that reuse the same staging path. The OS releases the
    # lock even if the exporter is interrupted before it advances the manifests.
    if os.name == "nt":
        import msvcrt
        import tempfile
        key = hashlib.sha256(str(site.resolve()).casefold().encode()).hexdigest()
        handle = (Path(tempfile.gettempdir()) / f"suborned-export-{key}.lock").open("a+b")
        if not handle.tell():
            handle.write(b"\0")
            handle.flush()
        handle.seek(0)
        msvcrt.locking(handle.fileno(), msvcrt.LK_LOCK, 1)
        atexit.register(handle.close)
    else:
        import fcntl
        fd = os.open(site, os.O_RDONLY)
        fcntl.flock(fd, fcntl.LOCK_EX)
        atexit.register(os.close, fd)


def write_manifest(path, data):
    staged = path.with_suffix(".json.tmp")
    staged.write_text(json.dumps(data, separators=(",", ":")))
    staged.replace(path)


def retire_parts(directory, pattern, keep):
    for part in directory.glob("*.bin"):
        if pattern.fullmatch(part.name) and part.name not in keep:
            part.unlink()


def publish_mac(archive, site):
    listing = site / "mac.json"
    previous = json.loads(listing.read_text()) if listing.is_file() else {}
    data = archive.read_bytes()
    if not data:
        raise ValueError("The Mac archive is empty")
    digest = hashlib.sha256(data).hexdigest()
    directory = site / "mac"
    directory.mkdir(exist_ok=True)
    size = 12 * 1024 * 1024
    parts = []
    for i, offset in enumerate(range(0, len(data), size)):
        part = directory / f"{digest[:12]}-{i:02}.bin"
        part.write_bytes(memoryview(data)[offset:offset + size])
        parts.append("mac/" + part.name)
    backup = previous.get("previousParts") if previous.get("parts") == parts else previous.get("parts")
    payload = {"parts": parts, "sha256": digest, "bytes": len(data)}
    if backup:
        payload["previousParts"] = backup
    write_manifest(listing, payload)
    # A same-version rebuild of a legacy listing cannot identify its rollback.
    # The next distinct release establishes the two generations we can protect.
    if backup is not None:
        keep = {Path(name).name for name in parts + backup}
        retire_parts(directory, re.compile(r"[0-9a-f]{12}-\d{2,}\.bin"), keep)


cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("export", type=Path)
cli.add_argument("publish", type=Path)
cli.add_argument("--poster", type=Path)
cli.add_argument("--mac-archive", type=Path, help="Also publish the signed Mac ZIP in 12 MiB parts")
args = cli.parse_args()
args.publish.mkdir(parents=True, exist_ok=True)
lock_staging(args.publish)
manifest = args.publish / "asset-map.json"
previous = json.loads(manifest.read_text()) if manifest.is_file() else {}
assets = {}
retained = {}
for f in sorted(args.export.iterdir()):
    if f.suffix in {".wasm", ".pck"}:
        raw = f.read_bytes()
        if not raw:
            raise ValueError(f"Empty export file: {f.name}")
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
        # An open tab can still be fetching the previous release from the stable URL.
        prior = previous.get(f.name, {})
        fallback = prior.get("previousFiles") if prior.get("files") == parts else prior.get("files")
        if fallback:
            assets[f.name]["previousFiles"] = fallback
        if fallback is not None:
            retained[f.name] = set(parts + fallback)
    elif f.is_file() and f.name not in {"index.js", "index.html"}:
        shutil.copy2(f,args.publish/f.name)
# Stream-decompress on the client. A static host can serve the bytes as octet-stream
# without a content-encoding override. Godot still compiles the WASM as it arrives.
text = (args.export/"index.js").read_text()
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
js = loader + text.replace(call,"return fetchOfficeAsset(file).then(function (response)")
html = (args.export/"index.html").read_text().replace("<title>The Suborned - The Handover</title>","<title>The Handover · The Suborned</title>")
engine_start = "const engine = new Engine(GODOT_CONFIG);"
if html.count(engine_start) != 1:
    raise SystemExit("The Godot web engine bootstrap changed")
html = html.replace(engine_start, """const outlook = new URLSearchParams(location.search).get("look");
GODOT_CONFIG.args.push("--", "--prepare-graphics");
if (outlook && /^[a-z]+(?:-[a-z]+)*$/.test(outlook)) GODOT_CONFIG.args.push("--outlook=" + outlook);
""" + engine_start)
hide = "statusOverlay.remove();"
if html.count(hide) != 1 or html.count("let initializing = true;") != 1:
    raise SystemExit("The Godot loading overlay changed")
html = html.replace("let initializing = true;", """let initializing = true;
    let engineStarted = false, graphicsReady = false;
    window.addEventListener('harbour-graphics-ready', () => {
        graphicsReady = true;
        if (engineStarted) setStatusMode('hidden');
    }, {once: true});""")
html = html.replace(hide, """engineStarted = true;
            if (GODOT_CONFIG.args.includes('--prepare-graphics') && !graphicsReady) {
                statusProgress.removeAttribute('value');
                statusProgress.setAttribute('aria-label', 'Preparing city lighting');
                statusOverlay.dataset.phase = 'Preparing city lighting';
                return;
            }
            """ + hide)
html = html.replace("</style>", """#status[data-phase]::after {
    content: attr(data-phase);
    position: absolute;
    bottom: calc(10% + 1.4rem);
    padding: .35em .8em;
    border-radius: .2em;
    color: #fff7df;
    background: #182728eb;
    font: 1rem system-ui, sans-serif;
}
</style>""", 1)
if args.poster:
    shutil.copyfile(args.poster,args.publish/"civic-records.jpg")
    html = html.replace('src="index.png" alt=""','src="civic-records.jpg" alt="Loading the Civic Records Office"')
(args.publish/"index.js").write_text(js)
(args.publish/"index.html").write_text(html)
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

# Advance the manifest only once the new loader and its shell were prepared.
write_manifest(manifest, assets)

# A reused staging directory mustn't publish every pack it has ever contained.
for name, keep in retained.items():
    generated = re.compile(re.escape(name) + r"\.[0-9a-f]{14}\.\d{2,}\.gz\.bin")
    retire_parts(args.publish, generated, keep)

if args.mac_archive:
    publish_mac(args.mac_archive, args.publish)
