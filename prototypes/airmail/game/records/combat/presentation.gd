extends RefCounted

var rigs = {}
const Bursts = preload("res://records/combat/shot_bursts.gd")
# From the forward face of each equipped mesh in its aimed pose, measured in
# right-hand bone space. The rival carries the Scout mesh on that same socket.
const TIPS = {"0":Vector3(-.026859,.236616,.083786),"1":Vector3(.041157,.262382,.000496),
    "2":Vector3(.054249,.287745,-.023491),"3":Vector3(.041748,.961431,-.014872)}
var bursts := Bursts.new()

func register_actor(id,actor):
    var hand = -1
    var skeleton: Skeleton3D
    for candidate in actor.find_children("*","Skeleton3D",true,false):
        for i in candidate.get_bone_count():
            if String(candidate.get_bone_name(i)).to_lower().replace("_","").ends_with("righthand"):
                skeleton=candidate
                hand=i
                break
        if hand>=0: break
    rigs[id]={"skeleton":skeleton,"hand":hand,"gear":actor.find_children("CellWeapon*","MeshInstance3D",true,false)}
    equip(id,false)

func equip(id,show_gear):
    for node in rigs[id].gear: node.visible=show_gear

# The Unity rival has the same humanoid socket but carries a separate prop.
# Share the Scout mesh, UVs and maps. Its inverse bind puts it in hand space.
func fit_rival(id):
    var rig=rigs[id]
    var source: MeshInstance3D=rigs["0"].gear[0]
    if rig.hand<0 or source.skin==null: return
    var bind=-1
    for i in source.skin.get_bind_count():
        if str(source.skin.get_bind_name(i)).to_lower().ends_with("righthand") or source.skin.get_bind_bone(i)==rigs["0"].hand:
            bind=i
            break
    if bind<0: return
    var socket=BoneAttachment3D.new()
    rig.skeleton.add_child(socket)
    socket.bone_idx=rig.hand
    var prop=MeshInstance3D.new()
    socket.add_child(prop)
    prop.mesh=source.mesh
    prop.skeleton=NodePath()
    prop.transform=source.skin.get_bind_pose(bind)
    rig.gear.append(prop)
    equip(id,false)

func setup(g):
    bursts.setup(g)

func muzzle(g,id,target: Vector3) -> Vector3:
    var actor: Node3D = g.people.nodes[id]
    var rig = rigs[id]
    if rig.hand >= 0:
        var pose: Transform3D = rig.skeleton.global_transform*rig.skeleton.get_bone_global_pose(rig.hand)
        return pose*TIPS.get(id,TIPS["0"])
    var chest := actor.global_position+Vector3.UP*1.25
    return chest+chest.direction_to(target)*.4

func show_shot(g,id,target_id,target: Vector3,hit: bool,kind: String,obstacle=null):
    var start := muzzle(g,id,target)
    var axis := start.direction_to(target)
    # Art variation must never consume a combat roll or perturb a saved game.
    bursts.random.seed = hash(str(id,"/",g.fire.discharges[id]))
    var normal := -axis
    var response := "metal" if g.fire.targets.camera_id(target_id) else "cloth"
    if obstacle!=null:
        target=obstacle.point
        normal=obstacle.normal
        response=obstacle.surface
    elif not hit:
        var side := axis.cross(Vector3.UP).normalized()
        var side_offset := bursts.random.randf_range(.60,.92) * (-1. if bursts.random.randf()<.5 else 1.)
        var aim := target+side*side_offset-Vector3.UP*bursts.random.randf_range(.45,.74)
        var contact: Dictionary = g.fire.targets.miss_contact(g,start,aim,float(g.fire.R[g.fire.fighters[id].weapon+"-max-m"]))
        target = contact.point
        normal = contact.normal
        response = contact.get("surface","air" if normal==Vector3.ZERO else "stone")
    else:
        # The simulation aims at the centre. Show the strike on the near surface.
        target += normal*(.014 if response=="metal" else .17)
    axis = start.direction_to(target)
    bursts.flash(start,axis,kind,g.camera)
    var arrival := bursts.tracer(start,target,kind)
    bursts.contact(target,normal,response,arrival)
    g.sound.cue("fire_"+kind,start)
    return target

func advance(dt):
    bursts.advance(dt)

func paint():
    bursts.batch.paint()

func clear():
    bursts.clear()
