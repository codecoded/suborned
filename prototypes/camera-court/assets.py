"""Make small, self-contained copies of the game's meshes for the browser study."""
import base64
import gzip
import io
import json
import struct
import sys
from pathlib import Path
from PIL import Image

SOURCE = Path(__file__).resolve().parents[1] / "airmail/game/assets"


def read_glb(name):
    stream = io.BytesIO((SOURCE / (name + ".glb")).read_bytes())
    stream.seek(12)
    size, _ = struct.unpack("<II", stream.read(8))
    gltf = json.loads(stream.read(size))
    size, _ = struct.unpack("<II", stream.read(8))
    return gltf, stream.read(size)


def glb(doc, blob):
    doc["buffers"] = [{"byteLength": len(blob)}]
    meta = json.dumps(doc, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    blob += b"\0" * (-len(blob) % 4)
    return (struct.pack("<4sIIII", b"glTF", 2, 28 + len(meta) + len(blob), len(meta), 0x4E4F534A)
            + meta + struct.pack("<II", len(blob), 0x004E4942) + blob)


def compact_kit(name, keep):
    original, data = read_glb(name)
    out = {"asset": {"version": "2.0"}, "scenes": [{"nodes": []}], "scene": 0,
           "nodes": [], "meshes": [], "bufferViews": [], "accessors": []}
    blob = bytearray()
    views = {}
    accessors = {}

    def accessor(index):
        if index in accessors:
            return accessors[index]
        item = dict(original["accessors"][index])
        view_index = item["bufferView"]
        if view_index not in views:
            view = dict(original["bufferViews"][view_index])
            offset = view.get("byteOffset", 0)
            blob.extend(b"\0" * (-len(blob) % 4))
            view["byteOffset"] = len(blob)
            blob.extend(data[offset:offset + view["byteLength"]])
            views[view_index] = len(out["bufferViews"])
            out["bufferViews"].append(view)
        item["bufferView"] = views[view_index]
        accessors[index] = len(out["accessors"])
        out["accessors"].append(item)
        return accessors[index]

    for mesh in original["meshes"]:
        if not keep(mesh["name"]):
            continue
        prims = []
        for part in mesh["primitives"]:
            attrs = {k: accessor(v) for k, v in part["attributes"].items()
                     if k in ("POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0")
                     or (k == "TEXCOORD_1" and name == "street_extras")}
            prims.append({"attributes": attrs, "indices": accessor(part["indices"])})
        idx = len(out["meshes"])
        out["meshes"].append({"name": mesh["name"], "primitives": prims})
        out["nodes"].append({"name": mesh["name"], "mesh": idx})
        out["scenes"][0]["nodes"].append(idx)
    return glb(out, blob)


def jpeg(path, limit, quality=84):
    with Image.open(path) as source:
        im = source.convert("RGB")
        im.thumbnail((limit, limit), Image.Resampling.LANCZOS)
        out = io.BytesIO()
        im.save(out, "JPEG", quality=quality, optimize=True)
        return out.getvalue()


def agent(name):
    doc, data = read_glb(name)
    blob = bytearray(data)
    for im in doc.get("images", []):
        raw = jpeg(SOURCE / im.pop("uri"), 512)
        blob.extend(b"\0" * (-len(blob) % 4))
        off = len(blob)
        blob.extend(raw)
        im["bufferView"] = len(doc["bufferViews"])
        im["mimeType"] = "image/jpeg"
        doc["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(raw)})
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            prim["attributes"] = {k:v for k,v in prim["attributes"].items()
                                  if k in ("POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0")}
    return glb(doc, blob)


def enc(raw):
    return base64.b64encode(raw).decode()


def compressed(raw):
    return enc(gzip.compress(raw, compresslevel=6, mtime=0))


def build():
    data = {name: compressed(agent(name)) for name in ["scout", "fixer", "tech", "enforcer"]}
    data["tram"] = compressed(agent("tram"))
    data["palms"] = compressed(compact_kit("palm", lambda n: True))
    data["meridian"] = compressed(compact_kit("meridian", lambda n: n.endswith("_L1")))
    data["sky"] = compressed(compact_kit("sky_district", lambda n: True))
    data["people"] = compressed(compact_kit("street_extras", lambda n: True))
    data["trades"] = compressed(compact_kit("yard_trades", lambda n: n.endswith("_L1")))
    images = {key: "data:image/jpeg;base64," + enc(jpeg(SOURCE / filename, size))
              for key, filename, size in [
                  ("palm","palm_palm-surface-atlas-v1.png",512),
                  ("stone", "meridian_base.png", 1024), ("wardrobe","street_wardrobe.jpg",1024),
                  ("lantern","yard_trades_LanternBase.jpg",512),
                  ("market","yard_trades_StreetTradesColour.png",512)]}
    for role in ["scout", "fixer", "tech", "enforcer"]:
        images[role] = "data:image/png;base64," + enc((SOURCE / (role + "_cameo.png")).read_bytes())
    images["poses"] = "data:image/png;base64," + enc((SOURCE / "street_poses.png").read_bytes())
    root = Path(__file__).resolve().parents[2]
    rulebook = json.loads((root / "contracts/rules/rulebook.json").read_text())
    keys = ("aim-scout aim-fixer aim-tech aim-enforcer aim-rival health-op health-enforcer health-rival health-civilian "
            "draw-ticks holster-ticks aim-new-ticks point-blank-m sheet-range-point sheet-range-long sheet-walk "
            "sheet-min sheet-max sheet-intake-ticks sheet-streak-misses sheet-streak-floor auto-holster-s line-lapse-s "
            "crowd-scatter-m crowd-startle-ticks gunfire-trail gunfire-alert").split()
    keys += [f"{weapon}-{field}" for weapon in ("pistol","carbine") for field in ("max-m","eff-m","damage","every-ticks")]
    tuning = {k:rulebook["values"][k]["v"] for k in keys}
    audio = {k:"data:audio/wav;base64," + enc((root / "unity/Assets/Suborned/Resources/Audio/087" / ("fire_" + k + ".wav")).read_bytes())
             for k in ("pistol","carbine","rival")}
    Path(sys.argv[1]).write_text(json.dumps({"models":data,"images":images,"audio":audio,"tuning":tuning},separators=(",",":")))


if __name__ == "__main__":
    build()
