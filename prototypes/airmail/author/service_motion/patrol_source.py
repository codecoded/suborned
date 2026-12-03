"""Extract the original PatrolBot104 part, finish and screen UVs in metres, via headless Blender."""
from pathlib import Path
import sys

import bpy
import numpy as np

repo=Path(__file__).resolve().parents[4]
source=repo/"unity/Assets/Suborned/Kit/Models/Robots/DK_PatrolBot104_L1.fbx"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(source),use_anim=False)
positions, normals, uvs, materials, parts = [], [], [], [], []
for ob in bpy.context.scene.objects:
    if ob.type!="MESH": continue
    mesh=ob.data
    mesh.calc_loop_triangles()
    normal_matrix=ob.matrix_world.to_3x3().inverted().transposed()
    for tri in mesh.loop_triangles:
        materials.append(mesh.materials[tri.material_index].name)
        parts.append(ob.name)
        loops=tri.loops[::-1] if ob.matrix_world.to_3x3().determinant()<0 else tri.loops
        for idx in loops:
            p=ob.matrix_world@mesh.vertices[mesh.loops[idx].vertex_index].co
            n=(normal_matrix@mesh.corner_normals[idx].vector).normalized()
            positions.append((p.x,p.z,-p.y))
            normals.append((n.x,n.z,-n.y))
            uvs.append(tuple(mesh.uv_layers.active.data[idx].uv) if mesh.uv_layers.active else (0.,0.))
np.savez(sys.argv[-1],pos=np.float32(positions),norm=np.float32(normals),uv=np.float32(uvs),parts=parts,mat=materials)
