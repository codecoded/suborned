extends MeshInstance3D

# The field receiver appears between Scout's fitted gloves while she has the drone controls.
var rig: Skeleton3D
var palms=[]
var surface=SurfaceTool.new()

func part(at,size,colour):
    var primitive=BoxMesh.new()
    primitive.size=size
    var arrays=primitive.get_mesh_arrays()
    for index in arrays[Mesh.ARRAY_INDEX]:
        surface.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
        surface.set_color(Color(colour).srgb_to_linear())
        surface.add_vertex(at+arrays[Mesh.ARRAY_VERTEX][index])

func attach(actor):
    actor.add_child(self)
    rig=actor.find_children("*","Skeleton3D",true,false).filter(func(r): return r.find_bone("Hips")>=0)[0]
    for side in ["Left","Right"]: palms.append(rig.find_bone(side+"MiddleProximal"))
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    part(Vector3.ZERO,Vector3(.152,.046,.095),"#483a34")
    part(Vector3(0,.022,0),Vector3(.150,.008,.093),"#aa905e")
    part(Vector3(-.015,.028,.004),Vector3(.072,.007,.052),"#302e28")
    part(Vector3(-.015,.032,.006),Vector3(.057,.003,.036),"#b9c794")
    for x in [.035,.057]:
        part(Vector3(x,.032,-.002),Vector3(.013,.013,.019),"#392e26")
    var stock=StandardMaterial3D.new()
    stock.vertex_color_use_as_albedo=true
    stock.roughness=.39
    surface.set_material(stock)
    surface.index()
    mesh=surface.commit()
    surface=null
    hide()

func held(value):
    visible=value
    if value and not rig.skeleton_updated.is_connected(follow_hands):
        rig.skeleton_updated.connect(follow_hands)
        follow_hands()
    elif not value and rig.skeleton_updated.is_connected(follow_hands):
        rig.skeleton_updated.disconnect(follow_hands)

func follow_hands():
    var centre=(rig.get_bone_global_pose(palms[0]).origin+rig.get_bone_global_pose(palms[1]).origin)*.5
    global_position=rig.to_global(centre)+get_parent().global_basis*Vector3(0,-.012,.009)
    rotation.x=-.18
