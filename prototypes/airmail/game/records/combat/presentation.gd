extends RefCounted

var rigs = {}
var pool = []
var inks=[]
var cursor = 0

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
    var bar=BoxMesh.new()
    bar.size=Vector3(.027,.027,1.)
    var bead=SphereMesh.new()
    bead.radius=.095
    bead.height=.16
    bead.radial_segments=8
    bead.rings=3
    for colour in ["#ffda85","#eeb9d9"]:
        var ink=StandardMaterial3D.new()
        ink.albedo_color=Color(colour)
        ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        inks.append(ink)
    for i in 8:
        var pieces=[]
        for shape in [bar,bead,bead]:
            var n=MeshInstance3D.new()
            n.mesh=shape
            n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            n.material_override=inks[0]
            g.add_child(n)
            n.hide()
            pieces.append(n)
        pieces[2].scale=Vector3.ONE*.58
        pool.append({"beam":pieces[0],"flash":pieces[1],"contact":pieces[2],"time":0.})

func show_shot(g,id,target,hit,kind):
    var rig=rigs[id]
    var start:Vector3=g.people.nodes[id].position+Vector3.UP*1.2
    var direction=start.direction_to(target)
    if rig.hand>=0:
        var wrist=rig.skeleton.to_global(rig.skeleton.get_bone_global_pose(rig.hand).origin)
        if wrist.distance_squared_to(start)<2.25: start=wrist
    start+=direction*(.38 if kind=="carbine" else .18)
    if not hit: target+=Vector3(direction.z*.50,-.29,-direction.x*.50)
    var slot=pool[cursor]
    cursor=(cursor+1)%pool.size()
    var ink=inks[int(kind=="rival")]
    for n in [slot.beam,slot.flash,slot.contact]: n.material_override=ink
    slot.contact.global_position=target
    slot.contact.visible=hit
    var length=start.distance_to(target)
    if length>.03:
        slot.beam.global_position=(start+target)*.5
        slot.beam.look_at(target,Vector3.RIGHT if absf(direction.y)>.98 else Vector3.UP)
        slot.beam.scale=Vector3(1.,1.,length)
        slot.beam.show()
    slot.flash.global_position=start
    slot.flash.show()
    slot.time=.115
    g.sound.cue("fire_"+kind,start)

func advance(dt):
    for slot in pool:
        if slot.time<=0.: continue
        slot.time-=dt
        if slot.time<.052: slot.flash.hide()
        if slot.time<=0.:
            slot.beam.hide()
            slot.contact.hide()
