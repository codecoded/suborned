"""Bind the city kit's conventional glTF PBR maps to a tangent-space geometry export from Blender."""
import argparse
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from surfaces import GAME, METAL, RECT, SIZE


def png(pic):
    out=io.BytesIO()
    pic.save(out,format="PNG",optimize=True)
    return out.getvalue()


def export(src,dst):
    raw=src.read_bytes()
    n=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+n]); binary=bytearray(raw[28+n:])
    mat_dir=GAME/"records"
    surf=Image.open(mat_dir/"ticket_office_surface.png").convert("RGBA")
    packed=np.asarray(surf)
    xy=packed[:,:,:2]/127.5-1.
    zz=np.sqrt(np.maximum(0.,1.-(xy*xy).sum(axis=2)))
    normal=Image.fromarray(np.dstack((packed[:,:,:2],np.uint8((zz+1.)*127.5))))
    metal=Image.new("L",SIZE,5);d=ImageDraw.Draw(metal)
    for name,(left,top,right,bottom) in RECT.items():
        d.rectangle((left,top,right-1,bottom-1),fill=round(METAL.get(name,.02)*255))
    orm=Image.merge("RGB",(surf.getchannel("A"),surf.getchannel("B"),metal.resize(surf.size,Image.Resampling.NEAREST)))
    files=[("Civic shop finishes","image/jpeg",(mat_dir/"ticket_office_colour.jpg").read_bytes()),
           ("Brushed and stamped normals","image/png",png(normal)),("AO, roughness, metal","image/png",png(orm))]
    doc["textures"]=[];doc["images"]=[]
    doc["samplers"]=[{"magFilter":9729,"minFilter":9987,"wrapS":33071,"wrapT":33071}]
    for index,(name,mime,pixels) in enumerate(files):
        binary.extend(b'\0'*(-len(binary)%4))
        view={"buffer":0,"byteOffset":len(binary),"byteLength":len(pixels)}
        doc["bufferViews"].append(view);binary.extend(pixels)
        doc["images"].append({"name":name,"bufferView":len(doc["bufferViews"])-1,"mimeType":mime})
        doc["textures"].append({"source":index,"sampler":0})
    doc["materials"]=[{"name":"Civic office fittings","doubleSided":False,"alphaMode":"OPAQUE",
        "pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicRoughnessTexture":{"index":2}},
        "normalTexture":{"index":1},"occlusionTexture":{"index":2}}]
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            if "TANGENT" not in primitive["attributes"]: raise ValueError("Missing tangent frame on "+mesh["name"])
            primitive["material"]=0
    binary.extend(b'\0'*(-len(binary)%4));doc["buffers"]=[{"byteLength":len(binary)}]
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    dst.write_bytes(b'glTF'+struct.pack('<II',2,len(header)+len(binary)+28)+struct.pack('<I4s',len(header),b'JSON')+
                    header+struct.pack('<I4s',len(binary),b'BIN\0')+binary)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("geometry",type=Path);parser.add_argument("output",type=Path)
    args=parser.parse_args();export(args.geometry,args.output)
