"""Blender -b -P cafe_terrace.py -- <original cafe-furniture-pbr-v2.glb> <release.glb>."""
from pathlib import Path
import math
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

source, output = map(Path, sys.argv[sys.argv.index("--")+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source.resolve()),merge_vertices=True)


def budget(piece, low, high, faces):
    x,y,z = high-low
    if piece == "chair":
        if low.z>.62 and z>.20: return 49  # upholstered horseshoe
        if .40<low.z<.48 and z>.09 and x>.5: return 41  # seat cushion
        if low.z>.98: return 12  # rolled back edge
        return 0
    if piece == "table":
        if x>1.20: return 48 if faces==144 and z>.051 else 34
        if x>1.: return 0  # overlapping lip under the stone
        if z>.48: return 28
        if x>.40: return 30
        if .80<low.z<.82 and z>.05: return 10  # demitasse
        return 0
    if faces>1000: return 158  # preserve the sewn scallops in the lower canopy
    if faces>100: return 32  # upper vent
    if z>2.: return 20  # shaft must reach the hub
    return 7


def tube(verts, faces, a, b, radius):
    a,b = Vector(a),Vector(b)
    axis = (b-a).normalized()
    u = axis.cross(Vector((1.,0.,0.))).normalized()
    v = axis.cross(u)
    first = len(verts)
    for at in [a,b]:
        verts.extend(at+radius*t for t in (u,v,-u,-v))
    for j in range(4):
        k=(j+1)%4
        faces.append((first+j,first+k,first+4+k,first+4+j))


def chair_frame(material):
    # The stored gameplay chair reduced each leg to a few disconnected slivers.
    # Retube the original splay and footrest so the chair stands on four feet at play zoom.
    verts,faces=[],[]
    for x in [-1,1]:
        for y in [-1,1]:
            tube(verts,faces,(x*.28,y*.24,.012),(x*.209,y*.178,.471),.016)
        tube(verts,faces,(x*.209,.178,.453),(x*.267,.192,.738),.014)
    first=len(verts)
    for i in range(8):
        angle=i*math.tau/8
        for j in range(3):
            r=.012*math.cos(j*math.tau/3)
            verts.append(((.24+r)*math.cos(angle),(.218+r)*math.sin(angle),.196+.012*math.sin(j*math.tau/3)))
    for i in range(8):
        for j in range(3):
            ind=lambda i,j:first+3*(i%8)+(j%3)
            faces.append((ind(i,j),ind(i+1,j),ind(i+1,j+1),ind(i,j+1)))
    mesh=bpy.data.meshes.new("Champagne chair frame")
    mesh.from_pydata(verts,[],faces)
    uv=mesh.uv_layers.new(name="UVMap")
    # A champagne metal swatch from the archived furniture atlas.
    for point in uv.data: point.uv=brass_uv
    mesh.materials.append(material)
    ob=bpy.data.objects.new("Bent chair tube",mesh)
    bpy.context.collection.objects.link(ob)
    return ob


base=next(i for i in bpy.data.images if i.name.startswith("furniture-base"))
orm=next(i for i in bpy.data.images if i.name.startswith("furniture-orm"))
def pixels(im):
    a=np.empty(im.size[0]*im.size[1]*4,dtype=np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(-1,4)
rgb=pixels(base)[:,:3]
metal=pixels(orm)[:,2]
match=np.square(rgb-np.array([.47,.29,.13])).sum(1)+(metal<.72)*8.
pixel=int(np.argmin(match))
brass_uv=((pixel%base.size[0]+.5)/base.size[0],(pixel//base.size[0]+.5)/base.size[1])

for original in list(bpy.context.scene.objects):
    piece=original.name
    if piece not in ("chair","parasol","table"):
        bpy.data.objects.remove(original,do_unlink=True)
        continue
    mat=original.data.materials[0]
    bpy.ops.object.select_all(action="DESELECT")
    original.select_set(True)
    bpy.context.view_layer.objects.active=original
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=.00001)
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts=[]
    for ob in list(bpy.context.selected_objects):
        points=list(zip(*[v.co[:] for v in ob.data.vertices]))
        low,high=Vector([min(s) for s in points]),Vector([max(s) for s in points])
        ob.data.calc_loop_triangles()
        count=len(ob.data.loop_triangles)
        target=budget(piece,low,high,count)
        if not target:
            bpy.data.objects.remove(ob,do_unlink=True)
            continue
        if target<count:
            bpy.context.view_layer.objects.active=ob
            mod=ob.modifiers.new("Silhouette budget","DECIMATE")
            mod.ratio=target/count
            bpy.ops.object.modifier_apply(modifier=mod.name)
        parts.append(ob)
    if piece=="chair": parts.append(chair_frame(mat))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts: ob.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    merged=bpy.context.view_layer.objects.active
    merged.name=piece
    merged.data.calc_loop_triangles()
    print("Terrace",piece,len(merged.data.loop_triangles),"triangles")

with tempfile.TemporaryDirectory() as folder:
    for mat in bpy.data.materials:
        if not mat.use_nodes: continue
        bsdf = next((n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED"), None)
        if not bsdf: continue
        for link in list(bsdf.inputs["Sheen Weight"].links):
            mat.node_tree.links.remove(link)
        bsdf.inputs["Sheen Weight"].default_value = 0.
    for img in list(bpy.data.images):
        if img.size[0] <= 1024: continue
        img.scale(1024, 512)
        img.filepath_raw = str(Path(folder)/(img.name+".png"))
        img.file_format = "PNG"
        img.save()
        # A GLB import retains its original packed bytes. Give the exporter the
        # resized pixels as a new image so it cannot embed that original again.
        reduced = bpy.data.images.load(img.filepath_raw, check_existing=False)
        reduced.colorspace_settings.name = img.colorspace_settings.name
        img.user_remap(reduced)
    bpy.ops.export_scene.gltf(filepath=str(output.resolve()), export_animations=False,
                              export_cameras=False, export_lights=False, export_yup=True)
