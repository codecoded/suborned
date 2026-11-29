"""In Blender, run with -P source.py -- /absolute/path/to/Harbour-Traction.blend."""
from pathlib import Path
import math
import sys
import bpy
from mathutils import Vector

here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
from traction import assembly
destination=Path(sys.argv[sys.argv.index("--")+1])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system="METRIC"
materials={}
for section in assembly("Source"):
    data=bpy.data.meshes.new(section.name)
    data.from_pydata([(x,-z,y) for x,y,z in section.vertices],[],section.faces)
    local={}
    for face,(rgb,slot) in zip(data.polygons,section.finishes):
        key=tuple(rgb)
        if key not in materials:
            material=bpy.data.materials.new({(.77,.635,.411):"Warm porcelain enamel",(.65,.158,.101):"Coral return",(.55,.55,.46):"Satin nickel",(.12,.083,.057):"Access reveal",(.036,.107,.103):"Petrol guide shoe",(.027,.038,.037):"Graphite underside"}[key])
            material.diffuse_color=(*rgb,1)
            material.use_nodes=True
            shader=material.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value=(*rgb,1)
            shader.inputs["Metallic"].default_value=.73 if slot==2 else .08
            shader.inputs["Roughness"].default_value=.29 if slot in [2,5] else .63
            materials[key]=material
        if key not in local:
            local[key]=len(data.materials);data.materials.append(materials[key])
        face.material_index=local[key]
        face.use_smooth=True
    data.set_sharp_from_angle(angle=math.radians(38))
    obj=bpy.data.objects.new(section.name,data)
    scene.collection.objects.link(obj)
# The project opens with the component assembly framed at the correct rail datum.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            region=area.spaces.active.region_3d
            region.view_distance=11.
            region.view_location=Vector((0,0,.48))
            region.view_rotation=Vector((-8,-10,-3)).to_track_quat("-Z","Y")
            area.spaces.active.shading.color_type="MATERIAL"
destination.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(destination),compress=True)
