"""Pack the editable pavilion, its atlas materials and a street-height camera in a .blend.
blender -b -P blender_source.py -- authoring-parts.glb output.blend
"""
import sys
from pathlib import Path
import bpy
from mathutils import Vector

import argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("parts",type=Path)
parser.add_argument("output",type=Path)
parser.add_argument("--library-geometry",type=Path,help="Mark the individual parts as Blender assets and export their tangent meshes")
args=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
parts,output=args.parts,args.output
textures = Path(__file__).resolve().parents[2]/"game/records"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(parts))
parts_collection = bpy.data.collections.new("Civic Shop Fittings" if args.library_geometry else "Meridian Tickets")
scene = bpy.context.scene
scene.collection.children.link(parts_collection)
models = [obj for obj in scene.objects if obj.type=="MESH"]
mat = bpy.data.materials.new("Meridian · vitreous enamel, nickel and walnut")
mat.use_nodes=True
nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
bs = nodes.get("Principled BSDF")
def node(kind,x,y):
    n=nodes.new(kind);n.location=(x,y);return n
def surface(name, y, data=False):
    n=node("ShaderNodeTexImage",-720,y)
    im=bpy.data.images.load(str(textures/name))
    if data: im.colorspace_settings.name="Non-Color"
    im.pack(); n.image=im;return n
colour=surface("ticket_office_colour.jpg",320)
packed=surface("ticket_office_surface.png",20,True)
channels=node("ShaderNodeSeparateColor",-480,0);link(packed.outputs["Color"],channels.inputs[0])
rgb=node("ShaderNodeCombineColor",-285,-15)
link(channels.outputs[0],rgb.inputs[0]);link(channels.outputs[1],rgb.inputs[1]);rgb.inputs[2].default_value=1
normal=node("ShaderNodeNormalMap",-96,-55);link(rgb.outputs[0],normal.inputs["Color"])
link(colour.outputs["Color"],bs.inputs["Base Color"]);link(channels.outputs[2],bs.inputs["Roughness"])
link(normal.outputs[0],bs.inputs["Normal"])
finish=node("ShaderNodeUVMap",-735,-255);finish.uv_map=models[0].data.uv_layers[1].name
sep=node("ShaderNodeSeparateXYZ",-512,-258);link(finish.outputs["UV"],sep.inputs[0])
metal=node("ShaderNodeMath",-273,-240);metal.operation='SUBTRACT';metal.inputs[0].default_value=1
link(sep.outputs["Y"],metal.inputs[1]);link(metal.outputs[0],bs.inputs["Metallic"])
lens=node("ShaderNodeMath",-276,-440);lens.operation='COMPARE';lens.inputs[1].default_value=1.5/16;lens.inputs[2].default_value=.025
link(sep.outputs["X"],lens.inputs[0]);link(lens.outputs[0],bs.inputs["Emission Strength"]);link(colour.outputs["Color"],bs.inputs["Emission Color"])
for index,obj in enumerate(models):
    obj.data.materials.clear();obj.data.materials.append(mat)
    for original in list(obj.users_collection): original.objects.unlink(obj)
    parts_collection.objects.link(obj)
    if args.library_geometry:
        # Individual pivots stay at the wall/floor insertion point. This layout is for browsing.
        obj.location=(3.0*(index%3-1),2.0*(index//3-1),0)
        obj.asset_mark()
        obj.asset_data.tags.new("Civic shop fittings")
        obj.asset_data.description="Shared Harbour interior fitting in metres. Seat against the wall at its object origin."
if args.library_geometry:
    bpy.ops.object.select_all(action='DESELECT')
    for obj in models:obj.select_set(True)
    bpy.context.view_layer.objects.active=models[0]
    bpy.ops.export_scene.gltf(filepath=str(args.library_geometry.resolve()),export_format='GLB',
                              use_selection=True,export_tangents=True,export_materials='PLACEHOLDER',
                              export_cameras=False,export_lights=False)

def aim(obj,target): obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
def softbox(name,position,target,power,size):
    light=bpy.data.lights.new(name,type='AREA');light.energy=power;light.shape="DISK";light.size=size
    obj=bpy.data.objects.new(name,light);scene.collection.objects.link(obj);obj.location=position;aim(obj,target)
softbox("Quay daylight",(-4,-6,9),(0,0,1.5),1600,7)
softbox("Canopy return",(5,2,5),(0,0,1.7),650,5)
scene.world=bpy.data.worlds.new("Open sky");scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.39,.48,.56,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value=.8
cam=bpy.data.objects.new("Booking windows",bpy.data.cameras.new("Booking windows"));scene.collection.objects.link(cam)
cam.location=(-7.5,-13.4,5.7);aim(cam,(0,0,1.83));cam.data.lens=48;scene.camera=cam
scene.render.resolution_x=1440;scene.render.resolution_y=900;scene.render.resolution_percentage=100
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.color_type='TEXTURE'
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(output.resolve()))
print("Editable collections:",[ob.name for ob in models])
