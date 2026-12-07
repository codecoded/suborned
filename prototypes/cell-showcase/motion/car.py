"""Build the open-cabin movement fixture from the original Handover getaway sedan."""
from math import cos, pi, sin
import json
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
points = json.loads((HERE / "contacts.json").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(ROOT / "unity/Assets/Suborned/Kit/Models/Vehicles/DK_Sedan_Getaway.fbx"))
body = next(o for o in bpy.context.scene.objects if o.type == "MESH")
body.name = "Getaway"
body.data.transform(body.matrix_world)
body.parent = None
body.matrix_world.identity()
mesh = bmesh.new()
mesh.from_mesh(body.data)
for co,no in [((0,-.80,0),(0,1,0)),((0,.65,0),(0,1,0)),((0,0,.22),(0,0,1))]:
    bmesh.ops.bisect_plane(mesh,geom=list(mesh.verts)+list(mesh.edges)+list(mesh.faces),
                          plane_co=co,plane_no=no,dist=.00002)
def remove(face):
    x,y,z = face.calc_center_median()
    return (-.8 < y < .65 and z > .22) or (-1.05 < y < 1.97 and z>.895)
bmesh.ops.delete(mesh,geom=[f for f in mesh.faces if remove(f)],context="FACES")
mesh.to_mesh(body.data)
mesh.free()
for o in list(bpy.context.scene.objects):
    if o!=body:
        bpy.data.objects.remove(o,do_unlink=True)

def material(name, rgb, metal=0., rough=.45):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    surf=m.node_tree.nodes.get("Principled BSDF")
    surf.inputs["Base Color"].default_value=(*rgb,1)
    surf.inputs["Roughness"].default_value=rough
    surf.inputs["Metallic"].default_value=metal
    return m

coral=material("Factory vermilion",(.63,.069,.032),.35,.28)
cream=material("Ivory enamel",(.87,.69,.47),.25,.31)
silver=material("Satin chrome",(.55,.63,.64),.82,.24)
seat=material("Oxblood pleated leather",(.19,.032,.022),.03,.47)
edge=material("Cognac welt",(.52,.19,.063),.14,.38)
dark=material("Footwell and instrument enamel",(.032,.052,.058),.17,.46)
brass=material("Champagne trim",(.65,.39,.13),.66,.30)
for slot in body.material_slots:
    m=slot.material
    if m and "Coral" in m.name: slot.material=coral
    elif m and "Seafoam" in m.name: slot.material=cream
    elif m and "Chrome" in m.name: slot.material=silver
    elif m and "Charcoal" in m.name:slot.material=dark

def release_wheels():
    """Split the original four connected wheel assemblies at their axle centres."""
    bm=bmesh.new();bm.from_mesh(body.data)
    bm.verts.index_update()
    todo=set(bm.verts)
    detached=[]
    wheels=[]
    while todo:
        island={todo.pop()}
        queue=list(island)
        while queue:
            v=queue.pop()
            for edge_ref in v.link_edges:
                other=edge_ref.other_vert(v)
                if other in todo:
                    todo.remove(other);island.add(other);queue.append(other)
        lo=[min(v.co[i] for v in island) for i in range(3)]
        hi=[max(v.co[i] for v in island) for i in range(3)]
        if lo[2]>.02 or not .54<hi[1]-lo[1]<.7 or hi[0]-lo[0]>.3:
            continue
        keep={v.index for v in island}
        sub=bm.copy()
        bmesh.ops.delete(sub,geom=[v for v in sub.verts if v.index not in keep],context="VERTS")
        data=bpy.data.meshes.new("Whitewall")
        for mat in body.data.materials: data.materials.append(mat)
        sub.to_mesh(data);sub.free()
        wheel=bpy.data.objects.new("Whitewall",data);bpy.context.collection.objects.link(wheel)
        wheels.append((wheel,[(a+b)*.5 for a,b in zip(lo,hi)]))
        detached.extend(island)
    assert len(wheels)==4,len(wheels)
    bmesh.ops.delete(bm,geom=detached,context="VERTS")
    bm.to_mesh(body.data);bm.free()
    return wheels

def pos(xyz):
    x,y,z=xyz
    return Vector((x,-z,y))
def box(name,xyz,whd,mat,bevel=.018):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos(xyz))
    obj=bpy.context.object;obj.name=name
    obj.dimensions=(whd[0],whd[2],whd[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        mod=obj.modifiers.new("Rolled edges","BEVEL");mod.width=bevel;mod.segments=3
        bpy.ops.object.modifier_apply(modifier=mod.name)
        mod=obj.modifiers.new("Face normals","WEIGHTED_NORMAL");bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj
def rod(name,a,b,r,mat):
    a,b=pos(a),pos(b)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=r,depth=(b-a).length,location=(a+b)/2)
    ob=bpy.context.object;ob.name=name;ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    for f in ob.data.polygons: f.use_smooth=len(f.vertices)==4
    ob.data.materials.append(mat)
    return ob
def pivot(name,xyz,parts):
    root=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(root);root.location=pos(xyz)
    bpy.context.view_layer.update()
    for ob in parts:
        world=ob.matrix_world.copy();ob.parent=root;ob.matrix_world=world
    return root

floor = points["footwell"]
box("Footwell",(0,floor-.059,.06),(1.64,.1,1.59),dark)
box("Carpet",(0,floor-.014,.07),(1.54,.028,1.53),dark)
for x in (-.808,.808):
    box("Sill",(x,.257,.075),(.10,.12,1.48),coral,.028)
    box("Tread plate",(x,.319,.075),(.097,.016,1.46),silver,.006)
for x in (.23,.46):
    box("Foot plate",(x,floor+.025,.58),(.12,.045,.13),dark,.012)
box("Rear cockpit bulkhead",(0,.58,-.70),(1.65,.61,.15),coral,.065)
box("Leather coaming",(0,.88,-.72),(1.63,.060,.26),seat)
box("Boot lid",(0,.883,-1.23),(1.48,.055,1.04),coral,.04)
for x in (-.38,.38):
    box("Seat base",(x,.46,-.08),(.62,.18,.58),dark,.06)
    box("Cushion",(x,.479,-.06),(.62,.100,.52),seat,.046)
    back=box("Seatback",(x,.713,-.317),(.62,.52,.116),seat,.055)
    back.rotation_euler.x=-.10
    for dx in (-.19,-.095,0,.095,.19):
        box("Vertical pleat",(x+dx,.71,-.250),(.012,.37,.019),edge,.005)
box("Dash",(0,.78,.68),(1.6,.26,.30),dark,.07)
box("Dash crash pad",(0,.911,.70),(1.63,.053,.31),seat,.023)
box("Radio fascia",(0,.798,.522),(.35,.105,.026),brass,.01)
for x in (-.64,.64):
    rod("Screen stanchion",(x,.901,.78),(x,.99,.76),.021,silver)
glass=material("Pale smoked windscreen",(.40,.61,.68),.05,.18)
glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value=.25
glass.diffuse_color=(.40,.61,.68,.25)
profile=[(-.67,.91,.74),(-.35,.92,.87),(.35,.92,.87),(.67,.91,.74)]
top=[(x*.90,1.18,z-.12) for x,_,z in profile]
for a,b,c,d in zip(profile,profile[1:],top,top[1:]):
    data=bpy.data.meshes.new("Screen")
    data.from_pydata([pos(v) for v in (a,b,d,c)],[],[(0,1,2,3)])
    panel=bpy.data.objects.new("Curved quarterlight",data);bpy.context.collection.objects.link(panel)
    data.materials.append(glass)
    rod("Screen header",c,d,.015,silver)
for i in (0,-1): rod("Screen surround",profile[i],top[i],.016,silver)
for side in (1,-1):
    x=.824*side
    parts=[box("Door skin",(x,.58,.077),(.095,.535,1.44),coral,.047),
           box("Interior panel",(x-.055*side,.59,.077),(.037,.44,1.34),seat),
           box("Welt",(x,.854,.077),(.103,.040,1.42),silver),
           box("Insert",(x+.050*side,.727,.077),(.014,.095,1.39),cream,.006),
           box("Exterior handle",(x+.072*side,.793,-.21),(.045,.031,.15),silver,.012),
           box("Arm rest",(x-.087*side,.630,-.14),(.080,.067,.41),edge,.026)]
    if side==1: pivot("DriverDoor",points["door_hinge"],parts)

cx,cy,cz=points["wheel"]
rod("Steering column",(cx,.67,.62),(cx,cy,cz),.041,dark)
bpy.ops.mesh.primitive_torus_add(major_segments=36,minor_segments=8,major_radius=points["wheel_radius"],
                                 minor_radius=.018,location=pos((cx,cy,cz)),rotation=(pi/2,0,0))
rim=bpy.context.object;rim.name="Ivory wheel";rim.data.materials.append(cream)
for face in rim.data.polygons: face.use_smooth=True
wheel=[rim,rod("Horn button",(cx,cy,cz-.019),(cx,cy,cz+.024),.052,brass)]
for dx,dy in ((.167,.072),(-.167,.072),(0,-.177)):
    wheel.append(rod("Wheel spoke",(cx,cy,cz),(cx+dx,cy+dy,cz),.011,silver))
pivot("SteeringWheel",points["wheel"],wheel)
for wheel,centre in release_wheels():
    x,z,y=centre
    z=-z
    sign=1 if x>0 else -1
    hub_x=sign*.914
    parts=[wheel]
    for i in range(5):
        phi=2*pi*i/5
        a=(hub_x,y+.064*cos(phi),z+.064*sin(phi))
        b=(hub_x,y+.118*cos(phi+.27),z+.118*sin(phi+.27))
        parts.append(rod("Hubcap flute",a,b,.009,silver))
    pivot("Axle"+("L" if sign>0 else "R")+("F" if z>0 else "R"),(x,y,z),parts)
# Join static parts and make each articulating part a single render mesh.
for parent in [*filter(lambda o:o.type=="EMPTY",list(bpy.context.scene.objects)),None]:
    parts=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.parent==parent]
    if not parts:continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
    if parent is None: parts[0].name="GetawayShell"
bpy.ops.export_scene.gltf(filepath=str(HERE/"review_car.glb"),export_format="GLB",
                          export_yup=True,export_animations=False,export_texcoords=False)
