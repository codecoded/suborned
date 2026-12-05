"""Pack the six fitted materials from the Air's preferred Happy Mouse Fixer v158."""
import hashlib
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SOURCE_HASH = "10d263ffe16e63623b603f01658531c7ac3dd598eba0aa7eb87f41a4c5595712"
# Cell positions on the atlas, measured from the top left. Face and jacket each have a 1K tile.
TILES = [(1792,1024,128), (1024,1024,512), (512,1024,512), (0,0,1024), (1024,0,1024), (0,1024,512)]
CHANNELS = {"colour": "baseColorTexture", "normal": "normalTexture", "orm": "metallicRoughnessTexture"}
def make(source, destination):
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != SOURCE_HASH:
        raise ValueError("Expected Fixer v158 with the repaired collar, Tripo head and charcoal gloves")
    length = struct.unpack_from("<I", raw, 12)[0]
    doc, data = json.loads(raw[20:20+length]), raw[28+length:]
    destination.mkdir(parents=True, exist_ok=True)
    for kind, field in CHANNELS.items():
        size = 2048 if kind == "colour" else 1024
        scale = 2048 // size
        atlas = Image.new("RGB", (size,size))
        for index, (x,y,width) in enumerate(TILES):
            mat = doc["materials"][index]
            pbr = mat["pbrMetallicRoughness"]
            texture = (mat if kind == "normal" else pbr).get(field)
            width, x, y = width//scale, x//scale, y//scale
            pad = 4//scale
            if texture:
                entry = doc["images"][doc["textures"][texture["index"]]["source"]]
                view = doc["bufferViews"][entry["bufferView"]]
                off = view.get("byteOffset",0)
                tile = Image.open(io.BytesIO(data[off:off+view["byteLength"]])).convert("RGB")
            else:
                tint = pbr.get("baseColorFactor",[1,1,1])[:3]
                colour = tuple(round(255*(12.92*c if c <= .0031308 else 1.055*c**(1/2.4)-.055)) for c in tint)
                default = {"colour":colour, "normal":(128,128,255),
                           "orm":(255,round(255*pbr.get("roughnessFactor",1)),round(255*pbr.get("metallicFactor",1)))}
                tile = Image.new("RGB", (1,1), default[kind])
            tile = tile.resize((width-pad*2,width-pad*2),Image.Resampling.LANCZOS)
            if kind == "orm" and texture:
                values = np.asarray(tile).copy()
                if "occlusionTexture" not in mat: values[:,:,0] = 255
                values[:,:,1] = np.rint(values[:,:,1] * float(pbr.get("roughnessFactor",1)))
                values[:,:,2] = np.rint(values[:,:,2] * float(pbr.get("metallicFactor",1)))
                tile = Image.fromarray(values)
            atlas.paste(Image.fromarray(np.pad(np.asarray(tile),((pad,pad),(pad,pad),(0,0)),mode="edge")),(x,y))
        atlas.save(destination/(kind+".jpg"), quality=94 if kind!="colour" else 92, subsampling=0, optimize=True)
    (destination/"tiles.json").write_text(json.dumps(TILES))

if __name__ == "__main__":
    make(Path(sys.argv[1]),Path(sys.argv[2]))
