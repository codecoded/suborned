"""Blender -b -P project_controls.py -- RFM_SunpopDrinksV2.glb bake.npz
Project actual bottle shoulders, shelves and the mechanical selector onto the play mesh.
The close mesh carries its own bottle silhouettes. Coordinates are in the source cabinet frame.
"""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

source, output = map(Path, sys.argv[sys.argv.index("--")+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source.resolve()))
points, triangles, finishes = [], [], []
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    mesh = obj.data
    mesh.calc_loop_triangles()
    start = len(points)
    points.extend(obj.matrix_world @ v.co for v in mesh.vertices)
    for face in mesh.loop_triangles:
        triangles.append(tuple(start+i for i in face.vertices))
        finishes.append(mesh.materials[face.material_index].name.split("|")[-1].strip())
tree = BVHTree.FromPolygons(points, triangles, all_triangles=True)
swatches = {"graphite": "#23292b", "warm ivory": "#e2d4b9", "porcelain": "#eee4ca",
            "coral vitreous enamel": "#b53d2c", "stainless steel": "#a9adb2", "foot and cable rubber": "#222027",
            "deep petrol": "#18313e", "champagne": "#c9a468", "amber strip light": "#ffdc9c",
            "instrument cyan light": "#9eb9ac", "drink vermilion": "#9e3328", "display safety glass": "#a6c3bb",
            "cream paper": "#f0dbaf", "drink cobalt": "#476b89", "custard enamel": "#dd9c38",
            "mint service enamel": "#738c79", "oxidised jade": "#4e746b"}
palette = {k: np.array(tuple(bytes.fromhex(v[1:]))) for k,v in swatches.items()}
key = Vector((-.48,-.74,.52)).normalized()
result = {}
for name,(left,right,bottom,top,front) in {
    "bottles":(-.918,-.275,.688,1.72,-.455),
    "selector":(.73,1.115,.65,1.555,-.69),
}.items():
    size=248
    colour=np.empty((size,size,3),np.uint8)
    surface=np.empty((size,size,4),np.uint8)
    for row in range(size):
        z=top+(bottom-top)*(row+.5)/size
        for col in range(size):
            x=left+(right-left)*(col+.5)/size
            loc,n,index,_=tree.ray_cast(Vector((x,front,z)),Vector((0,1,0)),1.10)
            if index is None:
                colour[row,col]=(36,37,35)
                surface[row,col]=(128,128,142,208)
                continue
            if n.y>0: n.negate()
            escape=loc+n*.001
            occlusion=0
            for ray in [(-.64,-.60,.47),(.64,-.60,.47),(0,-.56,.83),(0,-.77,-.64)]:
                if tree.ray_cast(escape,Vector(ray),.16)[0] is not None: occlusion+=1
            metal=finishes[index] in ("stainless steel","champagne")
            c=palette.get(finishes[index],palette["deep petrol"])
            shade=.84+.16*max(0.,n.dot(key))-.035*occlusion
            colour[row,col]=np.clip(c*shade,0,255)
            surface[row,col]=(128+int(112*n.x),128+int(112*n.z),84 if metal else 112,250-occlusion*18)
    result[name]=colour
    result[name+"_finish"]=surface
np.savez_compressed(output,**result)
