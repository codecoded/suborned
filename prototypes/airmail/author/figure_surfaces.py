"""Port the Unity wardrobe's surface maps into the skinned glTFs the Harbour player loads.

Run with Pillow after life.py and split_images.py. Existing colour, skin, animation and
geometry stay in place. A second run replaces the same texture records.
"""
import argparse
import json
from pathlib import Path
import struct

from PIL import Image, ImageOps
from cell_wardrobe import SCOUT_TILES, TECH_TILES
from split_images import pad

SOURCE=Path(__file__).resolve().parents[3]/"unity/Assets/Suborned/People/Figures"
CELL=("scout","tech","fixer","enforcer")
RESIDENTS=("cafe_w3","workers_d5","c1","c6")
GUIDE={"normal":(128,128,255),"orm":(255,184,0)}

def stocks(name):
    if name=="tech":
        return [(slot,rect) for slot,rect in TECH_TILES.items()]
    if name=="scout":
        return list(SCOUT_TILES.items())
    if name in CELL: return [(name+"_body",(0,0,1024))]
    directory=SOURCE/name/"Textures"
    photo=next(directory.glob("*_normal.jpg"))
    return [(photo.stem.removesuffix("_normal"),(0,0,1024))]

def layer(directory,slot,kind):
    if kind=="normal":
        if slot=="scout_part5": slot="scout_part4"
        path=next(p for p in directory.glob(slot+"_normal.*") if p.suffix in (".jpg",".png"))
        with Image.open(path) as source: return source.convert("RGB")
    path=next((directory/(slot+s) for s in ("_mask.png","_metal.png") if (directory/(slot+s)).is_file()),None)
    if path is None: return None
    with Image.open(path) as source:
        # URP metallic/smoothness and occlusion share this input. glTF ORM is linear.
        r,g,_,alpha=source.convert("RGBA").split()
        return Image.merge("RGB",(g,ImageOps.invert(alpha),r))

def sheet(name,kind):
    dimension=512 if name in CELL else 256
    stock=Image.new("RGB",(dimension,dimension),GUIDE[kind])
    found=False
    for slot,(x,y,w) in stocks(name):
        image=layer(SOURCE/name/"Textures",slot,kind)
        if image is None: continue
        found=True
        span=w*dimension//1024
        margin=round((3 if name=="tech" else 2)*dimension/1024) if w<1024 else 0
        x,y=x*dimension//1024,y*dimension//1024
        tile=image.resize((span-2*margin,)*2,Image.Resampling.LANCZOS)
        stock.paste(tile.resize((span,span)),(x,y))
        stock.paste(tile,(x+margin,y+margin))
    return stock if found else None

def port(path):
    blob=path.read_bytes()
    size=struct.unpack_from("<I",blob,12)[0]
    doc=json.loads(blob[20:20+size])
    material=doc["materials"][0]
    pbr=material["pbrMetallicRoughness"]
    textures,images=doc["textures"],doc["images"]
    sampler=textures[pbr["baseColorTexture"]["index"]].get("sampler")
    for kind in GUIDE:
        pixels=sheet(path.stem,kind)
        if pixels is None:
            if kind=="orm":
                # The three cloth-only resident materials use 0.15 Unity smoothness.
                pbr["roughnessFactor"]=.85
            continue
        uri=path.stem+"_"+kind+".jpg"
        pixels.save(path.parent/uri,quality=94,subsampling=0,optimize=True)
        source=next((i for i,val in enumerate(images) if val.get("uri")==uri),len(images))
        if source==len(images): images.append({"uri":uri})
        index=next((i for i,val in enumerate(textures) if val.get("source")==source),len(textures))
        if index==len(textures):
            textures.append({"source":source,"sampler":sampler} if sampler is not None else {"source":source})
        if kind=="normal": material["normalTexture"]={"index":index}
        else:
            pbr.update(metallicRoughnessTexture={"index":index},metallicFactor=1,roughnessFactor=1)
            material["occlusionTexture"]={"index":index}
    meta=pad(json.dumps(doc,separators=(",",":")).encode(),b" ")
    binary=blob[20+size:]
    path.write_bytes(b"glTF"+struct.pack("<III4s",2,20+len(meta)+len(binary),len(meta),b"JSON")+meta+binary)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets",type=Path)
    parser.add_argument("figures",nargs="*",metavar="FIGURE")
    args=parser.parse_args()
    for figure in (args.figures or (*CELL,*RESIDENTS)):
        if figure not in (*CELL,*RESIDENTS): parser.error("Unknown figure "+figure)
        port(args.assets/(figure+".glb"))
