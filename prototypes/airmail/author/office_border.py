"""Blender -b -P office_border.py: one planting instance from the original shrubs and flowers."""
import json
import struct
import tempfile
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

records = Path(__file__).resolve().parents[1] / "game/records"
raw = (records/"civic_landmarks.glb").read_bytes()
json_size = struct.unpack_from("<I", raw, 12)[0]
doc = json.loads(raw[20:20+json_size])
names = {"ShrubMound", "FlowerBed"}
# Keep the original accessors and material assignments. Import only the two planted pieces.
doc["scenes"][doc["scene"]]["nodes"] = [i for i,n in enumerate(doc["nodes"]) if n.get("name") in names]
header = json.dumps(doc,separators=(",",":")).encode()
header += b" "*(-len(header)%4)
binary = raw[20+json_size:]
bpy.ops.wm.read_factory_settings(use_empty=True)
with tempfile.TemporaryDirectory() as temp:
    asset = Path(temp)/"plants.glb"
    asset.write_bytes(b"glTF"+struct.pack("<IIII",2,20+len(header)+len(binary),len(header),0x4E4F534A)+header+binary)
    bpy.ops.import_scene.gltf(filepath=str(asset))
plants=[]
for name, ratio, scale, rise in [("ShrubMound",.34,(1.,1.,.95),0.),("FlowerBed",.41,(.46,.72,.74),.39)]:
    plant=bpy.data.objects[name]
    bpy.ops.object.select_all(action="DESELECT")
    plant.select_set(True)
    bpy.context.view_layer.objects.active=plant
    reduction=plant.modifiers.new("Squad distance","DECIMATE")
    reduction.ratio=ratio
    bpy.ops.object.modifier_apply(modifier=reduction.name)
    transform=Matrix.Translation(Vector((0.,0.,rise))) @ Matrix.Diagonal((*scale,1.))
    plant.data.transform(transform @ plant.matrix_world)
    plant.matrix_world=Matrix.Identity(4)
    plants.append(plant)
for plant in plants: plant.select_set(True)
bpy.context.view_layer.objects.active=plants[0]
bpy.ops.object.join()
cluster=bpy.context.object
cluster.name="TerracePlanting"
cluster.data.name=cluster.name
cluster.data.calc_loop_triangles()
print("Border instance:",len(cluster.data.loop_triangles),"triangles")
bpy.ops.export_scene.gltf(filepath=str(records/"terrace_planting.glb"),export_format="GLB",
                         use_selection=True,export_all_vertex_colors=True,export_animations=False)
