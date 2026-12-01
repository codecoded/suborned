"""Create the high and low sources for a pressed brass municipal drawer escutcheon."""
import sys
from pathlib import Path
import bpy

out=Path(sys.argv[sys.argv.index("--")+1])
bpy.ops.wm.read_factory_settings(use_empty=True)
material=bpy.data.materials.new("Cast brass");material.use_nodes=True
parts=[]
def bevel_box(name,xyz,size,radius):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz)
    obj=bpy.context.object;obj.name=name;obj.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    bevel=obj.modifiers.new("Tool radius","BEVEL");bevel.width=radius;bevel.segments=5
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    parts.append(obj);return obj
bevel_box("Rolled backplate",(0,0,.0012),(.142,.063,.0024),.0018)
for sign in (-1,1):
    bevel_box("Swaged rim",(0,sign*.018,.0028),(.087,.0044,.0033),.0014)
    bevel_box("Returned corner",(sign*.043,0,.0028),(.0041,.039,.0033),.0014)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=12,radius=1,location=(sign*.058,0,.0022))
    head=bpy.context.object;head.scale=(.007,.007,.0032)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for poly in head.data.polygons:poly.use_smooth=True
    slot=bevel_box("Screwdriver cut",(sign*.058,0,.0064),(.0105,.0016,.0046),.0003)
    slot.rotation_euler.z=sign*.32
    cut=head.modifiers.new("Slot","BOOLEAN");cut.operation='DIFFERENCE';cut.object=slot
    bpy.context.view_layer.objects.active=head;bpy.ops.object.modifier_apply(modifier=cut.name)
    parts.remove(slot);bpy.data.objects.remove(slot,do_unlink=True);parts.append(head)
bpy.ops.object.select_all(action='DESELECT')
for obj in parts:obj.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
high=bpy.context.object;high.name="Press tool";high.data.materials.append(material)
bpy.ops.mesh.primitive_plane_add(size=1)
target=bpy.context.object;target.name="Label plate";target.dimensions=(.15,.070,0)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);target.data.uv_layers[0].name="BakedUV"
target.data.materials.append(material.copy())
bpy.ops.wm.save_as_mainfile(filepath=str(out.resolve()))
