"""Bind the Harbour robots and derive squad meshes from the same articulated castings.

Run with Python 3, NumPy, Pillow and the installed camera-court Node dependencies.
"""
import json
import struct
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image
from hubcaps import insert, paint_bytes, unwrap

ROOT = Path(__file__).resolve().parents[2] / "game/records"
DTYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Source:
    def __init__(self, path):
        data = path.read_bytes()
        length = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20+length])
        self.binary = data[28+length:]
        self.origins = np.zeros((len(self.doc["nodes"]), 3), dtype="<f4")

        def visit(index, parent):
            node = self.doc["nodes"][index]
            assert not any(key in node for key in ("rotation", "scale", "matrix"))
            self.origins[index] = parent + node.get("translation", [0, 0, 0])
            for child in node.get("children", []):
                visit(child, self.origins[index])
        for root in self.doc["scenes"][0]["nodes"]:
            visit(root, np.zeros(3))

    def view(self, index):
        view = self.doc["bufferViews"][index]
        start = view.get("byteOffset", 0)
        assert "byteStride" not in view
        return self.binary[start:start+view["byteLength"]]

    def array(self, index):
        a = self.doc["accessors"][index]
        width = WIDTH[a["type"]]
        return np.frombuffer(self.view(a["bufferView"]), DTYPES[a["componentType"]],
                             a["count"]*width, a.get("byteOffset", 0)).reshape(-1, width)

    def pieces(self):
        for index, node in enumerate(self.doc["nodes"]):
            for primitive in self.doc["meshes"][node["mesh"]]["primitives"]:
                attrs = {k: self.array(v) for k, v in primitive["attributes"].items()}
                attrs["POSITION"] = attrs["POSITION"] + self.origins[index]
                material = self.doc["materials"][primitive["material"]]["name"]
                yield index, material, attrs, self.array(primitive["indices"]).ravel()


class Output:
    def __init__(self, doc):
        self.doc = doc
        self.bin = bytearray()

    def view(self, data):
        self.bin.extend(bytes(-len(self.bin) % 4))
        table = self.doc["bufferViews"]
        table.append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)})
        self.bin.extend(data)
        return len(table)-1

    def array(self, data, shape, code, bounds=False):
        a = np.ascontiguousarray(data, dtype=DTYPES[code]).reshape(-1, WIDTH[shape])
        acc = {"bufferView": self.view(a.tobytes()), "componentType": code, "count": len(a), "type": shape}
        if bounds:
            acc.update(min=a.min(axis=0).tolist(), max=a.max(axis=0).tolist())
        self.doc["accessors"].append(acc)
        return len(self.doc["accessors"])-1

    def save(self, path):
        self.doc["buffers"] = [{"byteLength": len(self.bin)}]
        meta = json.dumps(self.doc, separators=(",", ":")).encode()
        meta += b" "*(-len(meta) % 4)
        self.bin.extend(bytes(-len(self.bin) % 4))
        path.write_bytes(b"glTF"+struct.pack("<III4s", 2, 28+len(meta)+len(self.bin), len(meta), b"JSON")
                         + meta + struct.pack("<I4s", len(self.bin), b"BIN\0") + self.bin)


def squad_mesh(pieces):
    """Simplify one finish at a time. Preserve each joint's extents and the original LED lettering."""
    result=[]
    patches=[]
    source=[]
    for material,attrs,indices,bindings in pieces:
        if material!="HarbourServiceFinish":
            result.append((material,attrs,indices,bindings))
            continue
        triangles=indices.reshape(-1,3)
        cells=np.floor(np.clip(attrs["TEXCOORD_0"],0.,.999999)*4).astype(int)
        tiles=cells[:,0]+4*cells[:,1]
        if np.any(tiles[triangles]!=tiles[triangles[:,:1]]):
            raise ValueError("A service triangle spans two atlas finishes")
        for slot in np.unique(tiles[triangles[:,0]]):
            faces=triangles[tiles[triangles[:,0]]==slot]
            used,local=np.unique(faces.ravel(),return_inverse=True)
            # Weld exact chart vertices, preserving the UV and normal of every surviving corner.
            pos=attrs["POSITION"][used]
            detail=np.column_stack((attrs["NORMAL"][used],attrs["TEXCOORD_0"][used]))
            _,first,remap=np.unique(np.column_stack((pos,detail)),axis=0,return_index=True,return_inverse=True)
            pos=pos[first]
            locks=np.zeros(len(pos),dtype="u1")
            locks[pos.argmin(axis=0)]=1
            locks[pos.argmax(axis=0)]=1
            patches.append(dict(indices=remap[local].tolist(),points=pos.ravel().tolist(),
                                attributes=detail[first].ravel().tolist(),locks=locks.tolist()))
            source.append((attrs,bindings,used[first]))
    reducer=Path(__file__).resolve().parents[3]/"camera-court/massing/reduce-service-mesh.js"
    output=subprocess.run(["node",str(reducer)],input=json.dumps(patches),capture_output=True,
                          text=True,check=True).stdout
    for (attrs,bindings,original),indices in zip(source,json.loads(output),strict=True):
        used,indices=np.unique(original[indices],return_inverse=True)
        result.append(("HarbourServiceFinish",{k:v[used] for k,v in attrs.items()},indices,bindings[used]))
    return result


def rig(name):
    close = Source(ROOT/f"{name}_1.glb")
    doc = {k: close.doc[k] for k in ("asset", "materials", "textures", "samplers", "extensionsUsed")}
    doc.update(accessors=[], bufferViews=[], images=[], meshes=[], nodes=[], scene=0)
    out = Output(doc)
    for image in close.doc["images"]:
        raw = close.view(image["bufferView"])
        if image["name"] == "ServiceColour":
            raw = paint_bytes(raw)
        doc["images"].append(dict(image, bufferView=out.view(raw)))
    joints = [{k: v for k, v in node.items() if k != "mesh"} for node in close.doc["nodes"]]
    names = [joint["name"] for joint in joints]
    root = close.doc["scenes"][0]["nodes"][0]
    doc["nodes"].extend(joints)
    inverse = np.tile(np.eye(4, dtype="<f4"), (len(joints), 1, 1))
    inverse[:, 3, :3] = -close.origins
    doc["skins"] = [{"joints": list(range(len(joints))), "skeleton": root,
                     "inverseBindMatrices": out.array(inverse, "MAT4", 5126)}]
    detailed=[]
    for joint,mat,attrs,indices in close.pieces():
        bindings=np.zeros((len(attrs["POSITION"]),4),dtype="u1")
        bindings[:,0]=joint
        if mat=="HarbourServiceFinish":
            attrs,indices,bindings=unwrap(attrs,indices,bindings,names,close.origins)
        detailed.append((mat,attrs,indices,bindings))
    for tier,pieces in enumerate((detailed,squad_mesh(detailed))):
        groups = {}
        for mat,attrs,indices,bindings in pieces:
            material = next(i for i, m in enumerate(doc["materials"]) if m["name"] == mat)
            groups.setdefault(material, []).append((attrs, indices, bindings))
        primitives = []
        for mat, parts in sorted(groups.items()):
            attributes = {key: out.array(np.concatenate([a[key] for a, _, _ in parts]), shape, 5126, key=="POSITION")
                          for key, shape in (("POSITION", "VEC3"), ("NORMAL", "VEC3"), ("TEXCOORD_0", "VEC2"))}
            bindings = np.concatenate([j for _, _, j in parts])
            attributes["JOINTS_0"] = out.array(bindings, "VEC4", 5121)
            weights = np.zeros_like(bindings, dtype="<f4")
            weights[:, 0] = 1
            attributes["WEIGHTS_0"] = out.array(weights, "VEC4", 5126)
            offset = 0
            triangles = []
            for a, indices, _ in parts:
                triangles.append(indices.astype("u4")+offset)
                offset += len(a["POSITION"])
            primitives.append({"attributes": attributes, "indices": out.array(np.concatenate(triangles), "SCALAR", 5123), "material": mat})
        label = ("StreetDetail", "SquadDetail")[tier]
        doc["meshes"].append({"name": label, "primitives": primitives})
        doc["nodes"].append({"name": label, "mesh": tier, "skin": 0})
    doc["scenes"] = [{"nodes": [root, len(joints), len(joints)+1]}]
    out.save(ROOT/f"{name}_service.glb")


def patrol():
    blender = os.environ.get("BLENDER") or shutil.which("blender") or "/Applications/Blender.app/Contents/MacOS/Blender"
    with tempfile.TemporaryDirectory() as work:
        extracted = Path(work)/"patrol.npz"
        subprocess.run([blender, "-b", "--python-exit-code", "1", "-P", str(Path(__file__).with_name("patrol_source.py")),
                        "--", str(extracted)], check=True)
        with np.load(extracted) as data:
            pos, normal, screen_uv, parts, materials = (data[k] for k in ("pos", "norm", "uv", "parts", "mat"))
    doc = {"asset": {"version": "2.0"}, "accessors": [], "bufferViews": [], "scene": 0,
           "nodes": [{"name": "Chassis", "children": [1, 2]}, {"name": "DriveBall", "translation": [0, .2, 0]},
                     {"name": "Balance", "translation": [0, .4, 0]}, {"name": "Patrol104", "mesh": 0, "skin": 0}],
           "scenes": [{"nodes": [0, 3]}],
           "materials": [{"name": "PatrolFinish"}, {"name": "PatrolDisplay", "emissiveFactor": [.7,.6,.4]}]}
    out = Output(doc)
    slots = {"DK_RobotEnamel_Cream": 0, "DK_RobotEnamel_Sage": 2, "DK_Gunmetal_Warm": 14, "DK_Nickel_Satin": 3,
             "DK_Iron": 14, "DK_Glow_Amber": 5, "DK_PatrolBot104_Beacon": 1}
    screen = materials == "DK_PatrolBot104_Screen"
    assert set(materials[~screen]) == set(slots) and screen.any()
    primitives = []
    for material_index, faces in enumerate((~screen,screen)):
        selected = np.repeat(faces,3)
        v,n = pos[selected],normal[selected]
        if material_index:
            uv = screen_uv[selected].copy()
            uv[:,0] *= .25
            uv[:,1] = (1-uv[:,1])*.5
        else:
            slot = np.repeat([slots[name] for name in materials[faces]],3)
            axes = np.abs(n.reshape(-1,3,3).mean(axis=1)).argmax(axis=1).repeat(3)
            u = np.where(axes==0,v[:,2],v[:,0])
            h = np.where(axes==1,v[:,2],v[:,1]-.66)
            uv = np.column_stack((slot%4+.5+.65*u,slot//4+.5+.55*h))*.25
        weights=np.repeat(np.where(np.char.endswith(parts[faces],"_Ball"),1,2),3)
        merged, indices = np.unique(np.column_stack((v,n,uv,weights)).astype("<f4"),axis=0,return_inverse=True)
        bones = np.zeros((len(merged),4),dtype="u1")
        bones[:,0]=merged[:,8]
        blend=np.zeros_like(bones,dtype="<f4")
        blend[:,0]=1
        attributes = {"POSITION":out.array(merged[:,:3],"VEC3",5126,True),"NORMAL":out.array(merged[:,3:6],"VEC3",5126),
                      "TEXCOORD_0":out.array(merged[:,6:8],"VEC2",5126),"JOINTS_0":out.array(bones,"VEC4",5121),
                      "WEIGHTS_0":out.array(blend,"VEC4",5126)}
        primitives.append({"attributes":attributes,"indices":out.array(indices,"SCALAR",5123),"material":material_index})
    doc["meshes"] = [{"primitives": primitives}]
    inverse = np.tile(np.eye(4, dtype="<f4"), (3, 1, 1))
    inverse[:, 3, 1] = [0, -.2, -.4]
    doc["skins"] = [{"joints": [0, 1, 2], "skeleton": 0, "inverseBindMatrices": out.array(inverse, "MAT4", 5126)}]
    out.save(ROOT/"patrol_service.glb")


if __name__ == "__main__":
    response = ROOT/"service_response.png"
    insert(Image.open(response), "response").save(response, optimize=True)
    for model in ("porter", "capsule", "clerk"):
        rig(model)
    patrol()
